package com.wird.wird

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

/**
 * Android 14+ compliant `specialUse` foreground service that displays a single
 * floating Dhikr card and stops itself cleanly as soon as the card closes.
 *
 * Gracefully falls back to direct overlay display if the OS restricts background
 * foreground-service starts on Android 12+.
 */
class FloatingAdhkarService : Service() {
    companion object {
        private const val CHANNEL_ID = "wird_floating_adhkar_channel"
        private const val NOTIF_ID = 8902
        const val EXTRA_IS_PREVIEW = "is_preview"
        const val EXTRA_OVERRIDE_JSON = "override_json"

        fun startShow(
            context: Context,
            isPreview: Boolean,
            overrideConfigJson: String? = null,
        ) {
            val intent = Intent(context, FloatingAdhkarService::class.java).apply {
                putExtra(EXTRA_IS_PREVIEW, isPreview)
                if (!overrideConfigJson.isNullOrBlank()) {
                    putExtra(EXTRA_OVERRIDE_JSON, overrideConfigJson)
                }
            }
            try {
                ContextCompat.startForegroundService(context, intent)
            } catch (_: Exception) {
                // Android 12+ may restrict FGS start in rare battery states; show safely without crashing.
                FloatingAdhkarManager.showOverlay(
                    context = context,
                    isPreview = isPreview,
                    overrideConfigJson = overrideConfigJson,
                )
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureForegroundNotification()

        val isPreview = intent?.getBooleanExtra(EXTRA_IS_PREVIEW, false) ?: false
        val overrideJson = intent?.getStringExtra(EXTRA_OVERRIDE_JSON)

        val shown = FloatingAdhkarManager.showOverlay(
            context = applicationContext,
            isPreview = isPreview,
            overrideConfigJson = overrideJson,
            onDismissed = { stopSelf(startId) },
        )
        if (!shown) {
            stopSelf(startId)
        }
        return START_NOT_STICKY
    }

    private fun ensureForegroundNotification() {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && manager != null) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "الأذكار العائمة",
                NotificationManager.IMPORTANCE_MIN,
            ).apply {
                description = "إشعار خفيف أثناء عرض بطاقة الذكر العائم"
                setShowBadge(false)
            }
            manager.createNotificationChannel(channel)
        }

        val notification: Notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("وِرد — الأذكار العائمة")
            .setContentText("تذكير لطيف بذكر الله")
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setSilent(true)
            .setOngoing(true)
            .build()

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(
                    NOTIF_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
                )
            } else {
                startForeground(NOTIF_ID, notification)
            }
        } catch (_: Exception) {
            // Android 14-16 may block FGS promotion if notification permission is missing;
            // still allow WindowManager overlay display below since overlay permission is granted.
        }
    }
}
