package com.ludofriends.ludo_friends

import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ludo/app").setMethodCallHandler { call, result ->
            when (call.method) {
                // Copies this installed app's APK to the cache with a friendly
                // name, so it can be shared with friends.
                "copyApk" -> Thread {
                    try {
                        val dir = File(cacheDir, "app_share").apply { mkdirs() }
                        val out = File(dir, "LudoFriends.apk")
                        File(applicationInfo.sourceDir).copyTo(out, overwrite = true)
                        Handler(Looper.getMainLooper()).post { result.success(out.absolutePath) }
                    } catch (e: Exception) {
                        Handler(Looper.getMainLooper()).post { result.error("copy_failed", e.message, null) }
                    }
                }.start()
                // Buzzes the motor directly. Android's touch haptics are
                // skipped when the phone's "vibrate on touch" is off, and some
                // phones ignore the light ones, so games vibrate this way.
                // timings: off/on pairs in ms; amplitudes 1..255 for each.
                "vibrate" -> {
                    val timings = (call.argument<List<Int>>("timings") ?: listOf(0, 30)).map { it.toLong() }.toLongArray()
                    val amps = (call.argument<List<Int>>("amplitudes") ?: listOf(0, 255)).toIntArray()
                    vibrate(timings, amps)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun vibrate(timings: LongArray, amplitudes: IntArray) {
        val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= 31) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
        if (vibrator == null || !vibrator.hasVibrator()) return
        if (Build.VERSION.SDK_INT >= 26) {
            val amps = if (vibrator.hasAmplitudeControl()) amplitudes
                else IntArray(amplitudes.size) { if (amplitudes[it] == 0) 0 else VibrationEffect.DEFAULT_AMPLITUDE }
            val effect = VibrationEffect.createWaveform(timings, amps, -1)
            if (Build.VERSION.SDK_INT >= 33) {
                vibrator.vibrate(effect, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_MEDIA))
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(effect, AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME).build())
            }
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(timings, -1)
        }
    }
}
