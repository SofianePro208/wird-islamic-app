package com.wird.wird

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject

/**
 * Manages optional Mosque Auto-Silent (Android Do Not Disturb / Alarms-Only)
 * windows tied to prayer schedules.
 *
 * Safety guarantee: before altering `interruptionFilter`, the previous filter
 * and deadline are saved durably in SharedPreferences. On restore alarm, manual
 * restore, app config update, boot, or time change, any overdue silence window
 * is immediately restored so the phone can never remain stuck silent.
 */
object MosqueDndManager {
    private const val PREFS_NAME = "wird_mosque_dnd_prefs"
    private const val KEY_CONFIG_JSON = "config_json"
    private const val KEY_IS_SILENCED = "is_silenced_by_app"
    private const val KEY_PREV_FILTER = "prev_interruption_filter"
    private const val KEY_RESTORE_AT_MS = "restore_at_ms"

    private const val REQ_START = 9201
    private const val REQ_RESTORE = 9202

    const val ACTION_MOSQUE_DND_START = "com.wird.wird.ACTION_MOSQUE_DND_START"
    const val ACTION_MOSQUE_DND_RESTORE = "com.wird.wird.ACTION_MOSQUE_DND_RESTORE"
    const val EXTRA_END_MS = "extra_end_ms"

    fun hasDndPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return true
        }
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return false
        return nm.isNotificationPolicyAccessGranted
    }

    fun openDndPermissionSettings(context: Context): Boolean {
        return try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
            } else {
                Intent(Settings.ACTION_SETTINGS)
            }.apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        } catch (_: Exception) {
            try {
                val fallback = Intent(Settings.ACTION_SETTINGS).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(fallback)
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    fun isCurrentlySilenced(context: Context): Boolean =
        prefs(context).getBoolean(KEY_IS_SILENCED, false)

    fun saveConfigAndSchedule(context: Context, payloadJson: String) {
        prefs(context).edit().putString(KEY_CONFIG_JSON, payloadJson).apply()
        checkAndRestoreIfOverdue(context)
        val config = readConfig(context)
        if (!config.optBoolean("enabled", false) || !hasDndPermission(context)) {
            cancelStartAlarm(context)
            return
        }
        scheduleNextStartAlarm(context)
    }

    fun activateSilence(context: Context, endMs: Long) {
        val nowMs = System.currentTimeMillis()
        if (endMs <= nowMs) {
            restoreIfOverdueAndScheduleNext(context)
            return
        }
        val config = readConfig(context)
        if (!config.optBoolean("enabled", false) || !hasDndPermission(context)) {
            scheduleNextStartAlarm(context)
            return
        }
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        val sp = prefs(context)
        val alreadySilenced = sp.getBoolean(KEY_IS_SILENCED, false)
        val editor = sp.edit()
        if (!alreadySilenced) {
            editor.putInt(KEY_PREV_FILTER, nm.currentInterruptionFilter)
            editor.putBoolean(KEY_IS_SILENCED, true)
        }
        editor.putLong(KEY_RESTORE_AT_MS, endMs).apply()

        try {
            // Keep alarms audible (e.g. Fajr/safety alarms) while muting calls & alerts.
            nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALARMS)
        } catch (_: SecurityException) {
            sp.edit()
                .putBoolean(KEY_IS_SILENCED, false)
                .putLong(KEY_RESTORE_AT_MS, 0L)
                .apply()
            return
        }

        scheduleRestoreAlarm(context, endMs)
        scheduleNextStartAlarm(context, afterMs = nowMs + 60_000L)
    }

    fun activateManualSilence(context: Context, durationMinutes: Int = 30): Boolean {
        if (!hasDndPermission(context)) {
            return false
        }
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return false
        val endMs = System.currentTimeMillis() + durationMinutes.coerceIn(5, 120) * 60_000L
        val sp = prefs(context)
        val alreadySilenced = sp.getBoolean(KEY_IS_SILENCED, false)
        val editor = sp.edit()
        if (!alreadySilenced) {
            editor.putInt(KEY_PREV_FILTER, nm.currentInterruptionFilter)
            editor.putBoolean(KEY_IS_SILENCED, true)
        }
        editor.putLong(KEY_RESTORE_AT_MS, endMs).apply()

        return try {
            nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALARMS)
            scheduleRestoreAlarm(context, endMs)
            true
        } catch (_: SecurityException) {
            sp.edit()
                .putBoolean(KEY_IS_SILENCED, false)
                .putLong(KEY_RESTORE_AT_MS, 0L)
                .apply()
            false
        }
    }

    fun restoreNow(context: Context): Boolean {
        cancelRestoreAlarm(context)
        val sp = prefs(context)
        val wasSilenced = sp.getBoolean(KEY_IS_SILENCED, false)
        val prevFilter = sp.getInt(KEY_PREV_FILTER, NotificationManager.INTERRUPTION_FILTER_ALL)
        sp.edit()
            .putBoolean(KEY_IS_SILENCED, false)
            .putLong(KEY_RESTORE_AT_MS, 0L)
            .apply()

        if (wasSilenced && hasDndPermission(context)) {
            try {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                nm?.setInterruptionFilter(prevFilter)
            } catch (_: SecurityException) {
                // Permission may have been revoked while silent; state cleared cleanly.
            }
        }
        scheduleNextStartAlarm(context)
        return wasSilenced
    }

    fun handleBootOrTimeChange(context: Context) {
        restoreIfOverdueAndScheduleNext(context)
    }

    private fun restoreIfOverdueAndScheduleNext(context: Context) {
        checkAndRestoreIfOverdue(context)
        if (readConfig(context).optBoolean("enabled", false) && hasDndPermission(context)) {
            scheduleNextStartAlarm(context)
        } else {
            cancelStartAlarm(context)
        }
    }

    fun checkAndRestoreIfOverdue(context: Context) {
        val sp = prefs(context)
        if (!sp.getBoolean(KEY_IS_SILENCED, false)) {
            return
        }
        val restoreAt = sp.getLong(KEY_RESTORE_AT_MS, 0L)
        val nowMs = System.currentTimeMillis()
        if (restoreAt <= 0L || nowMs >= restoreAt) {
            restoreNow(context)
        } else {
            scheduleRestoreAlarm(context, restoreAt)
        }
    }

    private fun scheduleNextStartAlarm(
        context: Context,
        afterMs: Long = System.currentTimeMillis(),
    ) {
        cancelStartAlarm(context)
        val config = readConfig(context)
        if (!config.optBoolean("enabled", false) || !hasDndPermission(context)) {
            return
        }
        val windows = config.optJSONArray("windows") ?: JSONArray()
        var bestStart = Long.MAX_VALUE
        var bestEnd = 0L
        for (i in 0 until windows.length()) {
            val obj = windows.optJSONObject(i) ?: continue
            val startMs = obj.optLong("startMs", 0L)
            val endMs = obj.optLong("endMs", 0L)
            if (startMs > afterMs && endMs > startMs && startMs < bestStart) {
                bestStart = startMs
                bestEnd = endMs
            }
        }
        if (bestStart == Long.MAX_VALUE || bestEnd <= bestStart) {
            return
        }

        val intent = Intent(context, MosqueDndReceiver::class.java).apply {
            action = ACTION_MOSQUE_DND_START
            putExtra(EXTRA_END_MS, bestEnd)
        }
        val pending = PendingIntent.getBroadcast(
            context,
            REQ_START,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        scheduleAlarm(context, bestStart, pending)
    }

    private fun scheduleRestoreAlarm(context: Context, triggerAtMs: Long) {
        val intent = Intent(context, MosqueDndReceiver::class.java).apply {
            action = ACTION_MOSQUE_DND_RESTORE
        }
        val pending = PendingIntent.getBroadcast(
            context,
            REQ_RESTORE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        scheduleAlarm(context, triggerAtMs, pending)
    }

    private fun scheduleAlarm(context: Context, triggerAtMs: Long, pending: PendingIntent) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        try {
            val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                am.canScheduleExactAlarms()
            } else {
                true
            }
            if (canExact) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pending)
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pending)
            }
        } catch (_: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pending)
        }
    }

    private fun cancelStartAlarm(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, MosqueDndReceiver::class.java).apply {
            action = ACTION_MOSQUE_DND_START
        }
        val pending = PendingIntent.getBroadcast(
            context,
            REQ_START,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        am.cancel(pending)
    }

    private fun cancelRestoreAlarm(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, MosqueDndReceiver::class.java).apply {
            action = ACTION_MOSQUE_DND_RESTORE
        }
        val pending = PendingIntent.getBroadcast(
            context,
            REQ_RESTORE,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        am.cancel(pending)
    }

    private fun readConfig(context: Context): JSONObject {
        val raw = prefs(context).getString(KEY_CONFIG_JSON, null)
        return try {
            if (raw.isNullOrBlank()) JSONObject() else JSONObject(raw)
        } catch (_: Exception) {
            JSONObject()
        }
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
}
