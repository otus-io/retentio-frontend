package srs.app.retentio

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log

/**
 * Keeps the app's network on while decks download and the app is not in front: Android cuts it for
 * apps in the background. The downloads themselves run in Dart and in background_downloader.
 */
class DownloadService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIFICATION_ID, notification(), ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            } else {
                startForeground(NOTIFICATION_ID, notification())
            }
            onRunning?.invoke(true)
        } catch (e: IllegalStateException) {
            // The app left the front before this ran, or used up the daily time.
            Log.w(TAG, "Not allowed to run: $e")
            stopSelf()
        }
        return START_NOT_STICKY
    }

    /** The daily time Android 15+ allows is used up; not stopping now would crash the app. */
    override fun onTimeout(startId: Int, fgsType: Int) {
        Log.w(TAG, "Stopped by the daily time limit")
        stopSelf()
    }

    override fun onTaskRemoved(rootIntent: Intent?) = stopSelf()

    override fun onDestroy() {
        onRunning?.invoke(false)
        super.onDestroy()
    }

    private fun notification(): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    getString(R.string.download_channel),
                    NotificationManager.IMPORTANCE_LOW,
                ),
            )
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val open = PendingIntent.getActivity(
            this,
            0,
            packageManager.getLaunchIntentForPackage(packageName),
            PendingIntent.FLAG_IMMUTABLE,
        )
        return builder
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(getString(R.string.download_notification))
            .setContentIntent(open)
            .setOngoing(true)
            .build()
    }

    companion object {
        private const val TAG = "DownloadService"
        private const val CHANNEL_ID = "deck_downloads"
        private const val NOTIFICATION_ID = 1001

        /** Told on the main thread when the service starts to run in the foreground and when it ends. */
        var onRunning: ((Boolean) -> Unit)? = null
    }
}
