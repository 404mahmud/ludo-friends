package com.ludofriends.ludo_friends

import android.os.Handler
import android.os.Looper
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
                else -> result.notImplemented()
            }
        }
    }
}
