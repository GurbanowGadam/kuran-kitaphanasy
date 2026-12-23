package tm.kuran.kitaphanasy

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Prayer times: an approximate fix from Android's own LocationManager
        // (no Play Services SDK). Read on demand only; nothing leaves the phone.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tm.kuran.kitaphanasy/location")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(locationStatus())
                    "request" -> requestLocation(result)
                    "current" -> currentLocation(result)
                    "openSettings" -> {
                        startActivity(
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        )
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        // Tesbih: a clearly felt double pulse at the end of a round. Flutter's
        // HapticFeedback.heavyImpact is the same short tick as every bead on
        // Android. VIBRATE is already declared (notifications plugin).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tm.kuran.kitaphanasy/vibration")
            .setMethodCallHandler { call, result ->
                if (call.method != "roundDone") return@setMethodCallHandler result.notImplemented()
                val vibrator = if (Build.VERSION.SDK_INT >= 31) {
                    (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
                } else {
                    @Suppress("DEPRECATION")
                    getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                }
                if (!vibrator.hasVibrator()) return@setMethodCallHandler result.success(false)
                val pattern = longArrayOf(0, 140, 110, 220)
                if (Build.VERSION.SDK_INT >= 26) {
                    vibrator.vibrate(VibrationEffect.createWaveform(pattern, -1))
                } else {
                    @Suppress("DEPRECATION")
                    vibrator.vibrate(pattern, -1)
                }
                result.success(true)
            }
    }

    private fun granted() =
        checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

    /** "granted", "denied", or "blocked" (denied and Android will not ask again). */
    private fun locationStatus(): String = when {
        granted() -> "granted"
        getPreferences(Context.MODE_PRIVATE).getBoolean("location_asked", false) &&
            !shouldShowRequestPermissionRationale(Manifest.permission.ACCESS_COARSE_LOCATION) -> "blocked"
        else -> "denied"
    }

    private fun requestLocation(result: MethodChannel.Result) {
        if (granted()) return result.success("granted")
        if (permissionResult != null) return result.error("busy", "request pending", null)
        permissionResult = result
        getPreferences(Context.MODE_PRIVATE).edit().putBoolean("location_asked", true).apply()
        requestPermissions(arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION), LOCATION_REQUEST)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != LOCATION_REQUEST) return
        permissionResult?.success(locationStatus())
        permissionResult = null
    }

    /** {lat, lon} or an error: "denied", "off" (location switched off), "timeout". */
    private fun currentLocation(result: MethodChannel.Result) {
        if (!granted()) return result.error("denied", "no permission", null)
        val manager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val providers = buildList {
            if (Build.VERSION.SDK_INT >= 31) add(LocationManager.FUSED_PROVIDER)
            add(LocationManager.NETWORK_PROVIDER)
            add(LocationManager.PASSIVE_PROVIDER)
        }.filter { runCatching { manager.isProviderEnabled(it) }.getOrDefault(false) }
        if (providers.isEmpty() || (Build.VERSION.SDK_INT >= 28 && !manager.isLocationEnabled)) {
            return result.error("off", "location off", null)
        }
        // A fix from the last half hour is good enough for prayer times.
        val recent = providers.mapNotNull { runCatching { manager.getLastKnownLocation(it) }.getOrNull() }
            .filter { System.currentTimeMillis() - it.time < 30 * 60 * 1000 }
            .maxByOrNull { it.time }
        if (recent != null) return result.success(mapOf("lat" to recent.latitude, "lon" to recent.longitude))
        val provider = providers.first { it != LocationManager.PASSIVE_PROVIDER || providers.size == 1 }
        val handler = Handler(Looper.getMainLooper())
        var done = false
        fun finish(location: Location?) {
            if (done) return
            done = true
            if (location == null) result.error("timeout", "no fix", null)
            else result.success(mapOf("lat" to location.latitude, "lon" to location.longitude))
        }
        try {
            if (Build.VERSION.SDK_INT >= 30) {
                val cancel = CancellationSignal()
                manager.getCurrentLocation(provider, cancel, mainExecutor) { finish(it) }
                handler.postDelayed({ cancel.cancel(); finish(null) }, 20_000)
            } else {
                val listener = object : LocationListener {
                    override fun onLocationChanged(location: Location) {
                        manager.removeUpdates(this)
                        finish(location)
                    }
                    @Deprecated("Deprecated in Java")
                    override fun onStatusChanged(provider: String?, status: Int, extras: android.os.Bundle?) {}
                    override fun onProviderEnabled(provider: String) {}
                    override fun onProviderDisabled(provider: String) {}
                }
                @Suppress("DEPRECATION")
                manager.requestSingleUpdate(provider, listener, Looper.getMainLooper())
                handler.postDelayed({ manager.removeUpdates(listener); finish(null) }, 20_000)
            }
        } catch (e: SecurityException) {
            finish(null)
        }
    }

    companion object {
        private const val LOCATION_REQUEST = 4207
    }
}
