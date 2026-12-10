package app.umrah.umrah_companion

import android.Manifest
import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.location.*
import android.media.AudioAttributes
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
        var guidedStarted = false
            private set
        var duaShown = false
            private set
        var cuePaused = true
            private set
        var estimatedAngle: Double? = null
            private set
        var yamaniCalibrated = false
            private set

        fun playCue(context: Context, lap: Boolean) {
            @Suppress("DEPRECATION")
            val vibrator = context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            val durations = if (lap) longArrayOf(0, 180, 210, 180) else longArrayOf(0, 180)
            val attributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
                .build()
            @Suppress("DEPRECATION")
            if (Build.VERSION.SDK_INT >= 26) {
                vibrator.vibrate(VibrationEffect.createWaveform(durations, -1), attributes)
            } else {
                vibrator.vibrate(durations, -1, attributes)
            }
        }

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
    private var yamaniLine: Double? = null
    private var lastCircuitFix: Location? = null
    private val gate = TawafCueGate()
    private val guided get() = mode == "guided"
    private val pocketCues get() = guided || mode == "practice"
    private val freshness = object : Runnable {
        override fun run() {
            if (!active) return
            if (SystemClock.elapsedRealtime() - lastGood > 20000) {
                if (mode == "road") show("No reliable location. Use your group’s Meeqat guidance.")
                else if (circuit != null) loseTracking()
                else if (!guided) show("Waiting for reliable GPS. Stay at the calibration point.")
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
        if (action == "confirmBlackStone") { if (guided) confirmBlackStone(); return START_NOT_STICKY }
        if (action == "confirmYamani") {
            if (guided && guidedStarted && !duaShown) confirmYamani()
            return START_NOT_STICKY
        }
        if (action == "correctGuided") {
            if (guided) correctCount(intent.getIntExtra("delta", 0))
            return START_NOT_STICKY
        }
        if (active) return START_NOT_STICKY
        mode = action
        guidedStarted = false
        duaShown = false
        cuePaused = true
        yamaniCalibrated = false
        estimatedAngle = null
        yamaniLine = if (mode == "practice") 270.0 else null
        status = if (guided) "Align with the Black Stone and confirm to begin." else "Waiting for GPS"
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
        if (p == null || SystemClock.elapsedRealtime() - p.elapsedRealtimeNanos / 1000000 > 6000 || p.accuracy > (if (pocketCues) 8 else 12)) {
            show("Wait outdoors for a more precise GPS fix, then retry."); return
        }
        if (mode == "practice" && !prefs.getBoolean("centerSet",false)) {
            prefs.edit().putBoolean("centerSet",true).putString("lat",p.latitude.toString()).putString("lon",p.longitude.toString()).apply()
            show("Center saved. Walk at least 40 m to a starting line."); return
        }
        val practice = mode == "practice"
        val lat = if (practice) prefs.getString("lat","0")!!.toDouble() else 21.42249
        val lon = if (practice) prefs.getString("lon","0")!!.toDouble() else 39.82621
        val candidate = Circuit(lat, lon, autoLap = !pocketCues)
        if (candidate.update(p.latitude,p.longitude,p.accuracy.toDouble(),p.elapsedRealtimeNanos / 1e9) != Circuit.Event.READY) {
            show("Start line unclear relative to center. Use a wider loop or manual counting."); return
        }
        prefs.edit().putBoolean("needsReview",false).apply()
        anchored = true
        cuePaused = false
        lastCircuitFix = p
        circuit = candidate
        lastGood = SystemClock.elapsedRealtime()
        log("Start line marked")
        show("Tracking from your start line. You can lock the phone.")
    }
    private fun confirmBlackStone() {
        val completedLap = guidedStarted && duaShown
        if (guidedStarted && !completedLap && circuit != null && !cuePaused) return
        guidedStarted = true
        duaShown = false
        estimatedAngle = null
        anchored = false
        cuePaused = true
        gate.reset()
        circuit = null
        val p = fix
        if (p != null && p.accuracy <= 8 &&
            SystemClock.elapsedRealtime() - p.elapsedRealtimeNanos / 1000000 < 5000) {
            val candidate = Circuit(21.42249, 39.82621, autoLap = false)
            if (candidate.update(p.latitude, p.longitude, p.accuracy.toDouble(),
                    p.elapsedRealtimeNanos / 1e9) == Circuit.Event.READY) {
                circuit = candidate
                estimatedAngle = 0.0
                lastCircuitFix = p
                anchored = true
                cuePaused = false
                lastGood = SystemClock.elapsedRealtime()
            }
        }
        if (completedLap) recordGuidedLap(manual = true) else log("Black Stone confirmed")
        if (active) show(if (cuePaused) "Manual guidance. Confirm the Yemeni Corner when you reach it."
            else "Walk counterclockwise. Confirm the Yemeni Corner to calibrate its cue.")
    }

    private fun confirmYamani() {
        val p = fix
        val c = circuit
        if (yamaniLine == null && c != null && !cuePaused && p != null &&
            lastCircuitFix === p && p.accuracy <= 8 && c.travel in 230.0..320.0 &&
            SystemClock.elapsedRealtime() - p.elapsedRealtimeNanos / 1000000 < 4000) {
            yamaniLine = c.travel
            yamaniCalibrated = true
            log("Yemeni Corner line calibrated")
        }
        showDua(manual = true)
    }

    private fun showDua(manual: Boolean) {
        duaShown = true
        gate.reset()
        log(if (manual) "Yemeni Corner confirmed" else "Estimated dua stretch")
        show("Dua stretch · Yemeni Corner to the Black Stone")
        playCue(this, lap = false)
    }

    private fun recordGuidedLap(manual: Boolean) {
        val count = (prefs.getInt("laps", 0) + 1).coerceAtMost(7)
        prefs.edit().putInt("laps", count).apply()
        duaShown = false
        gate.reset()
        log(if (manual) "Confirmed lap $count" else "Estimated lap $count")
        playCue(this, lap = true)
        if (count == 7) finish("Seven circuits recorded. Compare with your independent count.")
        else show("Lap $count recorded.")
    }

    private fun correctCount(delta: Int) {
        val previous = prefs.getInt("laps", 0)
        val count = (previous + delta).coerceIn(0, 7)
        if (previous == count) return
        prefs.edit().putInt("laps", count).apply()
        log("Manual count → $count")
        if (count == 7) finish("Seven circuits recorded.")
        else {
            duaShown = false
            guidedStarted = false
            loseTracking()
            show("Count corrected. Confirm the Black Stone to resume guidance.")
        }
    }

    private fun guidedFix(p: Location, c: Circuit) {
        cuePaused = p.accuracy > 8
        if (cuePaused) {
            gate.reset()
            show("GPS weak. Use manual corner confirmation.")
            return
        }
        val accuracy = p.accuracy.toDouble()
        val line = yamaniLine
        if (duaShown) {
            if (c.travel > 400) { loseTracking(); return }
            if (gate.crossed(c.travel, 360.0, c.lastRadius, accuracy)) {
                c.finishGuidedLap()
                recordGuidedLap(manual = false)
            } else show("Dua stretch · Yemeni Corner to the Black Stone")
        } else if (line != null && c.travel < 355 &&
            gate.crossed(c.travel, line, c.lastRadius, accuracy)) {
            showDua(manual = false)
        } else if (c.travel >= 355) {
            loseTracking()
        } else {
            show(if (line == null) "Confirm the Yemeni Corner when you reach it."
                else "Estimated position · walking toward the Yemeni Corner")
        }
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
            if (!guided && p.accuracy <= 12) {
                lastGood = SystemClock.elapsedRealtime()
                if (!prefs.getBoolean("needsReview",false) && !status.startsWith("Center saved") && !status.startsWith("Start line unclear")) show("GPS ready. Mark your position when ready.")
            }
            return
        }
        if (pocketCues && p.accuracy > 8) {
            cuePaused = true
            gate.reset()
            show("GPS weak. Use manual corner confirmation.")
            return
        }
        val event = c.update(p.latitude, p.longitude, p.accuracy.toDouble(),
            p.elapsedRealtimeNanos / 1e9)
        if (pocketCues) {
            when (event) {
                Circuit.Event.INTERRUPTED -> loseTracking()
                Circuit.Event.WEAK -> {
                    cuePaused = true
                    gate.reset()
                    show("GPS weak. Use manual corner confirmation.")
                }
                else -> {
                    lastGood = SystemClock.elapsedRealtime()
                    lastCircuitFix = p
                    guidedFix(p, c)
                    if (guided && !cuePaused) estimatedAngle = c.travel
                }
            }
            return
        }
        when (event) {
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
        cuePaused = true
        estimatedAngle = null
        gate.reset()
        prefs.edit().putBoolean("needsReview",true).apply()
        log("Gap · confirm count and mark start line again")
        show(if (guided) "GPS paused. Use manual corner confirmation."
            else "Tracking paused. Check your count and mark the line again.")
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
