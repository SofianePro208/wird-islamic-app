package com.wird.wird

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

data class WidgetPrayerItem(
    val key: String,
    val labelAr: String,
    val timeMs: Long,
    val timeText: String,
)

data class WidgetDaySnapshot(
    val dateKey: String,
    val hijriAr: String,
    val gregorianAr: String,
    val prayers: List<WidgetPrayerItem>,
    val tomorrowFajrMs: Long,
    val tomorrowFajrText: String,
)

data class WidgetActiveState(
    val cityNameAr: String,
    val hijriAr: String,
    val gregorianAr: String,
    val prayers: List<WidgetPrayerItem>,
    val nextPrayerKey: String?,
    val nextPrayerLabel: String,
    val nextPrayerTimeText: String,
    val nextPrayerMs: Long,
    val isTomorrow: Boolean,
)

/**
 * Shared local store, RemoteViews renderer, and battery-efficient boundary
 * alarm scheduler for Wird's compact and expanded Android home screen widgets.
 *
 * Zero polling timers are used: a single AlarmManager broadcast fires only at
 * the next prayer transition or midnight boundary.
 */
object WirdWidgetStore {
    private const val PREFS_NAME = "wird_widget_prefs"
    private const val KEY_SNAPSHOT_JSON = "snapshot_json"
    private const val ALARM_REQUEST_CODE = 8801
    private const val OPEN_PRAYER_REQUEST_CODE = 8802
    const val ACTION_UPDATE_WIDGETS = "com.wird.wird.ACTION_UPDATE_WIDGETS"
    const val EXTRA_ROUTE = "wird_route"
    const val ROUTE_PRAYER_TIMES = "/prayer-times"

    fun saveSnapshot(context: Context, payloadJson: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SNAPSHOT_JSON, payloadJson)
            .apply()
    }

    private fun readSnapshot(context: Context): JSONObject? {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_SNAPSHOT_JSON, null) ?: return null
        return try {
            JSONObject(raw)
        } catch (_: Exception) {
            null
        }
    }

    private fun resolveActiveState(context: Context, nowMs: Long): WidgetActiveState? {
        val root = readSnapshot(context) ?: return null
        val city = root.optString("cityNameAr", "الجزائر العاصمة")
        val daysArr = root.optJSONArray("days") ?: return null
        if (daysArr.length() == 0) return null

        val days = mutableListOf<WidgetDaySnapshot>()
        for (i in 0 until daysArr.length()) {
            val dayObj = daysArr.optJSONObject(i) ?: continue
            val pArr = dayObj.optJSONArray("prayers") ?: JSONArray()
            val prayers = mutableListOf<WidgetPrayerItem>()
            for (j in 0 until pArr.length()) {
                val pObj = pArr.optJSONObject(j) ?: continue
                prayers.add(
                    WidgetPrayerItem(
                        key = pObj.optString("key"),
                        labelAr = pObj.optString("labelAr"),
                        timeMs = pObj.optLong("timeMs"),
                        timeText = pObj.optString("timeText", "--:--"),
                    ),
                )
            }
            if (prayers.isNotEmpty()) {
                days.add(
                    WidgetDaySnapshot(
                        dateKey = dayObj.optString("dateKey"),
                        hijriAr = dayObj.optString("hijriAr"),
                        gregorianAr = dayObj.optString("gregorianAr"),
                        prayers = prayers,
                        tomorrowFajrMs = dayObj.optLong("tomorrowFajrMs"),
                        tomorrowFajrText = dayObj.optString("tomorrowFajrText", "--:--"),
                    ),
                )
            }
        }
        if (days.isEmpty()) return null

        val todayKey = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(nowMs))
        val activeDay = days.firstOrNull { it.dateKey == todayKey }
            ?: days.firstOrNull { day -> day.prayers.any { it.timeMs > nowMs } || day.tomorrowFajrMs > nowMs }
            ?: days.last()

        val upcoming = activeDay.prayers.firstOrNull { it.timeMs > nowMs }
        return if (upcoming != null) {
            WidgetActiveState(
                cityNameAr = city,
                hijriAr = activeDay.hijriAr,
                gregorianAr = activeDay.gregorianAr,
                prayers = activeDay.prayers,
                nextPrayerKey = upcoming.key,
                nextPrayerLabel = upcoming.labelAr,
                nextPrayerTimeText = upcoming.timeText,
                nextPrayerMs = upcoming.timeMs,
                isTomorrow = false,
            )
        } else {
            // Past Isha: look up tomorrow's snapshot Fajr or fallback to activeDay.tomorrowFajrMs.
            val activeIdx = days.indexOf(activeDay)
            val nextDay = if (activeIdx in 0 until days.lastIndex) days[activeIdx + 1] else null
            val nextFajrMs = nextDay?.prayers?.firstOrNull()?.timeMs ?: activeDay.tomorrowFajrMs
            val nextFajrText = nextDay?.prayers?.firstOrNull()?.timeText ?: activeDay.tomorrowFajrText
            WidgetActiveState(
                cityNameAr = city,
                hijriAr = activeDay.hijriAr,
                gregorianAr = activeDay.gregorianAr,
                prayers = activeDay.prayers,
                nextPrayerKey = "fajr",
                nextPrayerLabel = "الفجر (غداً)",
                nextPrayerTimeText = nextFajrText,
                nextPrayerMs = nextFajrMs,
                isTomorrow = true,
            )
        }
    }

    private fun buildPrayerTapIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(EXTRA_ROUTE, ROUTE_PRAYER_TIMES)
        }
        return PendingIntent.getActivity(
            context,
            OPEN_PRAYER_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun bindCountdownChronometer(views: RemoteViews, viewId: Int, targetMs: Long, nowMs: Long) {
        val remainingMs = (targetMs - nowMs).coerceAtLeast(0L)
        val base = SystemClock.elapsedRealtime() + remainingMs
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            views.setChronometerCountDown(viewId, true)
        }
        views.setChronometer(viewId, base, null, remainingMs > 0L)
    }

    fun updateCompactWidgets(context: Context, manager: AppWidgetManager, widgetIds: IntArray) {
        val nowMs = System.currentTimeMillis()
        val state = resolveActiveState(context, nowMs)
        val tapIntent = buildPrayerTapIntent(context)

        for (widgetId in widgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_compact)
            views.setOnClickPendingIntent(R.id.widget_compact_root, tapIntent)
            if (state != null) {
                views.setTextViewText(R.id.widget_compact_city, state.cityNameAr)
                views.setTextViewText(R.id.widget_compact_prayer_name, state.nextPrayerLabel)
                views.setTextViewText(R.id.widget_compact_prayer_time, state.nextPrayerTimeText)
                bindCountdownChronometer(views, R.id.widget_compact_countdown, state.nextPrayerMs, nowMs)
            } else {
                views.setTextViewText(R.id.widget_compact_city, "تطبيق وِرد")
                views.setTextViewText(R.id.widget_compact_prayer_name, "افتح لتحديث المواقيت")
                views.setTextViewText(R.id.widget_compact_prayer_time, "--:--")
                views.setChronometer(R.id.widget_compact_countdown, SystemClock.elapsedRealtime(), null, false)
            }
            manager.updateAppWidget(widgetId, views)
        }
    }

    fun updateExpandedWidgets(context: Context, manager: AppWidgetManager, widgetIds: IntArray) {
        val nowMs = System.currentTimeMillis()
        val state = resolveActiveState(context, nowMs)
        val tapIntent = buildPrayerTapIntent(context)

        val slotIds = mapOf(
            "fajr" to Triple(R.id.slot_fajr, R.id.label_fajr, R.id.time_fajr),
            "dhuhr" to Triple(R.id.slot_dhuhr, R.id.label_dhuhr, R.id.time_dhuhr),
            "asr" to Triple(R.id.slot_asr, R.id.label_asr, R.id.time_asr),
            "maghrib" to Triple(R.id.slot_maghrib, R.id.label_maghrib, R.id.time_maghrib),
            "isha" to Triple(R.id.slot_isha, R.id.label_isha, R.id.time_isha),
        )

        val normalText = ContextCompat.getColor(context, R.color.widget_text_primary)
        val normalSub = ContextCompat.getColor(context, R.color.widget_text_secondary)
        val highlightText = ContextCompat.getColor(context, R.color.widget_highlight_text)
        val highlightSub = ContextCompat.getColor(context, R.color.widget_highlight_subtext)

        for (widgetId in widgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_expanded)
            views.setOnClickPendingIntent(R.id.widget_expanded_root, tapIntent)
            if (state != null) {
                views.setTextViewText(R.id.widget_expanded_hijri, state.hijriAr)
                views.setTextViewText(R.id.widget_expanded_gregorian, state.gregorianAr)
                views.setTextViewText(R.id.widget_expanded_city, state.cityNameAr)
                views.setTextViewText(R.id.widget_expanded_next_label, "القادمة: ${state.nextPrayerLabel}")
                views.setTextViewText(R.id.widget_expanded_next_time, state.nextPrayerTimeText)
                bindCountdownChronometer(views, R.id.widget_expanded_countdown, state.nextPrayerMs, nowMs)

                for (prayer in state.prayers) {
                    val triple = slotIds[prayer.key] ?: continue
                    val isNext = !state.isTomorrow && state.nextPrayerKey == prayer.key
                    views.setTextViewText(triple.second, prayer.labelAr)
                    views.setTextViewText(triple.third, prayer.timeText)
                    views.setInt(
                        triple.first,
                        "setBackgroundResource",
                        if (isNext) R.drawable.widget_highlight_bg else R.drawable.widget_cell_bg,
                    )
                    views.setTextColor(triple.second, if (isNext) highlightSub else normalSub)
                    views.setTextColor(triple.third, if (isNext) highlightText else normalText)
                }
            } else {
                views.setTextViewText(R.id.widget_expanded_hijri, "وِرد — مواقيت الصلاة")
                views.setTextViewText(R.id.widget_expanded_gregorian, "افتح التطبيق لمزامنة المواقيت")
                views.setTextViewText(R.id.widget_expanded_city, "الجزائر العاصمة")
                views.setTextViewText(R.id.widget_expanded_next_label, "الصلاة القادمة")
                views.setTextViewText(R.id.widget_expanded_next_time, "--:--")
                views.setChronometer(R.id.widget_expanded_countdown, SystemClock.elapsedRealtime(), null, false)
            }
            manager.updateAppWidget(widgetId, views)
        }
    }

    fun updateAllWidgetsAndScheduleNext(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val compactIds = manager.getAppWidgetIds(
            ComponentName(context, WirdCompactWidgetProvider::class.java),
        )
        val expandedIds = manager.getAppWidgetIds(
            ComponentName(context, WirdExpandedWidgetProvider::class.java),
        )

        if (compactIds.isNotEmpty()) {
            updateCompactWidgets(context, manager, compactIds)
        }
        if (expandedIds.isNotEmpty()) {
            updateExpandedWidgets(context, manager, expandedIds)
        }
        if (compactIds.isNotEmpty() || expandedIds.isNotEmpty()) {
            scheduleNextBoundaryAlarm(context)
        } else {
            cancelBoundaryAlarm(context)
        }
    }

    fun scheduleNextBoundaryAlarm(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val nowMs = System.currentTimeMillis()
        val state = resolveActiveState(context, nowMs)

        // Next local midnight boundary.
        val midnight = Calendar.getInstance().apply {
            timeInMillis = nowMs
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 1)
            set(Calendar.MILLISECOND, 0)
            add(Calendar.DAY_OF_YEAR, 1)
        }.timeInMillis

        val nextPrayerTrigger = if (state != null && state.nextPrayerMs > nowMs) {
            state.nextPrayerMs + 1000L
        } else {
            midnight
        }
        val triggerAtMs = minOf(nextPrayerTrigger, midnight).coerceAtLeast(nowMs + 15_000L)

        val intent = Intent(context, WirdWidgetUpdateReceiver::class.java).apply {
            action = ACTION_UPDATE_WIDGETS
        }
        val pending = PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        try {
            val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                alarmManager.canScheduleExactAlarms()
            } else {
                true
            }
            if (canExact) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pending)
            } else {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pending)
            }
        } catch (_: SecurityException) {
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pending)
        }
    }

    fun cancelBoundaryAlarm(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, WirdWidgetUpdateReceiver::class.java).apply {
            action = ACTION_UPDATE_WIDGETS
        }
        val pending = PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        alarmManager.cancel(pending)
    }
}
