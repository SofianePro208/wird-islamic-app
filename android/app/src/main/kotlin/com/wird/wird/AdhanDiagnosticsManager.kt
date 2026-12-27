package com.wird.wird

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.app.AlarmManager
import android.app.NotificationManager

/**
 * Native Android diagnostics and system-settings launcher for ensuring
 * reliable background Adhan alarms, notifications, overlays, and Mosque DND.
 */
object AdhanDiagnosticsManager {
    fun getDiagnostics(context: Context): Map<String, Any> {
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val ignoringBattery = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            pm?.isIgnoringBatteryOptimizations(context.packageName) ?: false
        } else {
            true
        }

        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        val exactAlarms = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            am?.canScheduleExactAlarms() ?: false
        } else {
            true
        }

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        val notificationsEnabled = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            nm?.areNotificationsEnabled() ?: false
        } else {
            true
        }

        val overlayGranted = FloatingAdhkarManager.hasOverlayPermission(context)
        val dndGranted = MosqueDndManager.hasDndPermission(context)

        return mapOf(
            "isIgnoringBatteryOptimizations" to ignoringBattery,
            "canScheduleExactAlarms" to exactAlarms,
            "notificationsEnabled" to notificationsEnabled,
            "overlayPermissionGranted" to overlayGranted,
            "dndPermissionGranted" to dndGranted,
            "manufacturer" to (Build.MANUFACTURER ?: ""),
            "brand" to (Build.BRAND ?: ""),
            "model" to (Build.MODEL ?: ""),
            "sdkInt" to Build.VERSION.SDK_INT,
        )
    }

    fun openBatteryOptimizationSettings(activity: Activity): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (tryStart(activity, intent)) {
                return true
            }
        }
        return openAppDetailsSettings(activity)
    }

    fun openExactAlarmSettings(activity: Activity): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                data = Uri.parse("package:${activity.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (tryStart(activity, intent)) {
                return true
            }
        }
        return openAppDetailsSettings(activity)
    }

    fun openNotificationSettings(activity: Activity): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (tryStart(activity, intent)) {
                return true
            }
        }
        return openAppDetailsSettings(activity)
    }

    fun openOverlaySettings(activity: Activity): Boolean {
        return FloatingAdhkarManager.openOverlayPermissionSettings(activity)
    }

    fun openDndSettings(activity: Activity): Boolean {
        return MosqueDndManager.openDndPermissionSettings(activity)
    }

    fun openAppDetailsSettings(activity: Activity): Boolean {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.parse("package:${activity.packageName}")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return tryStart(activity, intent)
    }

    private fun tryStart(activity: Activity, intent: Intent): Boolean {
        return try {
            activity.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }
}
