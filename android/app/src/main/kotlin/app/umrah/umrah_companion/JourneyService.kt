package app.umrah.umrah_companion

import android.Manifest
import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.location.*
import android.os.*
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class JourneyService : Service(), LocationListener {
    companion object {
        var anchored = false
            private set
        var live = false
            private set
        const val CHANNEL = "pilgrimage_tracking"
        const val ALERT = "pilgrimage_alerts"
    }
    private val prefs by lazy { getSharedPreferences("journey", MODE_PRIVATE) }
    private val gps by lazy { getSystemService(LOCATION_SERVICE) as LocationManager }
    private val notifications by lazy { getSystemService(NOTIFICATION_SERVICE) as NotificationManager }
    private val handler = Handler(Looper.getMainLooper())
    private var mode = ""
    private var circuit: Circuit? = null
    private var fix: Location? = null
    private var stage = 0
    private var active = false
    private var lastGood = 0L
    private var status = ""
    private val freshness = object : Runnable {
        override fun run() {
            if (!active) return
            if (SystemClock.elapsedRealtime() - lastGood > 20000) {
                if (mode == "road") show("No reliable location. Use your group’s Meeqat guidance.")
                else if (circuit != null) loseTracking()
                else show("Waiting for reliable GPS. Stay at the calibration point.")
            }
            handler.postDelayed(this, 3000)
        }
    }
    override fun onBind(intent: Intent?) = null
    override fun onCreate() {
        super.onCreate()
        if (Build.VERSION.SDK_INT >= 26) {
            notifications.createNotificationChannel(NotificationChannel(CHANNEL, "Active journey", NotificationManager.IMPORTANCE_LOW))
            notifications.createNotificationChannel(NotificationChannel(ALERT, "Meeqat reminders", NotificationManager.IMPORTANCE_HIGH))
        }
    }
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action ?: return START_NOT_STICKY
        if (action == "stop") { finish("Session stopped."); return START_NOT_STICKY }
        if (action == "anchor") { anchor(); return START_NOT_STICKY }
        if (active) return START_NOT_STICKY
        mode = action
        status = "Waiting for GPS"
        startForeground(301, note(CHANNEL, status, true))
        active = true
        live = true
        prefs.edit().putString("mode", mode).putString("status",status).apply()
        lastGood = SystemClock.elapsedRealtime()
        if (mode != "road") {
            prefs.edit().putInt("laps",0).putString("log","").putBoolean("needsReview",false).putBoolean("centerSet",false).apply()
            log("Session started · " + mode)
        } else {
            notifyAlert("Prepare for ihram before reaching Dhul Hulayfah.")
        }
        try {
            if (checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED)
                throw SecurityException()
            gps.requestLocationUpdates(LocationManager.GPS_PROVIDER, 1000L, 0f, this)
            handler.post(freshness)
        } catch (_: Exception) { finish("GPS unavailable. Check precise location permission and device settings.") }
        return START_NOT_STICKY
    }
    private fun anchor() {
        if (circuit != null) return
        val p = fix
        if (p == null || SystemClock.elapsedRealtime() - p.elapsedRealtimeNanos / 1000000 > 6000 || p.accuracy > 12) {
            show("Need a fresh GPS fix within 12 m. Wait outdoors and retry."); return
        }
        if (mode == "practice" && !prefs.getBoolean("centerSet",false)) {
            prefs.edit().putBoolean("centerSet",true).putString("lat",p.latitude.toString()).putString("lon",p.longitude.toString()).apply()
            show("Center saved. Walk at least 40 m to a starting line."); return
        }
        val practice = mode == "practice"
        val lat = if (practice) prefs.getString("lat","0")!!.toDouble() else 21.42249
        val lon = if (practice) prefs.getString("lon","0")!!.toDouble() else 39.82621
        val candidate = Circuit(lat,lon)
        if (candidate.update(p.latitude,p.longitude,p.accuracy.toDouble(),p.elapsedRealtimeNanos / 1e9) != Circuit.Event.READY) {
            show("Start line unclear relative to center. Use a wider loop or manual counting."); return
        }
        prefs.edit().putBoolean("needsReview",false).apply()
        anchored = true
        circuit = candidate
        lastGood = SystemClock.elapsedRealtime()
        log("Start line marked")
        show("Tracking from your start line. You can lock the phone.")
    }
    override fun onLocationChanged(p: Location) {
        if (!active || !p.hasAccuracy() || SystemClock.elapsedRealtime() - p.elapsedRealtimeNanos / 1000000 > 6000) return
        fix = p
        if (mode == "road") {
            if (p.accuracy > 200) return
            lastGood = SystemClock.elapsedRealtime()
            val distance = FloatArray(1)
            Location.distanceBetween(p.latitude,p.longitude,24.4137,39.5425,distance)
            val km = distance[0] / 1000.0
            val next = when { km <= 3 -> 2; km <= 12 -> 1; else -> 0 }
            if (next > stage) {
                stage = next
                notifyAlert(if (next == 2) "Near the Dhul Hulayfah stop. Follow your guide’s ihram instructions." else "Approaching the Dhul Hulayfah area. Prepare for ihram.")
            }
            show(String.format(Locale.US,"%.1f km straight-line distance to the mosque.",km))
            return
        }
        val c = circuit ?: run {
            if (p.accuracy <= 12) {
                lastGood = SystemClock.elapsedRealtime()
                if (!prefs.getBoolean("needsReview",false) && !status.startsWith("Center saved") && !status.startsWith("Start line unclear")) show("GPS ready. Mark your position when ready.")
            }
            return
        }
        when (c.update(p.latitude,p.longitude,p.accuracy.toDouble(),p.elapsedRealtimeNanos / 1e9)) {
            Circuit.Event.LAP -> {
                lastGood = SystemClock.elapsedRealtime()
                val count = (prefs.getInt("laps",0) + 1).coerceAtMost(7)
                prefs.edit().putInt("laps",count).apply()
                log("Detected lap " + count)
                val vibrator = getSystemService(VIBRATOR_SERVICE) as Vibrator
                @Suppress("DEPRECATION") vibrator.vibrate(if (count == 7) 550L else 150L)
                if (count == 7) finish("Seven detections. Review against your hand count.")
                else show("Lap " + count + " detected.")
            }
            Circuit.Event.INTERRUPTED -> loseTracking()
            Circuit.Event.WEAK -> show("Weak position. Waiting for reliable GPS.")
            else -> { lastGood = SystemClock.elapsedRealtime(); show("Tracking your circuit · " + prefs.getInt("laps",0) + "/7") }
        }
    }
    private fun loseTracking() {
        anchored = false
        circuit = null
        prefs.edit().putBoolean("needsReview",true).apply()
        log("Gap · confirm count and mark start line again")
        show("Tracking paused. Check your count and mark the line again.")
    }
    override fun onProviderDisabled(provider: String) {
        if (circuit != null) loseTracking() else show("GPS disabled. Location reminders and detection unavailable.")
    }
    override fun onProviderEnabled(provider: String) {}
    @Deprecated("Legacy listener") override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
    private fun log(line: String) {
        val time = SimpleDateFormat("HH:mm:ss",Locale.US).format(Date())
        prefs.edit().putString("log",(prefs.getString("log","") + "\n" + time + "  " + line).trim()).apply()
    }
    private fun show(s: String) {
        if (status == s) return
        status = s
        prefs.edit().putString("status",s).apply()
        notifications.notify(301,note(CHANNEL,s,true))
    }
    private fun notifyAlert(s: String) = notifications.notify(302+stage,note(ALERT,s,false))
    private fun note(channel: String, body: String, ongoing: Boolean): Notification {
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this,channel) else Notification.Builder(this)
        val open = PendingIntent.getActivity(this,0,Intent(this,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        return builder.setSmallIcon(android.R.drawable.ic_menu_compass).setContentTitle(if(mode == "road") "Meeqat reminder" else "Tawaf pocket test")
            .setContentText(body).setStyle(Notification.BigTextStyle().bigText(body)).setContentIntent(open)
            .setOnlyAlertOnce(ongoing).setOngoing(ongoing).setAutoCancel(!ongoing).build()
    }
    private fun finish(s: String) {
        active = false
        prefs.edit().putString("status",s).putString("mode","").apply()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }
    override fun onDestroy() {
        anchored = false
        live = false
        handler.removeCallbacksAndMessages(null)
        gps.removeUpdates(this)
        super.onDestroy()
    }
}
