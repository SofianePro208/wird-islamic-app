package com.wird.wird

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.os.Build
import android.os.SystemClock
import android.util.TypedValue
import android.view.View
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

data class ResolvedWidgetColors(
    val useCustomStyle: Boolean,
    val bgColor: Int,
    val borderColor: Int,
    val badgeBgColor: Int,
    val textPrimary: Int,
    val textSecondary: Int,
    val accent: Int,
    val gold: Int,
    val cornerRadiusDp: Int,
    val opacity: Float,
    val fontScale: Float,
    val showHijriDate: Boolean,
    val showCityName: Boolean,
    val showCountdown: Boolean,
    val showDailyDhikr: Boolean,
    val useArabicDigits: Boolean,
)

/**
 * Shared local store, anti-aliased Rounded-Bitmap renderer, digit formatter,
 * and battery-efficient boundary alarm scheduler for all 6 Wird Android widgets.
 */
object WirdWidgetStore {
    private const val PREFS_NAME = "wird_widget_prefs"
    private const val KEY_SNAPSHOT_JSON = "snapshot_json"
    private const val KEY_EXTRA_SNAPSHOT_JSON = "extra_snapshot_json"
    private const val KEY_STYLE_JSON = "style_json"
    private const val KEY_ADHKAR_CURSOR = "adhkar_cursor"

    private const val ALARM_REQUEST_CODE = 8801
    private const val OPEN_PRAYER_REQUEST_CODE = 8802
    private const val OPEN_AYAH_REQUEST_CODE = 8803
    private const val OPEN_ADHKAR_REQUEST_CODE = 8804
    private const val REFRESH_ADHKAR_REQUEST_CODE = 8805
    private const val OPEN_HIJRI_REQUEST_CODE = 8806
    private const val OPEN_KHATMAH_REQUEST_CODE = 8807

    const val ACTION_UPDATE_WIDGETS = "com.wird.wird.ACTION_UPDATE_WIDGETS"
    const val ACTION_REFRESH_ADHKAR_WIDGET = "com.wird.wird.ACTION_REFRESH_ADHKAR_WIDGET"
    const val EXTRA_ROUTE = "wird_route"
    const val ROUTE_PRAYER_TIMES = "/prayer-times"

    private val EASTERN_DIGITS = charArrayOf('٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩')

    fun formatDigits(input: String, useArabicDigits: Boolean): String {
        if (input.isEmpty()) return input
        val sb = StringBuilder(input.length)
        for (ch in input) {
            when {
                useArabicDigits && ch in '0'..'9' -> sb.append(EASTERN_DIGITS[ch - '0'])
                !useArabicDigits && ch in '٠'..'٩' -> sb.append(('0' + (ch - '٠')))
                !useArabicDigits && ch in '۰'..'۹' -> sb.append(('0' + (ch - '۰')))
                else -> sb.append(ch)
            }
        }
        return sb.toString()
    }

    fun saveSnapshot(context: Context, payloadJson: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SNAPSHOT_JSON, payloadJson)
            .apply()
    }

    fun saveExtraSnapshot(context: Context, payloadJson: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_EXTRA_SNAPSHOT_JSON, payloadJson)
            .apply()
    }

    fun saveStyle(context: Context, styleJson: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_STYLE_JSON, styleJson)
            .apply()
    }

    private fun readJson(context: Context, key: String): JSONObject? {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(key, null) ?: return null
        return try {
            JSONObject(raw)
        } catch (_: Exception) {
            null
        }
    }

    private fun resolveUseArabicDigits(context: Context, styleObj: JSONObject?): Boolean {
        val snapObj = readJson(context, KEY_SNAPSHOT_JSON)
        if (snapObj != null && snapObj.has("useArabicDigits")) {
            return snapObj.optBoolean("useArabicDigits", false)
        }
        if (styleObj != null && styleObj.has("useArabicDigits")) {
            return styleObj.optBoolean("useArabicDigits", false)
        }
        val extraObj = readJson(context, KEY_EXTRA_SNAPSHOT_JSON)
        if (extraObj != null && extraObj.has("useArabicDigits")) {
            return extraObj.optBoolean("useArabicDigits", false)
        }
        return false
    }

    private fun resolveColors(context: Context): ResolvedWidgetColors {
        val defaultBg = ContextCompat.getColor(context, R.color.widget_bg)
        val defaultBorder = ContextCompat.getColor(context, R.color.widget_border)
        val defaultBadge = ContextCompat.getColor(context, R.color.widget_badge_bg)
        val defaultPrimary = ContextCompat.getColor(context, R.color.widget_text_primary)
        val defaultSecondary = ContextCompat.getColor(context, R.color.widget_text_secondary)
        val defaultAccent = ContextCompat.getColor(context, R.color.widget_accent)
        val defaultGold = ContextCompat.getColor(context, R.color.widget_gold)

        val styleObj = readJson(context, KEY_STYLE_JSON)
        val fontScale = (styleObj?.optDouble("fontScale", 1.0) ?: 1.0).toFloat().coerceIn(0.82f, 1.25f)
        val showHijri = styleObj?.optBoolean("showHijriDate", true) ?: true
        val showCity = styleObj?.optBoolean("showCityName", true) ?: true
        val showCountdown = styleObj?.optBoolean("showCountdown", true) ?: true
        val showDailyDhikr = styleObj?.optBoolean("showDailyDhikr", true) ?: true
        val useArabicDigits = resolveUseArabicDigits(context, styleObj)

        if (styleObj == null || styleObj.optBoolean("useSystemDefault", true)) {
            return ResolvedWidgetColors(
                useCustomStyle = false,
                bgColor = defaultBg,
                borderColor = defaultBorder,
                badgeBgColor = defaultBadge,
                textPrimary = defaultPrimary,
                textSecondary = defaultSecondary,
                accent = defaultAccent,
                gold = defaultGold,
                cornerRadiusDp = 20,
                opacity = 1.0f,
                fontScale = fontScale,
                showHijriDate = showHijri,
                showCityName = showCity,
                showCountdown = showCountdown,
                showDailyDhikr = showDailyDhikr,
                useArabicDigits = useArabicDigits,
            )
        }

        val opacity = styleObj.optDouble("opacity", 0.96).toFloat().coerceIn(0f, 1f)
        val rawBg = styleObj.optInt("bgColorArgb", defaultBg)
        val textPrimary = styleObj.optInt("textColorArgb", defaultPrimary) or 0xFF000000.toInt()
        val accent = styleObj.optInt("accentColorArgb", defaultAccent) or 0xFF000000.toInt()
        val radiusDp = styleObj.optInt("cornerRadiusDp", 20).coerceIn(8, 28)

        val bgAlpha = (opacity * 255f).toInt().coerceIn(0, 255)
        val bgColor = Color.argb(bgAlpha, Color.red(rawBg), Color.green(rawBg), Color.blue(rawBg))
        val borderAlpha = if (opacity <= 0.02f) 0 else (opacity * 115f).toInt().coerceIn(28, 125)
        val borderColor = Color.argb(borderAlpha, Color.red(accent), Color.green(accent), Color.blue(accent))
        val badgeAlpha = if (opacity <= 0.02f) 0 else (opacity * 46f).toInt().coerceIn(14, 52)
        val badgeBg = Color.argb(badgeAlpha, Color.red(accent), Color.green(accent), Color.blue(accent))
        val textSecondary = Color.argb(204, Color.red(textPrimary), Color.green(textPrimary), Color.blue(textPrimary))

        return ResolvedWidgetColors(
            useCustomStyle = true,
            bgColor = bgColor,
            borderColor = borderColor,
            badgeBgColor = badgeBg,
            textPrimary = textPrimary,
            textSecondary = textSecondary,
            accent = accent,
            gold = accent,
            cornerRadiusDp = radiusDp,
            opacity = opacity,
            fontScale = fontScale,
            showHijriDate = showHijri,
            showCityName = showCity,
            showCountdown = showCountdown,
            showDailyDhikr = showDailyDhikr,
            useArabicDigits = useArabicDigits,
        )
    }

    private fun dpToPx(context: Context, dp: Float): Float {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            dp,
            context.resources.displayMetrics,
        )
    }

    private fun renderRoundedBitmap(
        widthPx: Int,
        heightPx: Int,
        radiusPx: Float,
        fillColor: Int,
        borderColor: Int,
        strokeWidthPx: Float,
    ): Bitmap {
        val w = widthPx.coerceIn(64, 720)
        val h = heightPx.coerceIn(32, 520)
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val inset = if (Color.alpha(borderColor) > 0) strokeWidthPx / 2f else 0f
        val rect = RectF(inset, inset, w - inset, h - inset)
        val clampedRadius = radiusPx.coerceAtMost(minOf(w, h) / 2f)

        if (Color.alpha(fillColor) > 0) {
            val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.FILL
                color = fillColor
            }
            canvas.drawRoundRect(rect, clampedRadius, clampedRadius, fillPaint)
        }

        if (Color.alpha(borderColor) > 0 && strokeWidthPx > 0f) {
            val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = strokeWidthPx
                color = borderColor
            }
            canvas.drawRoundRect(rect, clampedRadius, clampedRadius, strokePaint)
        }
        return bitmap
    }

    private fun renderProgressBitmap(
        widthPx: Int,
        heightPx: Int,
        percent: Int,
        trackColor: Int,
        fillColor: Int,
    ): Bitmap {
        val w = widthPx.coerceIn(120, 640)
        val h = heightPx.coerceIn(10, 28)
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val radius = h / 2f

        val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = trackColor
        }
        canvas.drawRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), radius, radius, trackPaint)

        val clamped = percent.coerceIn(0, 100)
        if (clamped > 0) {
            val fillWidth = (w * (clamped / 100f)).coerceAtLeast(h.toFloat()).coerceAtMost(w.toFloat())
            val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.FILL
                color = fillColor
            }
            // Draw from right edge for Arabic RTL progress visual direction.
            canvas.drawRoundRect(RectF(w - fillWidth, 0f, w.toFloat(), h.toFloat()), radius, radius, fillPaint)
        }
        return bitmap
    }

    private fun applyCardBackground(
        context: Context,
        manager: AppWidgetManager,
        widgetId: Int,
        views: RemoteViews,
        fallbackWidthDp: Int,
        fallbackHeightDp: Int,
        colors: ResolvedWidgetColors,
    ) {
        val options = manager.getAppWidgetOptions(widgetId)
        val widthDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            ?.takeIf { it >= 80 } ?: fallbackWidthDp
        val heightDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
            ?.takeIf { it >= 40 } ?: fallbackHeightDp

        // Keep pixel canvas proportional to real widget aspect ratio so corners never warp.
        val scale = minOf(2f, 640f / dpToPx(context, widthDp.toFloat()).coerceAtLeast(1f))
        val wPx = (dpToPx(context, widthDp.toFloat()) * scale).toInt().coerceIn(120, 680)
        val hPx = (dpToPx(context, heightDp.toFloat()) * scale).toInt().coerceIn(48, 480)
        val radiusPx = dpToPx(context, colors.cornerRadiusDp.toFloat()) * scale
        val strokePx = dpToPx(context, 1.1f) * scale

        val bmp = renderRoundedBitmap(
            widthPx = wPx,
            heightPx = hPx,
            radiusPx = radiusPx,
            fillColor = colors.bgColor,
            borderColor = colors.borderColor,
            strokeWidthPx = strokePx,
        )
        views.setImageViewBitmap(R.id.widget_bg_image, bmp)
    }

    private fun applyBadgeBackground(
        context: Context,
        views: RemoteViews,
        viewId: Int,
        widthDp: Int,
        heightDp: Int,
        colors: ResolvedWidgetColors,
    ) {
        val bmp = renderRoundedBitmap(
            widthPx = dpToPx(context, widthDp.toFloat()).toInt().coerceIn(80, 560),
            heightPx = dpToPx(context, heightDp.toFloat()).toInt().coerceIn(36, 160),
            radiusPx = dpToPx(context, 12f),
            fillColor = colors.badgeBgColor,
            borderColor = Color.TRANSPARENT,
            strokeWidthPx = 0f,
        )
        views.setImageViewBitmap(viewId, bmp)
    }

    private fun resolveActiveState(context: Context, nowMs: Long): WidgetActiveState? {
        val root = readJson(context, KEY_SNAPSHOT_JSON) ?: return null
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

    private fun buildRoutePendingIntent(
        context: Context,
        requestCode: Int,
        route: String,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(EXTRA_ROUTE, route)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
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
        val tapIntent = buildRoutePendingIntent(context, OPEN_PRAYER_REQUEST_CODE, ROUTE_PRAYER_TIMES)
        val colors = resolveColors(context)

        for (widgetId in widgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_compact)
            applyCardBackground(context, manager, widgetId, views, 250, 64, colors)
            applyBadgeBackground(context, views, R.id.widget_compact_badge_bg, 92, 48, colors)
            views.setOnClickPendingIntent(R.id.widget_compact_root, tapIntent)

            views.setTextColor(R.id.widget_compact_city, colors.textSecondary)
            views.setTextColor(R.id.widget_compact_prayer_name, colors.textPrimary)
            views.setTextColor(R.id.widget_compact_countdown, colors.accent)
            views.setTextColor(R.id.widget_compact_prayer_time, colors.gold)

            views.setTextViewTextSize(R.id.widget_compact_city, TypedValue.COMPLEX_UNIT_SP, 11f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_compact_prayer_name, TypedValue.COMPLEX_UNIT_SP, 16f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_compact_countdown, TypedValue.COMPLEX_UNIT_SP, 15f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_compact_prayer_time, TypedValue.COMPLEX_UNIT_SP, 12f * colors.fontScale)
            views.setViewVisibility(R.id.widget_compact_city, if (colors.showCityName) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_compact_countdown, if (colors.showCountdown) View.VISIBLE else View.GONE)

            if (state != null) {
                views.setTextViewText(R.id.widget_compact_city, formatDigits(state.cityNameAr, colors.useArabicDigits))
                views.setTextViewText(R.id.widget_compact_prayer_name, state.nextPrayerLabel)
                views.setTextViewText(R.id.widget_compact_prayer_time, formatDigits(state.nextPrayerTimeText, colors.useArabicDigits))
                if (colors.showCountdown) {
                    bindCountdownChronometer(views, R.id.widget_compact_countdown, state.nextPrayerMs, nowMs)
                }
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
        val tapIntent = buildRoutePendingIntent(context, OPEN_PRAYER_REQUEST_CODE, ROUTE_PRAYER_TIMES)
        val colors = resolveColors(context)

        val slotIds = mapOf(
            "fajr" to Triple(R.id.slot_fajr, R.id.label_fajr, R.id.time_fajr),
            "dhuhr" to Triple(R.id.slot_dhuhr, R.id.label_dhuhr, R.id.time_dhuhr),
            "asr" to Triple(R.id.slot_asr, R.id.label_asr, R.id.time_asr),
            "maghrib" to Triple(R.id.slot_maghrib, R.id.label_maghrib, R.id.time_maghrib),
            "isha" to Triple(R.id.slot_isha, R.id.label_isha, R.id.time_isha),
        )

        val highlightText = ContextCompat.getColor(context, R.color.widget_highlight_text)
        val highlightSub = ContextCompat.getColor(context, R.color.widget_highlight_subtext)

        for (widgetId in widgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_expanded)
            applyCardBackground(context, manager, widgetId, views, 280, 138, colors)
            applyBadgeBackground(context, views, R.id.widget_expanded_badge_bg, 250, 42, colors)
            views.setOnClickPendingIntent(R.id.widget_expanded_root, tapIntent)

            views.setTextColor(R.id.widget_expanded_hijri, colors.gold)
            views.setTextColor(R.id.widget_expanded_gregorian, colors.textSecondary)
            views.setTextColor(R.id.widget_expanded_city, colors.textSecondary)
            views.setTextColor(R.id.widget_expanded_next_label, colors.textPrimary)
            views.setTextColor(R.id.widget_expanded_next_time, colors.gold)
            views.setTextColor(R.id.widget_expanded_countdown, colors.accent)

            views.setTextViewTextSize(R.id.widget_expanded_hijri, TypedValue.COMPLEX_UNIT_SP, 12f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_expanded_gregorian, TypedValue.COMPLEX_UNIT_SP, 10f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_expanded_city, TypedValue.COMPLEX_UNIT_SP, 11f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_expanded_next_label, TypedValue.COMPLEX_UNIT_SP, 13f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_expanded_next_time, TypedValue.COMPLEX_UNIT_SP, 13f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_expanded_countdown, TypedValue.COMPLEX_UNIT_SP, 14f * colors.fontScale)

            views.setViewVisibility(R.id.widget_expanded_hijri, if (colors.showHijriDate) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_expanded_city, if (colors.showCityName) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_expanded_countdown, if (colors.showCountdown) View.VISIBLE else View.GONE)

            if (state != null) {
                views.setTextViewText(R.id.widget_expanded_hijri, formatDigits(state.hijriAr, colors.useArabicDigits))
                views.setTextViewText(R.id.widget_expanded_gregorian, formatDigits(state.gregorianAr, colors.useArabicDigits))
                views.setTextViewText(R.id.widget_expanded_city, formatDigits(state.cityNameAr, colors.useArabicDigits))
                views.setTextViewText(R.id.widget_expanded_next_label, "القادمة: ${state.nextPrayerLabel}")
                views.setTextViewText(R.id.widget_expanded_next_time, formatDigits(state.nextPrayerTimeText, colors.useArabicDigits))
                if (colors.showCountdown) {
                    bindCountdownChronometer(views, R.id.widget_expanded_countdown, state.nextPrayerMs, nowMs)
                }

                for (prayer in state.prayers) {
                    val triple = slotIds[prayer.key] ?: continue
                    val isNext = !state.isTomorrow && state.nextPrayerKey == prayer.key
                    views.setTextViewText(triple.second, prayer.labelAr)
                    views.setTextViewText(triple.third, formatDigits(prayer.timeText, colors.useArabicDigits))
                    views.setTextViewTextSize(triple.second, TypedValue.COMPLEX_UNIT_SP, 10f * colors.fontScale)
                    views.setTextViewTextSize(triple.third, TypedValue.COMPLEX_UNIT_SP, 11.5f * colors.fontScale)
                    views.setInt(
                        triple.first,
                        "setBackgroundResource",
                        if (isNext) R.drawable.widget_highlight_bg else R.drawable.widget_cell_bg,
                    )
                    views.setTextColor(triple.second, if (isNext) highlightSub else colors.textSecondary)
                    views.setTextColor(triple.third, if (isNext) highlightText else colors.textPrimary)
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

    fun updateAyahWidgets(context: Context, manager: AppWidgetManager, widgetIds: IntArray) {
        val extra = readJson(context, KEY_EXTRA_SNAPSHOT_JSON)
        val ayahs = extra?.optJSONArray("ayahs")
        val dayOfYear = Calendar.getInstance().get(Calendar.DAY_OF_YEAR)
        val entry = if (ayahs != null && ayahs.length() > 0) {
            ayahs.optJSONObject(dayOfYear % ayahs.length())
        } else {
            null
        }
        val route = if (entry != null) {
            val page = entry.optInt("pageNumber", 1).coerceIn(1, 604)
            val surah = entry.optInt("surahId", 1).coerceIn(1, 114)
            val ayah = entry.optInt("ayahNumber", 1).coerceAtLeast(1)
            "/quran/read?page=$page&surah=$surah&ayah=$ayah"
        } else {
            "/quran"
        }
        val tapIntent = buildRoutePendingIntent(context, OPEN_AYAH_REQUEST_CODE, route)
        val colors = resolveColors(context)

        for (widgetId in widgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_ayah)
            applyCardBackground(context, manager, widgetId, views, 260, 116, colors)
            views.setOnClickPendingIntent(R.id.widget_ayah_root, tapIntent)
            views.setTextColor(R.id.widget_ayah_header, colors.accent)
            views.setTextColor(R.id.widget_ayah_ref, colors.gold)
            views.setTextColor(R.id.widget_ayah_text, colors.textPrimary)
            views.setTextViewTextSize(R.id.widget_ayah_header, TypedValue.COMPLEX_UNIT_SP, 11f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_ayah_ref, TypedValue.COMPLEX_UNIT_SP, 11f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_ayah_text, TypedValue.COMPLEX_UNIT_SP, 15f * colors.fontScale)

            if (entry != null) {
                val surahName = entry.optString("surahNameAr", "")
                val ayahNum = formatDigits("${entry.optInt("ayahNumber", 1)}", colors.useArabicDigits)
                views.setTextViewText(R.id.widget_ayah_header, "آية اليوم")
                views.setTextViewText(R.id.widget_ayah_ref, "سورة $surahName • $ayahNum")
                views.setTextViewText(R.id.widget_ayah_text, "﴿ ${entry.optString("text")} ﴾")
            } else {
                views.setTextViewText(R.id.widget_ayah_header, "آية اليوم")
                views.setTextViewText(R.id.widget_ayah_ref, "وِرد")
                views.setTextViewText(R.id.widget_ayah_text, "افتح التطبيق لمزامنة آية اليوم بالرسم العثماني")
            }
            manager.updateAppWidget(widgetId, views)
        }
    }

    fun advanceAndRefreshAdhkarWidgets(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val next = prefs.getInt(KEY_ADHKAR_CURSOR, 0) + 1
        prefs.edit().putInt(KEY_ADHKAR_CURSOR, next).apply()
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, WirdAdhkarWidgetProvider::class.java))
        if (ids.isNotEmpty()) {
            updateAdhkarWidgets(context, manager, ids)
        }
    }

    fun updateAdhkarWidgets(context: Context, manager: AppWidgetManager, widgetIds: IntArray) {
        val extra = readJson(context, KEY_EXTRA_SNAPSHOT_JSON)
        val adhkarArr = extra?.optJSONArray("adhkar")
        val cursor = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getInt(KEY_ADHKAR_CURSOR, 0).let { if (it < 0) 0 else it }

        val fallback = listOf(
            Triple("تسبيح", "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ", "متفق عليه"),
            Triple("استغفار", "أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ", "صحيح البخاري"),
            Triple("صلاة على النبي ﷺ", "اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ", "صحيح مسلم"),
            Triple("أدعية قرآنية", "رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ", "البقرة: 201"),
        )

        val (cat, text, source) = if (adhkarArr != null && adhkarArr.length() > 0) {
            val obj = adhkarArr.optJSONObject(cursor % adhkarArr.length())
            if (obj != null) {
                Triple(
                    obj.optString("categoryAr", "ذِكر"),
                    obj.optString("text", fallback.first().second),
                    obj.optString("source", ""),
                )
            } else {
                fallback[cursor % fallback.size]
            }
        } else {
            fallback[cursor % fallback.size]
        }

        val tapIntent = buildRoutePendingIntent(context, OPEN_ADHKAR_REQUEST_CODE, "/adhkar")
        val refreshIntent = PendingIntent.getBroadcast(
            context,
            REFRESH_ADHKAR_REQUEST_CODE,
            Intent(context, WirdAdhkarWidgetProvider::class.java).apply {
                action = ACTION_REFRESH_ADHKAR_WIDGET
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val colors = resolveColors(context)

        for (widgetId in widgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_adhkar)
            applyCardBackground(context, manager, widgetId, views, 260, 116, colors)
            views.setOnClickPendingIntent(R.id.widget_adhkar_root, tapIntent)
            views.setOnClickPendingIntent(R.id.widget_adhkar_refresh, refreshIntent)

            views.setTextColor(R.id.widget_adhkar_header, colors.accent)
            views.setTextColor(R.id.widget_adhkar_text, colors.textPrimary)
            views.setTextColor(R.id.widget_adhkar_source, colors.textSecondary)
            views.setInt(R.id.widget_adhkar_refresh, "setColorFilter", colors.accent)

            views.setTextViewTextSize(R.id.widget_adhkar_header, TypedValue.COMPLEX_UNIT_SP, 11f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_adhkar_text, TypedValue.COMPLEX_UNIT_SP, 13.5f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_adhkar_source, TypedValue.COMPLEX_UNIT_SP, 10.5f * colors.fontScale)

            if (colors.showDailyDhikr) {
                views.setTextViewText(R.id.widget_adhkar_header, "أذكار متجددة • $cat")
                views.setTextViewText(R.id.widget_adhkar_text, formatDigits(text, colors.useArabicDigits))
                views.setTextViewText(R.id.widget_adhkar_source, formatDigits(source, colors.useArabicDigits))
                views.setViewVisibility(R.id.widget_adhkar_text, View.VISIBLE)
                views.setViewVisibility(R.id.widget_adhkar_source, View.VISIBLE)
            } else {
                views.setTextViewText(R.id.widget_adhkar_header, "الأذكار")
                views.setViewVisibility(R.id.widget_adhkar_text, View.GONE)
                views.setViewVisibility(R.id.widget_adhkar_source, View.GONE)
            }
            manager.updateAppWidget(widgetId, views)
        }
    }

    fun updateHijriWidgets(context: Context, manager: AppWidgetManager, widgetIds: IntArray) {
        val extra = readJson(context, KEY_EXTRA_SNAPSHOT_JSON)
        val hijriObj = extra?.optJSONObject("hijri")
        val prayerState = resolveActiveState(context, System.currentTimeMillis())

        val hijriAr = hijriObj?.optString("hijriAr")?.takeIf { it.isNotBlank() }
            ?: prayerState?.hijriAr?.takeIf { it.isNotBlank() }
            ?: "وِرد — التقويم الهجري"
        val gregAr = hijriObj?.optString("gregorianAr")?.takeIf { it.isNotBlank() }
            ?: prayerState?.gregorianAr?.takeIf { it.isNotBlank() }
            ?: "افتح التطبيق لمزامنة التاريخ"
        val eventTitle = hijriObj?.optString("nextEventTitle")?.takeIf { it.isNotBlank() }
            ?: "المناسبات الإسلامية القادمة"
        val eventDays = hijriObj?.optString("nextEventDays") ?: ""

        val tapIntent = buildRoutePendingIntent(context, OPEN_HIJRI_REQUEST_CODE, "/hijri-calendar")
        val colors = resolveColors(context)

        for (widgetId in widgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_hijri)
            applyCardBackground(context, manager, widgetId, views, 240, 108, colors)
            applyBadgeBackground(context, views, R.id.widget_hijri_badge_bg, 220, 38, colors)
            views.setOnClickPendingIntent(R.id.widget_hijri_root, tapIntent)

            views.setTextColor(R.id.widget_hijri_date, colors.accent)
            views.setTextColor(R.id.widget_hijri_gregorian, colors.textSecondary)
            views.setTextColor(R.id.widget_hijri_event_title, colors.textPrimary)
            views.setTextColor(R.id.widget_hijri_event_days, colors.gold)

            views.setTextViewTextSize(R.id.widget_hijri_date, TypedValue.COMPLEX_UNIT_SP, 15f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_hijri_gregorian, TypedValue.COMPLEX_UNIT_SP, 11.5f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_hijri_event_title, TypedValue.COMPLEX_UNIT_SP, 12f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_hijri_event_days, TypedValue.COMPLEX_UNIT_SP, 11.5f * colors.fontScale)
            views.setViewVisibility(R.id.widget_hijri_date, if (colors.showHijriDate) View.VISIBLE else View.GONE)

            views.setTextViewText(R.id.widget_hijri_date, formatDigits(hijriAr, colors.useArabicDigits))
            views.setTextViewText(R.id.widget_hijri_gregorian, formatDigits(gregAr, colors.useArabicDigits))
            views.setTextViewText(R.id.widget_hijri_event_title, formatDigits(eventTitle, colors.useArabicDigits))
            views.setTextViewText(R.id.widget_hijri_event_days, formatDigits(eventDays, colors.useArabicDigits))
            manager.updateAppWidget(widgetId, views)
        }
    }

    fun updateKhatmahWidgets(context: Context, manager: AppWidgetManager, widgetIds: IntArray) {
        val extra = readJson(context, KEY_EXTRA_SNAPSHOT_JSON)
        val khatmahObj = extra?.optJSONObject("khatmah")
        val hasPlan = khatmahObj?.optBoolean("hasPlan", false) ?: false
        val percent = (khatmahObj?.optInt("percent", 0) ?: 0).coerceIn(0, 100)
        val completedPages = khatmahObj?.optInt("completedPages", 0) ?: 0
        val rangeLabel = khatmahObj?.optString("rangeLabel")?.takeIf { it.isNotBlank() }
            ?: "ابدأ خطة ختمة ذكية"
        val startPage = (khatmahObj?.optInt("startPage", 1) ?: 1).coerceIn(1, 604)
        val ctaLabel = if (hasPlan) "افتح ورد اليوم ◀" else "ابدأ ختمة ◀"
        val route = if (hasPlan) "/quran/read?page=$startPage" else "/quran/khatmah"

        val tapIntent = buildRoutePendingIntent(context, OPEN_KHATMAH_REQUEST_CODE, route)
        val colors = resolveColors(context)
        val trackColor = Color.argb(
            64,
            Color.red(colors.textSecondary),
            Color.green(colors.textSecondary),
            Color.blue(colors.textSecondary),
        )
        val progressBmp = renderProgressBitmap(
            widthPx = 480,
            heightPx = 16,
            percent = percent,
            trackColor = trackColor,
            fillColor = colors.accent,
        )

        for (widgetId in widgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_khatmah)
            applyCardBackground(context, manager, widgetId, views, 240, 108, colors)
            views.setOnClickPendingIntent(R.id.widget_khatmah_root, tapIntent)

            views.setTextColor(R.id.widget_khatmah_title, colors.textPrimary)
            views.setTextColor(R.id.widget_khatmah_percent, colors.accent)
            views.setTextColor(R.id.widget_khatmah_range, colors.textSecondary)
            views.setTextColor(R.id.widget_khatmah_cta, colors.accent)

            views.setTextViewTextSize(R.id.widget_khatmah_title, TypedValue.COMPLEX_UNIT_SP, 12.5f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_khatmah_percent, TypedValue.COMPLEX_UNIT_SP, 13f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_khatmah_range, TypedValue.COMPLEX_UNIT_SP, 11f * colors.fontScale)
            views.setTextViewTextSize(R.id.widget_khatmah_cta, TypedValue.COMPLEX_UNIT_SP, 11f * colors.fontScale)

            val doneText = formatDigits("$completedPages/604", colors.useArabicDigits)
            val pctText = formatDigits("$percent%", colors.useArabicDigits)
            views.setTextViewText(
                R.id.widget_khatmah_title,
                if (hasPlan) "تقدم الختمة ($doneText)" else "تقدم الختمة اليومية",
            )
            views.setTextViewText(R.id.widget_khatmah_percent, pctText)
            views.setImageViewBitmap(R.id.widget_khatmah_progress_img, progressBmp)
            views.setTextViewText(R.id.widget_khatmah_range, formatDigits(rangeLabel, colors.useArabicDigits))
            views.setTextViewText(R.id.widget_khatmah_cta, ctaLabel)
            manager.updateAppWidget(widgetId, views)
        }
    }

    fun updateAllWidgetsAndScheduleNext(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val compactIds = manager.getAppWidgetIds(ComponentName(context, WirdCompactWidgetProvider::class.java))
        val expandedIds = manager.getAppWidgetIds(ComponentName(context, WirdExpandedWidgetProvider::class.java))
        val ayahIds = manager.getAppWidgetIds(ComponentName(context, WirdAyahWidgetProvider::class.java))
        val adhkarIds = manager.getAppWidgetIds(ComponentName(context, WirdAdhkarWidgetProvider::class.java))
        val hijriIds = manager.getAppWidgetIds(ComponentName(context, WirdHijriWidgetProvider::class.java))
        val khatmahIds = manager.getAppWidgetIds(ComponentName(context, WirdKhatmahWidgetProvider::class.java))
        val calligPrayerIds = manager.getAppWidgetIds(ComponentName(context, WirdCalligraphicPrayerWidgetProvider::class.java))
        val calligAyahIds = manager.getAppWidgetIds(ComponentName(context, WirdCalligraphicAyahWidgetProvider::class.java))

        if (compactIds.isNotEmpty()) updateCompactWidgets(context, manager, compactIds)
        if (expandedIds.isNotEmpty()) updateExpandedWidgets(context, manager, expandedIds)
        if (ayahIds.isNotEmpty()) updateAyahWidgets(context, manager, ayahIds)
        if (adhkarIds.isNotEmpty()) updateAdhkarWidgets(context, manager, adhkarIds)
        if (hijriIds.isNotEmpty()) updateHijriWidgets(context, manager, hijriIds)
        if (khatmahIds.isNotEmpty()) updateKhatmahWidgets(context, manager, khatmahIds)
        if (calligPrayerIds.isNotEmpty()) WirdCalligraphicWidgets.updatePrayerWidgets(context, manager, calligPrayerIds)
        if (calligAyahIds.isNotEmpty()) WirdCalligraphicWidgets.updateAyahWidgets(context, manager, calligAyahIds)

        WirdCalligraphicWidgets.schedulePrayerMinuteTick(context)
        WirdCalligraphicWidgets.scheduleAyahRotationAlarm(context)

        val anyActive = compactIds.isNotEmpty() ||
            expandedIds.isNotEmpty() ||
            ayahIds.isNotEmpty() ||
            hijriIds.isNotEmpty() ||
            khatmahIds.isNotEmpty() ||
            calligPrayerIds.isNotEmpty() ||
            calligAyahIds.isNotEmpty()
        if (anyActive) {
            scheduleNextBoundaryAlarm(context)
        } else {
            cancelBoundaryAlarm(context)
        }
    }

    fun scheduleNextBoundaryAlarm(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val nowMs = System.currentTimeMillis()
        val state = resolveActiveState(context, nowMs)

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
