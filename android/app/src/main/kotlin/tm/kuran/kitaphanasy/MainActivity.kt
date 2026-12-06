package tm.kuran.kitaphanasy

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
}
