package app.umrah.umrah_companion

import android.Manifest
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.LocationManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class MainActivity : FlutterActivity() {
    private val prefs by lazy { getSharedPreferences("journey", MODE_PRIVATE) }
    private var pending: String? = null
    private var response: MethodChannel.Result? = null
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"umrah/journey").setMethodCallHandler { call, result ->
            when (call.method) {
                "shareDayPlan" -> {
                    val text = call.arguments as? String
                    if (text.isNullOrBlank()) {
                        result.error("share", "Empty day plan", null)
                    } else {
                        val message = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        try {
                            startActivity(Intent.createChooser(message, "Share day plan"))
                            result.success(null)
                        } catch (_: android.content.ActivityNotFoundException) {
                            result.error("share", "Sharing unavailable", null)
                        }
                    }
                }
                "readPilgrimTool" -> result.success(prefs.getString("pilgrimTool." + call.arguments, null))
                "savePilgrimTool" -> {
                    val name = call.argument<String>("name")
                    val data = call.argument<String>("data")
                    if (name == null || data == null) result.error("tool", "Invalid tool.", null)
                    else { prefs.edit().putString("pilgrimTool." + name, data).apply(); result.success(null) }
                }
                "tripPlan" -> result.success(prefs.getString("tripPlan", null))
                "saveTripPlan" -> {
                    val plan = call.arguments as? String
                    if (plan == null) result.error("trip", "Invalid trip plan.", null)
                    else { prefs.edit().putString("tripPlan", plan).apply(); result.success(null) }
                }
                "prayerHistory" -> result.success(getSharedPreferences("prayerDays", MODE_PRIVATE).all)
                "savePrayerDay" -> {
                    val date = call.argument<String>("date")
                    val mask = call.argument<Int>("mask")
                    if (date == null || mask == null || mask !in 0..31) {
                        result.error("entry","Invalid prayer entry.",null)
                    } else {
                        val edit = getSharedPreferences("prayerDays", MODE_PRIVATE).edit()
                        if (mask == 0) edit.remove(date) else edit.putInt(date, mask)
                        edit.apply()
                        result.success(null)
                    }
                }
                "state" -> {
                    val saved = prefs.getString("mode","") ?: ""
                    val interrupted = saved.isNotEmpty() && !JourneyService.live
                    result.success(mapOf("mode" to (if(interrupted) "" else saved),
                        "status" to (if(interrupted) "Session interrupted. Last count saved." else prefs.getString("status","")),
                        "laps" to prefs.getInt("laps",0),"log" to prefs.getString("log",""),
                        "anchored" to JourneyService.anchored, "guidedStarted" to JourneyService.guidedStarted,
                        "duaShown" to JourneyService.duaShown, "cuePaused" to JourneyService.cuePaused,
                        "yamaniCalibrated" to JourneyService.yamaniCalibrated,
                        "estimatedAngle" to JourneyService.estimatedAngle, "center" to prefs.getBoolean("centerSet",false), "lastMode" to prefs.getString("lastMode",""),
                        "stage" to prefs.getInt("stage",0)))
                }
                "start" -> {
                    val mode = call.arguments as? String
                    if (mode !in listOf("road","practice","tawaf","guided") || mode == null || JourneyService.live || pending != null) {
                        result.error("session","Finish the current session before starting another.",null)
                    } else {
                        val need = mutableListOf<String>()
                        if (checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED)
                            need.addAll(listOf(Manifest.permission.ACCESS_COARSE_LOCATION,Manifest.permission.ACCESS_FINE_LOCATION))
                        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED)
                            need.add(Manifest.permission.POST_NOTIFICATIONS)
                        if (need.isEmpty()) launch(mode,result) else {
                            pending = mode; response = result
                            requestPermissions(need.toTypedArray(),42)
                        }
                    }
                }
                "stop","anchor","confirmBlackStone","confirmYamani" -> {
                    if(JourneyService.live) startService(Intent(this,JourneyService::class.java).setAction(call.method))
                    result.success(null)
                }
                "playTawafCue" -> {
                    JourneyService.playCue(this, call.arguments == "lap")
                    result.success(null)
                }
                "adjust" -> {
                    val delta = call.arguments as? Int ?: 0
                    if (JourneyService.live && prefs.getString("mode", "") == "guided") {
                        startService(Intent(this, JourneyService::class.java)
                            .setAction("correctGuided").putExtra("delta", delta))
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    val before = prefs.getInt("laps",0)
                    val n = (before + delta).coerceIn(0,7)
                    val time = SimpleDateFormat("HH:mm:ss",Locale.US).format(Date())
                    if (before != n) prefs.edit().putInt("laps",n)
                        .putString("log",(prefs.getString("log","") + "\n" + time + "  Manual count → " + n).trim()).apply()
                    if(n == 7 && JourneyService.live && prefs.getString("mode","") != "road")
                        startService(Intent(this,JourneyService::class.java).setAction("stop"))
                    result.success(null)
                }
                "stage" -> { prefs.edit().putInt("stage",(call.arguments as Int).coerceIn(0,6)).apply(); result.success(null) }
                "reset" -> { if(!JourneyService.live) prefs.edit().remove("laps").remove("log").remove("lastMode").apply(); result.success(null) }
                else -> result.notImplemented()
            }
        }
    }
    private fun launch(mode: String,result: MethodChannel.Result) {
        val permitted = checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        val visible = (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).areNotificationsEnabled()
        if (!permitted || !visible) {result.error("permission","Enable precise location and notifications in Android settings to start a session.",null); return}
        if (!(getSystemService(LOCATION_SERVICE) as LocationManager).isProviderEnabled(LocationManager.GPS_PROVIDER)) {
            result.error("gps","Turn on device location and try again.",null); return
        }
        try {
            val i = Intent(this,JourneyService::class.java).setAction(mode)
            if (Build.VERSION.SDK_INT >= 26) startForegroundService(i) else startService(i)
            if(mode != "road") prefs.edit().putString("lastMode",mode).apply()
            result.success(null)
        } catch (e: RuntimeException) { result.error("tracking","Android could not start tracking. Open the app and retry.",null) }
    }
    override fun onRequestPermissionsResult(code:Int, permissions:Array<String>, grants:IntArray) {
        super.onRequestPermissionsResult(code,permissions,grants)
        val mode = pending
        val r = response
        if (code == 42 && mode != null && r != null) {
            pending = null; response = null
            launch(mode,r)
        }
    }
}
