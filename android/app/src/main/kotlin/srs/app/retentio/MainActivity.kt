package srs.app.retentio

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "srs.app.retentio/download_service")
        DownloadService.onRunning = { channel.invokeMethod("running", it) }
        channel.setMethodCallHandler { call, result ->
            val service = Intent(this, DownloadService::class.java)
            when (call.method) {
                "start" -> try {
                    // Not startForegroundService: a stop right after it would crash the app.
                    startService(service)
                    result.success(null)
                } catch (e: IllegalStateException) {
                    result.error("not_allowed", e.message, null)
                }
                "stop" -> {
                    stopService(service)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        DownloadService.onRunning = null
        stopService(Intent(this, DownloadService::class.java))
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
