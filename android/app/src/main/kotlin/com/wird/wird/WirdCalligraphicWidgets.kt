package com.wird.wird

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.text.Layout
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.res.ResourcesCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import java.util.Random
import kotlin.math.cos
import kotlin.math.sin

data class CalligraphicConfig(
    val presetId: String = "transparent_dark",
    val bgColorArgb: Int = 0xFFFFFFFF.toInt(),
    val opacity: Float = 0.0f,
    val textColorArgb: Int = 0xFF111111.toInt(),
    val accentColorArgb: Int = 0xFF111111.toInt(),
    val scale: Float = 1.0f,
    val paddingDp: Int = 8,
    val textShadowEnabled: Boolean = false,
    val ayahIntervalKey: String = "hour1",
    val ayahSourceKey: String = "curated",
    val ayahTapActionKey: String = "nextAyah",
    val cornerRadiusDp: Int = 20,
)

data class CalligraphicAyahEntry(
    val surahId: Int,
    val ayahNumber: Int,
    val pageNumber: Int,
    val surahNameAr: String,
    val textUthmani: String,
    val isDua: Boolean,
)

/**
 * High-DPI Canvas bitmap renderer, verse pool reader, and alarm scheduler for
 * the two Phase 26 transparent calligraphic home-screen widgets.
 */
object WirdCalligraphicWidgets {
    private const val PREFS_NAME = "wird_widget_prefs"
    private const val KEY_CALLIGRAPHIC_CONFIG_JSON = "calligraphic_config_json"
    private const val KEY_AYAH_INDEX = "calligraphic_ayah_index"
    private const val KEY_SNAPSHOT_JSON = "snapshot_json"
    private const val KEY_STYLE_JSON = "style_json"

    const val ACTION_NEXT_AYAH = "com.wird.wird.ACTION_NEXT_AYAH"
    const val ACTION_AUTO_NEXT_AYAH = "com.wird.wird.ACTION_AUTO_NEXT_AYAH"
    const val ACTION_REFRESH_CALLIGRAPHIC_PRAYER = "com.wird.wird.ACTION_REFRESH_CALLIGRAPHIC_PRAYER"

    private const val REQ_NEXT_AYAH = 8920
    private const val REQ_AUTO_AYAH = 8921
    private const val REQ_OPEN_PRAYER = 8922
    private const val REQ_OPEN_AYAH_MUSHAF = 8923
    private const val REQ_PRAYER_TICK = 8924

    // Safe pixel ceilings keep RemoteViews payloads far below Android Binder limits.
    private const val MAX_CANVAS_PIXELS = 420_000

    private val random = Random()
    @Volatile private var cachedPool: List<CalligraphicAyahEntry>? = null

    private fun weekdayTashkeel(calendarDayOfWeek: Int): String = when (calendarDayOfWeek) {
        Calendar.SUNDAY -> "الأَحَدُ"
        Calendar.MONDAY -> "الإِثْنَيْنُ"
        Calendar.TUESDAY -> "الثُّلَاثَاءُ"
        Calendar.WEDNESDAY -> "الأَرْبِعَاءُ"
        Calendar.THURSDAY -> "الخَمِيسُ"
        Calendar.FRIDAY -> "الجُمُعَةُ"
        Calendar.SATURDAY -> "السَّبْتُ"
        else -> "اليَوْمُ"
    }

    private fun weekdayPlain(calendarDayOfWeek: Int): String = when (calendarDayOfWeek) {
        Calendar.SUNDAY -> "الأحد"
        Calendar.MONDAY -> "الإثنين"
        Calendar.TUESDAY -> "الثلاثاء"
        Calendar.WEDNESDAY -> "الأربعاء"
        Calendar.THURSDAY -> "الخميس"
        Calendar.FRIDAY -> "الجمعة"
        Calendar.SATURDAY -> "السبت"
        else -> ""
    }

    private fun gregMonthAr(monthZeroBased: Int): String = when (monthZeroBased) {
        Calendar.JANUARY -> "يناير"
        Calendar.FEBRUARY -> "فبراير"
        Calendar.MARCH -> "مارس"
        Calendar.APRIL -> "أبريل"
        Calendar.MAY -> "مايو"
        Calendar.JUNE -> "يونيو"
        Calendar.JULY -> "يوليو"
        Calendar.AUGUST -> "أغسطس"
        Calendar.SEPTEMBER -> "سبتمبر"
        Calendar.OCTOBER -> "أكتوبر"
        Calendar.NOVEMBER -> "نوفمبر"
        Calendar.DECEMBER -> "ديسمبر"
        else -> ""
    }

    fun saveConfig(context: Context, json: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_CALLIGRAPHIC_CONFIG_JSON, json)
            .apply()
    }

    fun loadConfig(context: Context): CalligraphicConfig {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_CALLIGRAPHIC_CONFIG_JSON, null) ?: return CalligraphicConfig()
        return try {
            val o = JSONObject(raw)
            CalligraphicConfig(
                presetId = o.optString("presetId", "transparent_dark"),
                bgColorArgb = o.optInt("bgColorArgb", 0xFFFFFFFF.toInt()),
                opacity = o.optDouble("opacity", 0.0).toFloat().coerceIn(0f, 1f),
                textColorArgb = (o.optInt("textColorArgb", 0xFF111111.toInt()) or 0xFF000000.toInt()),
                accentColorArgb = (o.optInt("accentColorArgb", 0xFF111111.toInt()) or 0xFF000000.toInt()),
                scale = o.optDouble("scale", 1.0).toFloat().coerceIn(0.70f, 1.40f),
                paddingDp = o.optInt("paddingDp", 8).coerceIn(0, 32),
                textShadowEnabled = o.optBoolean("textShadowEnabled", false),
                ayahIntervalKey = o.optString("ayahInterval", "hour1"),
                ayahSourceKey = o.optString("ayahSource", "curated"),
                ayahTapActionKey = o.optString("ayahTapAction", "nextAyah"),
                cornerRadiusDp = o.optInt("cornerRadiusDp", 20).coerceIn(8, 28),
            )
        } catch (_: Exception) {
            CalligraphicConfig()
        }
    }

    private fun resolveUseArabicDigits(context: Context): Boolean {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val snapRaw = prefs.getString(KEY_SNAPSHOT_JSON, null)
        if (!snapRaw.isNullOrBlank()) {
            try {
                val obj = JSONObject(snapRaw)
                if (obj.has("useArabicDigits")) return obj.optBoolean("useArabicDigits", false)
            } catch (_: Exception) {
            }
        }
        val styleRaw = prefs.getString(KEY_STYLE_JSON, null)
        if (!styleRaw.isNullOrBlank()) {
            try {
                val obj = JSONObject(styleRaw)
                if (obj.has("useArabicDigits")) return obj.optBoolean("useArabicDigits", false)
            } catch (_: Exception) {
            }
        }
        return false
    }

    private fun dpToPx(context: Context, dp: Float): Float =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, dp, context.resources.displayMetrics)

    private fun resolveWidgetSizeDp(
        manager: AppWidgetManager,
        widgetId: Int,
        fallbackW: Int,
        fallbackH: Int,
    ): Pair<Int, Int> {
        val opts = manager.getAppWidgetOptions(widgetId)
        val minW = opts?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0) ?: 0
        val maxW = opts?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 0) ?: 0
        val minH = opts?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0) ?: 0
        val maxH = opts?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0) ?: 0
        val w = (if (minW >= 80 && maxW >= minW) ((minW * 0.65f + maxW * 0.35f).toInt()) else minW)
            .takeIf { it >= 100 } ?: fallbackW
        val h = (if (minH >= 48 && maxH >= minH) ((minH * 0.65f + maxH * 0.35f).toInt()) else minH)
            .takeIf { it >= 52 } ?: fallbackH
        return Pair(w.coerceIn(120, 600), h.coerceIn(52, 460))
    }

    private fun safeDimensionsPx(targetW: Int, targetH: Int, maxW: Int, maxH: Int): Pair<Int, Int> {
        var w = targetW.coerceIn(120, maxW)
        var h = targetH.coerceIn(48, maxH)
        val pixels = w.toLong() * h.toLong()
        if (pixels > MAX_CANVAS_PIXELS) {
            val factor = kotlin.math.sqrt(MAX_CANVAS_PIXELS.toDouble() / pixels.toDouble())
            w = (w * factor).toInt().coerceAtLeast(120)
            h = (h * factor).toInt().coerceAtLeast(48)
        }
        return Pair(w, h)
    }

    private fun renderCardBackgroundBitmap(
        widthPx: Int,
        heightPx: Int,
        radiusPx: Float,
        bgColorArgb: Int,
        opacity: Float,
    ): Bitmap {
        val (w, h) = safeDimensionsPx(widthPx, heightPx, 720, 480)
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        if (opacity <= 0.01f) {
            return bmp
        }
        val canvas = Canvas(bmp)
        val alpha = (opacity.coerceIn(0f, 1f) * 255f).toInt()
        val fill = Color.argb(alpha, Color.red(bgColorArgb), Color.green(bgColorArgb), Color.blue(bgColorArgb))
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = fill
        }
        val rect = RectF(0f, 0f, w.toFloat(), h.toFloat())
        val r = radiusPx.coerceAtMost(minOf(w, h) / 2f)
        canvas.drawRoundRect(rect, r, r, paint)

        // Subtle glass border when translucent frosted/card preset is active.
        if (opacity in 0.04f..0.90f) {
            val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 2f
                color = Color.argb((opacity * 95f).toInt().coerceIn(24, 90), 255, 255, 255)
            }
            val inset = 1f
            canvas.drawRoundRect(RectF(inset, inset, w - inset, h - inset), r, r, stroke)
        }
        return bmp
    }

    private fun fontOrDefault(context: Context, resId: Int, fallback: Typeface): Typeface {
        return try {
            ResourcesCompat.getFont(context, resId) ?: fallback
        } catch (_: Exception) {
            fallback
        }
    }

    private fun shadowColorFor(textColor: Int): Int {
        val lum = (0.299 * Color.red(textColor) + 0.587 * Color.green(textColor) + 0.114 * Color.blue(textColor)) / 255.0
        return if (lum > 0.55) Color.argb(150, 0, 0, 0) else Color.argb(105, 255, 255, 255)
    }

    // =========================================================================
    // 1. Calligraphic Transparent Prayer & Clock Widget (Reference Photo 1)
    // =========================================================================

    fun updatePrayerWidgets(context: Context, manager: AppWidgetManager, widgetIds: IntArray) {
        val cfg = loadConfig(context)
        val useArabicDigits = resolveUseArabicDigits(context)
        val nowMs = System.currentTimeMillis()
        val cal = Calendar.getInstance().apply { timeInMillis = nowMs }
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val snapRaw = prefs.getString(KEY_SNAPSHOT_JSON, null)
        val parsed = parseSixPrayerState(snapRaw, nowMs, cal)

        val ruqaaFont = fontOrDefault(context, R.font.aref_ruqaa, Typeface.SERIF)
        val uiFont = Typeface.create("sans-serif-medium", Typeface.NORMAL)

        val tapIntent = PendingIntent.getActivity(
            context,
            REQ_OPEN_PRAYER,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(WirdWidgetStore.EXTRA_ROUTE, WirdWidgetStore.ROUTE_PRAYER_TIMES)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        for (widgetId in widgetIds) {
            val (wDp, hDp) = resolveWidgetSizeDp(manager, widgetId, 300, 140)
            val views = RemoteViews(context.packageName, R.layout.widget_calligraphic_prayer)
            views.setOnClickPendingIntent(R.id.wcp_root, tapIntent)

            val padPx = dpToPx(context, cfg.paddingDp.toFloat()).toInt().coerceIn(0, 72)
            views.setViewPadding(R.id.wcp_content_container, padPx, (padPx * 0.7f).toInt(), padPx, (padPx * 0.7f).toInt())

            val bgBmp = renderCardBackgroundBitmap(
                widthPx = (wDp * 2).coerceIn(160, 720),
                heightPx = (hDp * 2).coerceIn(96, 480),
                radiusPx = cfg.cornerRadiusDp * 2f,
                bgColorArgb = cfg.bgColorArgb,
                opacity = cfg.opacity,
            )
            views.setImageViewBitmap(R.id.wcp_bg_image, bgBmp)

            // Digital Clock (LEFT): native TextClock for zero-battery auto updates (Western 0-9),
            // or Eastern-digit Bitmap when user explicitly enabled Eastern Arabic numerals.
            val clockSp = (minOf(hDp * 0.36f, wDp * 0.16f) * cfg.scale).coerceIn(24f, 64f)
            if (useArabicDigits) {
                views.setViewVisibility(R.id.wcp_clock, View.GONE)
                views.setViewVisibility(R.id.wcp_clock_eastern_img, View.VISIBLE)
                val hh = cal.get(Calendar.HOUR_OF_DAY).toString().padStart(2, '0')
                val mm = cal.get(Calendar.MINUTE).toString().padStart(2, '0')
                val clockText = WirdWidgetStore.formatDigits("$hh:$mm", true)
                val clockBmp = renderClockBitmap(
                    text = clockText,
                    widthPx = (wDp * 1.15f).toInt().coerceIn(140, 380),
                    heightPx = (hDp * 0.85f).toInt().coerceIn(64, 180),
                    textColor = cfg.textColorArgb,
                    shadowEnabled = cfg.textShadowEnabled,
                    typeface = Typeface.create(Typeface.SERIF, Typeface.BOLD),
                )
                views.setImageViewBitmap(R.id.wcp_clock_eastern_img, clockBmp)
            } else {
                views.setViewVisibility(R.id.wcp_clock, View.VISIBLE)
                views.setViewVisibility(R.id.wcp_clock_eastern_img, View.GONE)
                views.setTextColor(R.id.wcp_clock, cfg.textColorArgb)
                views.setTextViewTextSize(R.id.wcp_clock, TypedValue.COMPLEX_UNIT_SP, clockSp)
            }

            // Calligraphic Arabic Weekday with full Tashkeel (RIGHT).
            val weekdayBmp = renderWeekdayBitmap(
                text = weekdayTashkeel(cal.get(Calendar.DAY_OF_WEEK)),
                widthPx = (wDp * 1.65f).toInt().coerceIn(180, 520),
                heightPx = (hDp * 0.9f).toInt().coerceIn(72, 220),
                textColor = cfg.textColorArgb,
                scale = cfg.scale,
                shadowEnabled = cfg.textShadowEnabled,
                typeface = ruqaaFont,
            )
            views.setImageViewBitmap(R.id.wcp_weekday_img, weekdayBmp)

            // Body & Footer Bitmap: 6 prayers RTL, rounded pill, RTL progress bar, date, countdown.
            val (bodyW, bodyH) = safeDimensionsPx(
                targetW = (wDp * 2.75f).toInt(),
                targetH = (hDp * 1.48f).toInt(),
                maxW = 940,
                maxH = 380,
            )
            val bodyBmp = renderPrayerBodyBitmap(
                widthPx = bodyW,
                heightPx = bodyH,
                state = parsed,
                cfg = cfg,
                useArabicDigits = useArabicDigits,
                uiTypeface = uiFont,
            )
            views.setImageViewBitmap(R.id.wcp_body_img, bodyBmp)

            manager.updateAppWidget(widgetId, views)
        }
    }

    private fun renderClockBitmap(
        text: String,
        widthPx: Int,
        heightPx: Int,
        textColor: Int,
        shadowEnabled: Boolean,
        typeface: Typeface,
    ): Bitmap {
        val (w, h) = safeDimensionsPx(widthPx, heightPx, 380, 180)
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.typeface = typeface
            textAlign = Paint.Align.LEFT
            textSize = h * 0.72f
            shader = LinearGradient(
                0f,
                h * 0.1f,
                0f,
                h * 0.92f,
                textColor,
                Color.argb(115, Color.red(textColor), Color.green(textColor), Color.blue(textColor)),
                Shader.TileMode.CLAMP,
            )
            if (shadowEnabled) {
                setShadowLayer(4f, 0f, 2f, shadowColorFor(textColor))
            }
        }
        val measured = paint.measureText(text)
        if (measured > w * 0.92f && measured > 1f) {
            paint.textSize *= (w * 0.92f) / measured
        }
        val fm = paint.fontMetrics
        val baseline = (h - (fm.ascent + fm.descent)) / 2f
        canvas.drawText(text, 4f, baseline, paint)
        return bmp
    }

    private fun renderWeekdayBitmap(
        text: String,
        widthPx: Int,
        heightPx: Int,
        textColor: Int,
        scale: Float,
        shadowEnabled: Boolean,
        typeface: Typeface,
    ): Bitmap {
        val (w, h) = safeDimensionsPx(widthPx, heightPx, 520, 220)
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.typeface = typeface
            color = textColor
            textAlign = Paint.Align.RIGHT
            textSize = (h * 0.56f * scale.coerceIn(0.8f, 1.25f)).coerceIn(32f, h * 0.72f)
            if (shadowEnabled) {
                setShadowLayer(6f, 0f, 2f, shadowColorFor(textColor))
            }
        }
        val maxW = w * 0.94f
        val measured = paint.measureText(text)
        if (measured > maxW && measured > 1f) {
            paint.textSize *= maxW / measured
        }
        val fm = paint.fontMetrics
        val baseline = (h - (fm.ascent + fm.descent)) / 2f
        canvas.drawText(text, w - 8f, baseline, paint)
        return bmp
    }

    private data class SixPrayerState(
        val prayers: List<WidgetPrayerItem>,
        val activePrayerIndex: Int,
        val progressPercent: Int,
        val countdownLabel: String,
        val countdownValue: String,
        val footerDateLine: String,
    )

    private fun parseSixPrayerState(
        snapRaw: String?,
        nowMs: Long,
        cal: Calendar,
    ): SixPrayerState {
        val defaultPrayers = listOf(
            WidgetPrayerItem("fajr", "الفجر", 0L, "--:--"),
            WidgetPrayerItem("sunrise", "الشروق", 0L, "--:--"),
            WidgetPrayerItem("dhuhr", "الظهر", 0L, "--:--"),
            WidgetPrayerItem("asr", "العصر", 0L, "--:--"),
            WidgetPrayerItem("maghrib", "المغرب", 0L, "--:--"),
            WidgetPrayerItem("isha", "العشاء", 0L, "--:--"),
        )
        val fallbackDate = "${weekdayPlain(cal.get(Calendar.DAY_OF_WEEK))} | " +
            "${cal.get(Calendar.DAY_OF_MONTH).toString().padStart(2, '0')} " +
            "${gregMonthAr(cal.get(Calendar.MONTH))} ${cal.get(Calendar.YEAR)}"

        if (snapRaw.isNullOrBlank()) {
            return SixPrayerState(defaultPrayers, -1, 0, "المتبقي", "--:--", fallbackDate)
        }

        return try {
            val root = JSONObject(snapRaw)
            val iqamahEnabled = root.optBoolean("iqamahEnabled", false)
            val iqamahDelayMin = root.optInt("iqamahDelayMinutes", 10).coerceIn(1, 45)
            val daysArr = root.optJSONArray("days") ?: return SixPrayerState(defaultPrayers, -1, 0, "المتبقي", "--:--", fallbackDate)
            if (daysArr.length() == 0) return SixPrayerState(defaultPrayers, -1, 0, "المتبقي", "--:--", fallbackDate)

            val todayKey = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(java.util.Date(nowMs))
            var chosen: JSONObject? = null
            var chosenIdx = 0
            for (i in 0 until daysArr.length()) {
                val obj = daysArr.optJSONObject(i) ?: continue
                if (obj.optString("dateKey") == todayKey) {
                    chosen = obj
                    chosenIdx = i
                    break
                }
            }
            if (chosen == null) {
                chosen = daysArr.optJSONObject(0) ?: return SixPrayerState(defaultPrayers, -1, 0, "المتبقي", "--:--", fallbackDate)
            }

            val allArr = chosen.optJSONArray("allPrayers")
            val prayers = mutableListOf<WidgetPrayerItem>()
            if (allArr != null && allArr.length() >= 6) {
                for (i in 0 until 6) {
                    val p = allArr.optJSONObject(i) ?: continue
                    prayers.add(
                        WidgetPrayerItem(
                            key = p.optString("key"),
                            labelAr = p.optString("labelAr"),
                            timeMs = p.optLong("timeMs"),
                            timeText = p.optString("timeText", "--:--"),
                        ),
                    )
                }
            } else {
                val pArr = chosen.optJSONArray("prayers") ?: JSONArray()
                for (i in 0 until pArr.length()) {
                    val p = pArr.optJSONObject(i) ?: continue
                    prayers.add(
                        WidgetPrayerItem(
                            key = p.optString("key"),
                            labelAr = p.optString("labelAr"),
                            timeMs = p.optLong("timeMs"),
                            timeText = p.optString("timeText", "--:--"),
                        ),
                    )
                }
            }
            if (prayers.isEmpty()) {
                return SixPrayerState(defaultPrayers, -1, 0, "المتبقي", "--:--", fallbackDate)
            }

            // Determine active/next prayer and Iqamah countdown if applicable.
            var activeIdx = prayers.indexOfFirst { it.timeMs > nowMs }
            val nextPrayerMs: Long
            if (activeIdx == -1) {
                activeIdx = 0 // Tomorrow Fajr
                val nextDay = if (chosenIdx + 1 < daysArr.length()) daysArr.optJSONObject(chosenIdx + 1) else null
                val nextAll = nextDay?.optJSONArray("allPrayers")
                nextPrayerMs = nextAll?.optJSONObject(0)?.optLong("timeMs")
                    ?: chosen.optLong("tomorrowFajrMs", nowMs + 3600_000L)
            } else {
                nextPrayerMs = prayers[activeIdx].timeMs
            }

            // Check if currently within Iqamah window right after an obligatory prayer.
            var countdownLabel = "المتبقي"
            var countdownMs = (nextPrayerMs - nowMs).coerceAtLeast(0L)
            var pillIdx = activeIdx
            if (iqamahEnabled) {
                val recentObligatory = prayers.withIndex().lastOrNull { (_, item) ->
                    item.key != "sunrise" &&
                        item.timeMs in 1..nowMs &&
                        nowMs < item.timeMs + iqamahDelayMin * 60_000L
                }
                if (recentObligatory != null) {
                    pillIdx = recentObligatory.index
                    countdownLabel = "الإقامة"
                    countdownMs = (recentObligatory.value.timeMs + iqamahDelayMin * 60_000L - nowMs).coerceAtLeast(0L)
                }
            }

            // Progress bar: smoothly tracks day progression from Fajr (0%) to Isha (100%).
            val firstMs = prayers.first().timeMs
            val lastMs = prayers.last().timeMs
            val progressPct = when {
                firstMs <= 0L || lastMs <= firstMs -> 0
                nowMs <= firstMs -> 0
                nowMs >= lastMs -> 100
                else -> (((nowMs - firstMs).toDouble() / (lastMs - firstMs).toDouble()) * 100.0).toInt().coerceIn(0, 100)
            }

            // Format as -HH:MM (aligned to the minute tick alarm) so seconds never appear frozen.
            val totalMinutes = if (countdownMs <= 0L) 0 else ((countdownMs + 59_999L) / 60_000L).toInt()
            val hh = totalMinutes / 60
            val mm = totalMinutes % 60
            val countdownVal = "-${hh.toString().padStart(2, '0')}:${mm.toString().padStart(2, '0')}"

            // Unified date line: الثلاثاء | 29 ديسمبر 2026 | 20 رجب 1448
            val weekday = chosen.optString("weekdayPlain").takeIf { it.isNotBlank() }
                ?: weekdayPlain(cal.get(Calendar.DAY_OF_WEEK))
            val gregPart = chosen.optString("gregCompact").takeIf { it.isNotBlank() }
                ?: "${cal.get(Calendar.DAY_OF_MONTH).toString().padStart(2, '0')} ${gregMonthAr(cal.get(Calendar.MONTH))} ${cal.get(Calendar.YEAR)}"
            val hijriPart = chosen.optString("hijriCompact").takeIf { it.isNotBlank() }
                ?: chosen.optString("hijriAr").replace(" هـ", "").trim()
            val dateLine = if (hijriPart.isNotBlank()) "$weekday | $gregPart | $hijriPart" else "$weekday | $gregPart"

            SixPrayerState(
                prayers = prayers,
                activePrayerIndex = pillIdx,
                progressPercent = progressPct,
                countdownLabel = countdownLabel,
                countdownValue = countdownVal,
                footerDateLine = dateLine,
            )
        } catch (_: Exception) {
            SixPrayerState(defaultPrayers, -1, 0, "المتبقي", "--:--", fallbackDate)
        }
    }

    private fun renderPrayerBodyBitmap(
        widthPx: Int,
        heightPx: Int,
        state: SixPrayerState,
        cfg: CalligraphicConfig,
        useArabicDigits: Boolean,
        uiTypeface: Typeface,
    ): Bitmap {
        val bmp = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val w = widthPx.toFloat()
        val h = heightPx.toFloat()
        val textColor = cfg.textColorArgb
        val mutedColor = Color.argb(190, Color.red(textColor), Color.green(textColor), Color.blue(textColor))
        val trackColor = Color.argb(72, Color.red(textColor), Color.green(textColor), Color.blue(textColor))
        val pillStrokeColor = Color.argb(135, Color.red(textColor), Color.green(textColor), Color.blue(textColor))
        val pillFillColor = Color.argb(26, Color.red(textColor), Color.green(textColor), Color.blue(textColor))
        val shadowColor = shadowColorFor(textColor)

        val count = state.prayers.size.coerceAtLeast(1)
        val colWidth = w / count.toFloat()
        val scale = cfg.scale.coerceIn(0.75f, 1.30f)

        val labelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = uiTypeface
            textAlign = Paint.Align.CENTER
            color = mutedColor
            textSize = (h * 0.135f * scale).coerceIn(18f, h * 0.19f)
            if (cfg.textShadowEnabled) setShadowLayer(3f, 0f, 1.5f, shadowColor)
        }
        val timePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = Typeface.create(uiTypeface, Typeface.BOLD)
            textAlign = Paint.Align.CENTER
            color = textColor
            textSize = (h * 0.155f * scale).coerceIn(20f, h * 0.22f)
            if (cfg.textShadowEnabled) setShadowLayer(3f, 0f, 1.5f, shadowColor)
        }
        val footerPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = uiTypeface
            color = mutedColor
            textSize = (h * 0.125f * scale).coerceIn(16f, h * 0.175f)
            if (cfg.textShadowEnabled) setShadowLayer(3f, 0f, 1.5f, shadowColor)
        }
        val countdownPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = Typeface.create(uiTypeface, Typeface.BOLD)
            color = textColor
            textSize = (h * 0.135f * scale).coerceIn(17f, h * 0.185f)
            if (cfg.textShadowEnabled) setShadowLayer(3f, 0f, 1.5f, shadowColor)
        }

        val labelY = h * 0.21f
        val timeY = h * 0.45f

        // 6 prayers horizontally from RIGHT to LEFT (RTL: Fajr on far right, Isha on far left).
        for (i in 0 until count) {
            val prayer = state.prayers[i]
            val cx = w - colWidth * (i + 0.5f)
            val isActive = i == state.activePrayerIndex
            labelPaint.color = if (isActive) textColor else mutedColor
            labelPaint.typeface = if (isActive) Typeface.create(uiTypeface, Typeface.BOLD) else uiTypeface

            val formattedTime = WirdWidgetStore.formatDigits(prayer.timeText, useArabicDigits)
            canvas.drawText(prayer.labelAr, cx, labelY, labelPaint)

            if (isActive) {
                val pillHalfW = (maxOf(timePaint.measureText(formattedTime) * 0.72f, colWidth * 0.36f)).coerceAtMost(colWidth * 0.47f)
                val pillH = timePaint.textSize * 1.48f
                val fm = timePaint.fontMetrics
                val centerY = timeY + (fm.ascent + fm.descent) / 2f
                val pillRect = RectF(cx - pillHalfW, centerY - pillH / 2f, cx + pillHalfW, centerY + pillH / 2f)
                val pillFill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.FILL
                    color = pillFillColor
                }
                val pillStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = 2.2f
                    color = pillStrokeColor
                }
                canvas.drawRoundRect(pillRect, pillH / 2f, pillH / 2f, pillFill)
                canvas.drawRoundRect(pillRect, pillH / 2f, pillH / 2f, pillStroke)
            }
            canvas.drawText(formattedTime, cx, timeY, timePaint)
        }

        // Thin horizontal RTL progress bar (filled from right to left).
        val barTop = h * 0.625f
        val barH = (h * 0.052f).coerceIn(6f, 12f)
        val barRect = RectF(8f, barTop, w - 8f, barTop + barH)
        val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = trackColor
        }
        canvas.drawRoundRect(barRect, barH / 2f, barH / 2f, trackPaint)

        val fillW = ((w - 16f) * (state.progressPercent / 100f)).coerceAtLeast(barH).coerceAtMost(w - 16f)
        if (state.progressPercent > 0) {
            val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.FILL
                color = cfg.accentColorArgb
            }
            canvas.drawRoundRect(RectF((w - 8f) - fillW, barTop, w - 8f, barTop + barH), barH / 2f, barH / 2f, fillPaint)
        }

        // Footer Row: unified date line on RIGHT, countdown on LEFT.
        val footerY = h * 0.875f
        val dateText = WirdWidgetStore.formatDigits(state.footerDateLine, useArabicDigits)
        val countdownText = "${state.countdownLabel} ${WirdWidgetStore.formatDigits(state.countdownValue, useArabicDigits)}"

        // Ensure date + countdown never collide even when widget is resized narrow.
        val cdW = countdownPaint.measureText(countdownText)
        val maxDateW = (w - 28f - cdW).coerceAtLeast(w * 0.45f)
        val dateW = footerPaint.measureText(dateText)
        if (dateW > maxDateW && dateW > 1f) {
            footerPaint.textSize *= (maxDateW / dateW)
        }

        footerPaint.textAlign = Paint.Align.RIGHT
        canvas.drawText(dateText, w - 10f, footerY, footerPaint)

        countdownPaint.textAlign = Paint.Align.LEFT
        canvas.drawText(countdownText, 10f, footerY, countdownPaint)

        return bmp
    }

    // =========================================================================
    // 2. Calligraphic Transparent Interactive Ayah Widget (Reference Photo 2)
    // =========================================================================

    private fun loadCuratedPool(context: Context): List<CalligraphicAyahEntry> {
        cachedPool?.let { return it }
        val list = mutableListOf<CalligraphicAyahEntry>()
        try {
            context.resources.openRawResource(R.raw.calligraphic_ayahs).bufferedReader(Charsets.UTF_8).use { reader ->
                val root = JSONObject(reader.readText())
                val arr = root.optJSONArray("items") ?: JSONArray()
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    val t = o.optString("t").trim()
                    if (t.isNotEmpty()) {
                        list.add(
                            CalligraphicAyahEntry(
                                surahId = o.optInt("s", 1),
                                ayahNumber = o.optInt("a", 1),
                                pageNumber = o.optInt("p", 1),
                                surahNameAr = o.optString("sn", ""),
                                textUthmani = t,
                                isDua = o.optInt("d", 0) == 1,
                            ),
                        )
                    }
                }
            }
        } catch (_: Exception) {
            // Safe fallback stays faithful to verbatim Tanzil 94:5 if raw resource were unavailable.
            list.add(
                CalligraphicAyahEntry(
                    surahId = 94,
                    ayahNumber = 5,
                    pageNumber = 596,
                    surahNameAr = "سورة الشرح",
                    textUthmani = "فَإِنَّ مَعَ ٱلْعُسْرِ يُسْرًا",
                    isDua = false,
                ),
            )
        }
        if (list.isNotEmpty()) {
            cachedPool = list
        }
        return list
    }

    private fun findDriftDatabaseFile(context: Context): File? {
        val dataDir = context.applicationInfo.dataDir
        val candidates = listOf(
            File(dataDir, "app_flutter/wird_app.sqlite.sqlite"),
            File(dataDir, "app_flutter/wird_app.sqlite"),
            context.getDatabasePath("wird_app.sqlite"),
        )
        return candidates.firstOrNull { it.exists() && it.length() > 0L }
    }

    private fun queryRandomFullQuranAyah(context: Context): CalligraphicAyahEntry? {
        val dbFile = findDriftDatabaseFile(context) ?: return null
        return try {
            SQLiteDatabase.openDatabase(dbFile.absolutePath, null, SQLiteDatabase.OPEN_READONLY).use { db ->
                val cursor = db.rawQuery(
                    """
                    SELECT a.surah_id, a.ayah_number, a.page_number, s.name_ar, a.text_uthmani
                    FROM ayahs a
                    INNER JOIN surahs s ON s.id = a.surah_id
                    WHERE LENGTH(a.text_simple_clean) BETWEEN 18 AND 195
                    ORDER BY RANDOM()
                    LIMIT 1
                    """.trimIndent(),
                    null,
                )
                cursor.use {
                    if (it.moveToFirst()) {
                        CalligraphicAyahEntry(
                            surahId = it.getInt(0),
                            ayahNumber = it.getInt(1),
                            pageNumber = it.getInt(2),
                            surahNameAr = "سورة ${it.getString(3)}",
                            textUthmani = it.getString(4),
                            isDua = false,
                        )
                    } else {
                        null
                    }
                }
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun activePool(context: Context, sourceKey: String): List<CalligraphicAyahEntry> {
        val all = loadCuratedPool(context)
        return when (sourceKey) {
            "duas" -> all.filter { it.isDua }.ifEmpty { all }
            else -> all
        }
    }

    fun advanceAndRefreshAyahWidgets(context: Context) {
        val cfg = loadConfig(context)
        val pool = activePool(context, cfg.ayahSourceKey)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val current = prefs.getInt(KEY_AYAH_INDEX, 0).let { if (it < 0) 0 else it }
        var next = (current + 1) % pool.size
        if (pool.size > 2) {
            val step = 1 + random.nextInt(minOf(7, pool.size - 1))
            next = (current + step) % pool.size
        }
        prefs.edit().putInt(KEY_AYAH_INDEX, next).apply()

        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, WirdCalligraphicAyahWidgetProvider::class.java))
        if (ids.isNotEmpty()) {
            updateAyahWidgets(context, manager, ids)
        }
        scheduleAyahRotationAlarm(context)
    }

    fun updateAyahWidgets(context: Context, manager: AppWidgetManager, widgetIds: IntArray) {
        val cfg = loadConfig(context)
        val useArabicDigits = resolveUseArabicDigits(context)
        val quranFont = fontOrDefault(context, R.font.amiri_quran, Typeface.SERIF)
        val ruqaaFont = fontOrDefault(context, R.font.aref_ruqaa, Typeface.SERIF)
        val pool = activePool(context, cfg.ayahSourceKey)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val idx = prefs.getInt(KEY_AYAH_INDEX, 0).let { if (it < 0) 0 else it }

        val entry = if (cfg.ayahSourceKey == "fullQuran") {
            queryRandomFullQuranAyah(context) ?: pool[idx % pool.size]
        } else {
            pool[idx % pool.size]
        }

        val tapIntent = if (cfg.ayahTapActionKey == "openMushaf") {
            PendingIntent.getActivity(
                context,
                REQ_OPEN_AYAH_MUSHAF,
                Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                    putExtra(
                        WirdWidgetStore.EXTRA_ROUTE,
                        "/quran/read?page=${entry.pageNumber}&surah=${entry.surahId}&ayah=${entry.ayahNumber}&flash=1",
                    )
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        } else {
            PendingIntent.getBroadcast(
                context,
                REQ_NEXT_AYAH,
                Intent(context, WirdCalligraphicAyahWidgetProvider::class.java).apply {
                    action = ACTION_NEXT_AYAH
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        for (widgetId in widgetIds) {
            val (wDp, hDp) = resolveWidgetSizeDp(manager, widgetId, 300, 128)
            val views = RemoteViews(context.packageName, R.layout.widget_calligraphic_ayah)
            views.setOnClickPendingIntent(R.id.wca_root, tapIntent)

            val padPx = dpToPx(context, cfg.paddingDp.toFloat()).toInt().coerceIn(0, 72)
            views.setViewPadding(R.id.wca_canvas_img, padPx, (padPx * 0.5f).toInt(), padPx, (padPx * 0.5f).toInt())

            val bgBmp = renderCardBackgroundBitmap(
                widthPx = (wDp * 2).coerceIn(160, 720),
                heightPx = (hDp * 2).coerceIn(88, 480),
                radiusPx = cfg.cornerRadiusDp * 2f,
                bgColorArgb = cfg.bgColorArgb,
                opacity = cfg.opacity,
            )
            views.setImageViewBitmap(R.id.wca_bg_image, bgBmp)

            val (cW, cH) = safeDimensionsPx(
                targetW = (wDp * 2.8f).toInt(),
                targetH = (hDp * 2.8f).toInt(),
                maxW = 960,
                maxH = 540,
            )
            val canvasBmp = renderCalligraphicAyahBitmap(
                widthPx = cW,
                heightPx = cH,
                entry = entry,
                cfg = cfg,
                useArabicDigits = useArabicDigits,
                quranTypeface = quranFont,
                ruqaaTypeface = ruqaaFont,
            )
            views.setImageViewBitmap(R.id.wca_canvas_img, canvasBmp)

            manager.updateAppWidget(widgetId, views)
        }
    }

    private fun drawOrnateBracket(
        canvas: Canvas,
        centerX: Float,
        centerY: Float,
        height: Float,
        isRightSide: Boolean,
        strokePaint: Paint,
        fillPaint: Paint,
    ) {
        val dir = if (isRightSide) 1f else -1f
        val halfH = height * 0.5f
        val curveW = (height * 0.24f).coerceIn(12f, 34f)
        val path = Path().apply {
            moveTo(centerX - dir * curveW * 0.55f, centerY - halfH)
            quadTo(
                centerX + dir * curveW * 0.85f,
                centerY - halfH * 0.36f,
                centerX + dir * curveW * 0.15f,
                centerY - height * 0.08f,
            )
            quadTo(
                centerX + dir * curveW * 0.55f,
                centerY,
                centerX + dir * curveW * 0.15f,
                centerY + height * 0.08f,
            )
            quadTo(
                centerX + dir * curveW * 0.85f,
                centerY + halfH * 0.36f,
                centerX - dir * curveW * 0.55f,
                centerY + halfH,
            )
        }
        canvas.drawPath(path, strokePaint)

        // Small decorative floral dot at midpoint matching Photo 2 ornate brackets.
        val petalR = (height * 0.055f).coerceIn(3f, 8f)
        canvas.drawCircle(centerX + dir * curveW * 0.45f, centerY, petalR, strokePaint)
        canvas.drawCircle(centerX + dir * curveW * 0.45f, centerY, petalR * 0.38f, fillPaint)
    }

    private fun drawAyahMedallion(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        radius: Float,
        numText: String,
        strokeColor: Int,
        textColor: Int,
        shadowEnabled: Boolean,
    ) {
        val shadow = shadowColorFor(textColor)
        val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            color = strokeColor
            strokeWidth = (radius * 0.11f).coerceIn(1.5f, 3.2f)
            if (shadowEnabled) setShadowLayer(3f, 0f, 1f, shadow)
        }
        // 8-petal scalloped rosette ring (clean geometric vector matching Photo 2 medallion).
        val path = Path()
        val steps = 32
        for (i in 0..steps) {
            val angle = (i.toDouble() / steps) * 2.0 * Math.PI
            val wobble = 1.0 + 0.11 * cos(angle * 8.0)
            val r = radius * wobble.toFloat()
            val x = cx + r * cos(angle).toFloat()
            val y = cy + r * sin(angle).toFloat()
            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        path.close()
        canvas.drawPath(path, strokePaint)
        canvas.drawCircle(cx, cy, radius * 0.78f, strokePaint)

        val numPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textColor
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create(Typeface.SERIF, Typeface.BOLD)
            textSize = (radius * (if (numText.length >= 3) 0.78f else 0.92f)).coerceAtLeast(11f)
            if (shadowEnabled) setShadowLayer(2f, 0f, 1f, shadow)
        }
        val fm = numPaint.fontMetrics
        val baseline = cy - (fm.ascent + fm.descent) / 2f
        canvas.drawText(numText, cx, baseline, numPaint)
    }

    private fun renderCalligraphicAyahBitmap(
        widthPx: Int,
        heightPx: Int,
        entry: CalligraphicAyahEntry,
        cfg: CalligraphicConfig,
        useArabicDigits: Boolean,
        quranTypeface: Typeface,
        ruqaaTypeface: Typeface,
    ): Bitmap {
        val bmp = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val w = widthPx.toFloat()
        val h = heightPx.toFloat()
        val color = cfg.textColorArgb
        val accent = cfg.accentColorArgb
        val shadow = shadowColorFor(color)

        val bracketReserve = (w * 0.085f).coerceIn(30f, 64f)
        val footerAreaH = (h * 0.25f).coerceIn(48f, 96f)
        val textAreaW = (w - bracketReserve * 2f - 20f).coerceAtLeast(100f).toInt()
        val textAreaH = (h - footerAreaH - 18f).coerceAtLeast(48f)

        val textPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = quranTypeface
            this.color = color
            if (cfg.textShadowEnabled) {
                setShadowLayer(4f, 0f, 2f, shadow)
            }
        }

        // Fit font size dynamically so even longer verses stay crisp with zero clipping.
        var fontSize = (textAreaH * 0.44f * cfg.scale.coerceIn(0.75f, 1.35f)).coerceIn(22f, 76f)
        var layout: StaticLayout
        while (true) {
            textPaint.textSize = fontSize
            layout = StaticLayout.Builder.obtain(
                entry.textUthmani,
                0,
                entry.textUthmani.length,
                textPaint,
                textAreaW,
            )
                .setAlignment(Layout.Alignment.ALIGN_CENTER)
                .setTextDirection(TextDirectionHeuristics.RTL)
                .setLineSpacing(0f, 1.35f)
                .setIncludePad(true)
                .build()
            if (layout.height <= textAreaH || fontSize <= 18f) {
                break
            }
            fontSize -= 2.5f
        }

        val textTop = ((h - footerAreaH) - layout.height) / 2f + 4f
        val textCenterY = textTop + layout.height / 2f
        val maxBracketH = (h * 0.62f).coerceAtLeast(20f)
        val bracketH = (layout.height * 0.88f).coerceIn(minOf(58f, maxBracketH), maxBracketH)

        canvas.save()
        canvas.translate((w - textAreaW) / 2f, textTop.coerceAtLeast(6f))
        layout.draw(canvas)
        canvas.restore()

        val bracketStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = (bracketH * 0.032f).coerceIn(2f, 4f)
            strokeCap = Paint.Cap.ROUND
            this.color = accent
            if (cfg.textShadowEnabled) setShadowLayer(3f, 0f, 1.5f, shadow)
        }
        val bracketFill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            this.color = accent
        }
        val leftX = ((w - textAreaW) / 2f) - bracketReserve * 0.48f
        val rightX = ((w + textAreaW) / 2f) + bracketReserve * 0.48f
        val minBracketCY = bracketH / 2f + 4f
        val maxBracketCY = (h - footerAreaH - bracketH / 2f).coerceAtLeast(minBracketCY)
        val safeBracketCY = textCenterY.coerceIn(minBracketCY, maxBracketCY)
        drawOrnateBracket(canvas, rightX, safeBracketCY, bracketH, true, bracketStroke, bracketFill)
        drawOrnateBracket(canvas, leftX, safeBracketCY, bracketH, false, bracketStroke, bracketFill)

        // Centered footer: calligraphic Surah name + ornate Ayah number rosette medallion.
        val footerCY = h - footerAreaH * 0.50f
        val medallionR = (footerAreaH * 0.34f).coerceIn(18f, 32f)
        val numText = WirdWidgetStore.formatDigits("${entry.ayahNumber}", useArabicDigits)
        val surahPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = ruqaaTypeface
            this.color = color
            textAlign = Paint.Align.RIGHT
            textSize = (footerAreaH * 0.46f * cfg.scale.coerceIn(0.85f, 1.2f)).coerceIn(20f, 40f)
            if (cfg.textShadowEnabled) setShadowLayer(3f, 0f, 1.5f, shadow)
        }
        val surahW = surahPaint.measureText(entry.surahNameAr)
        val gap = medallionR * 0.65f
        val totalW = surahW + gap + medallionR * 2f
        val rightEdge = w / 2f + totalW / 2f
        val fm = surahPaint.fontMetrics
        canvas.drawText(entry.surahNameAr, rightEdge, footerCY - (fm.ascent + fm.descent) / 2f, surahPaint)
        drawAyahMedallion(
            canvas = canvas,
            cx = rightEdge - surahW - gap - medallionR,
            cy = footerCY,
            radius = medallionR,
            numText = numText,
            strokeColor = accent,
            textColor = color,
            shadowEnabled = cfg.textShadowEnabled,
        )
        return bmp
    }

    // =========================================================================
    // 3. Battery-Friendly Alarm Scheduling (Ayah Rotation + Minute Prayer Tick)
    // =========================================================================

    private fun intervalMillis(key: String): Long? = when (key) {
        "min15" -> 15L * 60_000L
        "min30" -> 30L * 60_000L
        "hour1" -> 60L * 60_000L
        "hour3" -> 3L * 60L * 60_000L
        "hour6" -> 6L * 60L * 60_000L
        "hour12" -> 12L * 60L * 60_000L
        "daily" -> 24L * 60L * 60_000L
        "manual" -> null
        else -> 60L * 60_000L
    }

    fun scheduleAyahRotationAlarm(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, WirdCalligraphicAyahWidgetProvider::class.java))
        val pending = PendingIntent.getBroadcast(
            context,
            REQ_AUTO_AYAH,
            Intent(context, WirdCalligraphicAyahWidgetProvider::class.java).apply {
                action = ACTION_AUTO_NEXT_AYAH
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val interval = intervalMillis(loadConfig(context).ayahIntervalKey)
        if (ids.isEmpty() || interval == null) {
            alarmManager.cancel(pending)
            return
        }
        val triggerAt = System.currentTimeMillis() + interval
        try {
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC, triggerAt, pending)
        } catch (_: Exception) {
            alarmManager.set(AlarmManager.RTC, triggerAt, pending)
        }
    }

    fun schedulePrayerMinuteTick(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, WirdCalligraphicPrayerWidgetProvider::class.java))
        val pending = PendingIntent.getBroadcast(
            context,
            REQ_PRAYER_TICK,
            Intent(context, WirdCalligraphicPrayerWidgetProvider::class.java).apply {
                action = ACTION_REFRESH_CALLIGRAPHIC_PRAYER
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        if (ids.isEmpty()) {
            alarmManager.cancel(pending)
            return
        }
        // Uses AlarmManager.RTC (never wakes sleeping devices) aligned to the next minute.
        val now = System.currentTimeMillis()
        val nextMinute = ((now / 60_000L) + 1L) * 60_000L + 200L
        try {
            alarmManager.set(AlarmManager.RTC, nextMinute, pending)
        } catch (_: Exception) {
        }
    }
}
