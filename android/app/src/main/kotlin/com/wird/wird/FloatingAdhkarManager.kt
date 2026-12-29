package com.wird.wird

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.service.quicksettings.TileService
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import kotlin.math.abs

/**
 * Manages local persistence, quiet-hours evaluation, periodic AlarmManager
 * scheduling, Quick Settings tile sync, and the non-focusable WindowManager
 * floating Dhikr overlay card (4 theme styles, 4..20s duration, swipe/tap).
 */
object FloatingAdhkarManager {
    private const val PREFS_NAME = "wird_floating_adhkar_prefs"
    private const val KEY_CONFIG_JSON = "config_json"
    private const val KEY_CURSOR = "dhikr_cursor"
    private const val ALARM_REQUEST_CODE = 8901
    const val ACTION_SHOW_FLOATING_DHIKR = "com.wird.wird.ACTION_SHOW_FLOATING_DHIKR"

    private val mainHandler = Handler(Looper.getMainLooper())
    private var activeView: View? = null
    private var autoDismissRunnable: Runnable? = null

    fun hasOverlayPermission(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(context)
        } else {
            true
        }
    }

    fun openOverlayPermissionSettings(context: Context): Boolean {
        return try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:${context.packageName}"),
                )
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

    fun syncQuickSettingsTile(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            try {
                TileService.requestListeningState(
                    context.applicationContext,
                    ComponentName(context.applicationContext, FloatingAdhkarTileService::class.java),
                )
            } catch (_: Exception) {
                // Safe no-op if tile has not been added to Quick Settings yet.
            }
        }
    }

    fun saveConfig(context: Context, payloadJson: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_CONFIG_JSON, payloadJson)
            .apply()
        syncQuickSettingsTile(context)
    }

    private fun readConfig(context: Context): JSONObject {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_CONFIG_JSON, null)
        return try {
            if (raw.isNullOrBlank()) JSONObject() else JSONObject(raw)
        } catch (_: Exception) {
            JSONObject()
        }
    }

    fun isEnabled(context: Context): Boolean = readConfig(context).optBoolean("enabled", false)

    fun setEnabled(context: Context, enabled: Boolean) {
        val cfg = readConfig(context)
        cfg.put("enabled", enabled)
        saveConfig(context, cfg.toString())
        if (enabled) {
            scheduleNextIfEnabled(context)
        } else {
            cancelScheduled(context)
            val wm = context.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
            if (wm != null) {
                mainHandler.post { removeActiveViewNow(wm) }
            }
        }
        syncQuickSettingsTile(context)
    }

    fun isWithinQuietHours(config: JSONObject, nowMs: Long = System.currentTimeMillis()): Boolean {
        if (!config.optBoolean("quietHoursEnabled", true)) return false
        val cal = Calendar.getInstance().apply { timeInMillis = nowMs }
        val minuteOfDay = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val start = ((config.optInt("quietStartMinutes", 23 * 60) % 1440) + 1440) % 1440
        val end = ((config.optInt("quietEndMinutes", 6 * 60) % 1440) + 1440) % 1440
        if (start == end) return false
        return if (start < end) {
            minuteOfDay in start until end
        } else {
            minuteOfDay >= start || minuteOfDay < end
        }
    }

    fun scheduleNextIfEnabled(context: Context) {
        val config = readConfig(context)
        if (!config.optBoolean("enabled", false) || !hasOverlayPermission(context)) {
            cancelScheduled(context)
            return
        }
        val intervalMinutes = config.optInt("intervalMinutes", 15).coerceIn(5, 60)
        val nowMs = System.currentTimeMillis()
        val triggerAtMs = nowMs + intervalMinutes * 60_000L

        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, FloatingAdhkarReceiver::class.java).apply {
            action = ACTION_SHOW_FLOATING_DHIKR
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

    fun cancelScheduled(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, FloatingAdhkarReceiver::class.java).apply {
            action = ACTION_SHOW_FLOATING_DHIKR
        }
        val pending = PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        alarmManager.cancel(pending)
    }

    private fun readEntries(config: JSONObject): List<Pair<String, String>> {
        val arr = config.optJSONArray("entries") ?: JSONArray()
        val result = mutableListOf<Pair<String, String>>()
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val text = obj.optString("text").trim()
            val cat = obj.optString("categoryAr", "ذِكر").trim()
            if (text.isNotEmpty()) {
                result.add(cat to text)
            }
        }
        if (result.isEmpty()) {
            result.add("تسبيح" to "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ")
            result.add("استغفار" to "أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ")
            result.add("صلاة على النبي ﷺ" to "اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ")
        }
        return result
    }

    private fun nextEntry(context: Context, entries: List<Pair<String, String>>): Pair<String, String> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val idx = prefs.getInt(KEY_CURSOR, 0).let { if (it < 0) 0 else it } % entries.size
        prefs.edit().putInt(KEY_CURSOR, (idx + 1) % entries.size).apply()
        return entries[idx]
    }

    /**
     * Shows or replaces the floating Dhikr overlay card on the main thread.
     * Invokes [onDismissed] when the card closes (via timeout, swipe, or close button).
     */
    fun showOverlay(
        context: Context,
        isPreview: Boolean,
        overrideConfigJson: String? = null,
        onDismissed: (() -> Unit)? = null,
    ): Boolean {
        val appContext = context.applicationContext
        if (!hasOverlayPermission(appContext)) {
            onDismissed?.invoke()
            return false
        }
        val config = try {
            if (!overrideConfigJson.isNullOrBlank()) JSONObject(overrideConfigJson) else readConfig(appContext)
        } catch (_: Exception) {
            readConfig(appContext)
        }

        if (!isPreview && (!config.optBoolean("enabled", false) || isWithinQuietHours(config))) {
            onDismissed?.invoke()
            return false
        }

        mainHandler.post {
            showOnMainThread(appContext, config, onDismissed)
        }
        return true
    }

    private fun dp(context: Context, value: Float): Int {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value,
            context.resources.displayMetrics,
        ).toInt()
    }

    private fun showOnMainThread(
        context: Context,
        config: JSONObject,
        onDismissed: (() -> Unit)?,
    ) {
        val wm = context.getSystemService(Context.WINDOW_SERVICE) as? WindowManager ?: run {
            onDismissed?.invoke()
            return
        }
        removeActiveViewNow(wm)

        val entries = readEntries(config)
        var currentEntry = nextEntry(context, entries)
        val durationMs = config.optInt("durationSeconds", 8).coerceIn(4, 20) * 1000L
        val fontScale = config.optDouble("fontScale", 1.0).toFloat().coerceIn(0.8f, 1.4f)
        val opacity = config.optDouble("opacity", 0.94).toFloat().coerceIn(0.4f, 1.0f)
        val position = config.optString("position", "top")
        val themeStyle = config.optString("themeStyle", "dark")
        val themePrimary = config.optInt("themePrimaryArgb", Color.rgb(15, 92, 74))

        val (baseBg, borderRgb, titleColor, bodyColor, hintColor) = when (themeStyle) {
            "light" -> arrayOf(
                Color.rgb(250, 248, 244),
                Color.rgb(15, 92, 74),
                Color.parseColor("#0F5C4A"),
                Color.parseColor("#16231F"),
                Color.parseColor("#566862"),
            )
            "appTheme" -> arrayOf(
                Color.rgb(Color.red(themePrimary), Color.green(themePrimary), Color.blue(themePrimary)),
                Color.rgb(255, 255, 255),
                Color.parseColor("#F5E8C4"),
                Color.WHITE,
                Color.parseColor("#DDE8E4"),
            )
            "glass" -> arrayOf(
                Color.rgb(16, 29, 36),
                Color.rgb(255, 255, 255),
                Color.parseColor("#F2DC99"),
                Color.WHITE,
                Color.parseColor("#D5E4E8"),
            )
            else -> arrayOf(
                Color.rgb(14, 43, 36),
                Color.rgb(217, 184, 115),
                Color.parseColor("#E3BE62"),
                Color.WHITE,
                Color.parseColor("#AFCBC2"),
            )
        }
        val effectiveOpacity = if (themeStyle == "glass") opacity.coerceAtMost(0.72f) else opacity

        val card = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            val padH = dp(context, 16f)
            val padV = dp(context, 12f)
            setPadding(padH, padV, padH, padV)
            alpha = 0f
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(context, 18f).toFloat()
                val bgAlpha = (effectiveOpacity * 255f).toInt().coerceIn(102, 255)
                setColor(Color.argb(bgAlpha, Color.red(baseBg), Color.green(baseBg), Color.blue(baseBg)))
                val strokeAlpha = (effectiveOpacity * 190f).toInt().coerceIn(90, 220)
                setStroke(
                    dp(context, 1.2f),
                    Color.argb(strokeAlpha, Color.red(borderRgb), Color.green(borderRgb), Color.blue(borderRgb)),
                )
            }
            elevation = dp(context, 10f).toFloat()
        }

        val header = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        val titleView = TextView(context).apply {
            text = "وِرد • ${currentEntry.first}"
            setTextColor(titleColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
            setTypeface(typeface, Typeface.BOLD)
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }

        val closeView = TextView(context).apply {
            text = "✕"
            setTextColor(hintColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            gravity = Gravity.CENTER
            val size = dp(context, 28f)
            layoutParams = LinearLayout.LayoutParams(size, size)
        }

        header.addView(titleView)
        header.addView(closeView)

        val bodyView = TextView(context).apply {
            text = currentEntry.second
            setTextColor(bodyColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f * fontScale)
            setTypeface(typeface, Typeface.BOLD)
            setLineSpacing(dp(context, 3f).toFloat(), 1.15f)
            setPadding(0, dp(context, 6f), 0, dp(context, 6f))
        }

        val hintView = TextView(context).apply {
            text = "اضغط للذكر التالي • اسحب للإغلاق"
            setTextColor(hintColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 10.5f)
        }

        card.addView(header)
        card.addView(bodyView)
        card.addView(hintView)

        val maxWidth = (context.resources.displayMetrics.widthPixels - dp(context, 28f)).coerceAtLeast(dp(context, 240f))
        val layoutType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
        val gravity = when (position) {
            "center" -> Gravity.CENTER_HORIZONTAL or Gravity.CENTER_VERTICAL
            "bottom" -> Gravity.CENTER_HORIZONTAL or Gravity.BOTTOM
            else -> Gravity.CENTER_HORIZONTAL or Gravity.TOP
        }
        val yOffset = when (position) {
            "center" -> 0
            "bottom" -> dp(context, 68f)
            else -> dp(context, 42f)
        }

        val params = WindowManager.LayoutParams(
            maxWidth,
            WindowManager.LayoutParams.WRAP_CONTENT,
            layoutType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply {
            this.gravity = gravity
            this.y = yOffset
        }

        var dismissed = false
        fun dismissWithAnimation(slideX: Float = 0f) {
            if (dismissed) return
            dismissed = true
            cancelAutoDismiss()
            card.animate()
                .alpha(0f)
                .translationX(slideX)
                .setDuration(180L)
                .setListener(object : AnimatorListenerAdapter() {
                    override fun onAnimationEnd(animation: Animator) {
                        if (activeView === card) {
                            removeActiveViewNow(wm)
                        }
                        onDismissed?.invoke()
                    }
                })
                .start()
        }

        fun resetAutoDismiss() {
            cancelAutoDismiss()
            val task = Runnable { dismissWithAnimation(0f) }
            autoDismissRunnable = task
            mainHandler.postDelayed(task, durationMs)
        }

        closeView.setOnClickListener { dismissWithAnimation(0f) }

        val touchSlop = ViewConfiguration.get(context).scaledTouchSlop
        val dismissThreshold = dp(context, 84f).toFloat()
        var downRawX = 0f
        var downRawY = 0f
        var isDragging = false

        card.setOnTouchListener { view, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downRawX = event.rawX
                    downRawY = event.rawY
                    isDragging = false
                    true
                }

                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downRawX
                    val dy = event.rawY - downRawY
                    if (!isDragging && (abs(dx) > touchSlop || abs(dy) > touchSlop)) {
                        isDragging = true
                    }
                    if (isDragging) {
                        view.translationX = dx
                        view.alpha = (1f - (abs(dx) / (dismissThreshold * 2.2f))).coerceIn(0.25f, 1f)
                    }
                    true
                }

                MotionEvent.ACTION_UP -> {
                    val dx = event.rawX - downRawX
                    val dy = event.rawY - downRawY
                    if (abs(dx) > dismissThreshold || abs(dy) > dismissThreshold) {
                        val target = if (dx >= 0f) view.width.toFloat() else -view.width.toFloat()
                        dismissWithAnimation(target)
                    } else if (!isDragging) {
                        currentEntry = nextEntry(context, entries)
                        titleView.text = "وِرد • ${currentEntry.first}"
                        bodyView.text = currentEntry.second
                        resetAutoDismiss()
                        view.performClick()
                    } else {
                        view.animate().translationX(0f).alpha(1f).setDuration(140L).start()
                    }
                    true
                }

                MotionEvent.ACTION_CANCEL -> {
                    view.animate().translationX(0f).alpha(1f).setDuration(140L).start()
                    true
                }

                else -> false
            }
        }

        try {
            wm.addView(card, params)
            activeView = card
            card.animate().alpha(1f).setDuration(220L).start()
            resetAutoDismiss()
        } catch (_: Exception) {
            activeView = null
            onDismissed?.invoke()
        }
    }

    private fun cancelAutoDismiss() {
        autoDismissRunnable?.let { mainHandler.removeCallbacks(it) }
        autoDismissRunnable = null
    }

    private fun removeActiveViewNow(wm: WindowManager) {
        cancelAutoDismiss()
        val view = activeView ?: return
        activeView = null
        try {
            wm.removeView(view)
        } catch (_: Exception) {
            // View was already detached by the system window manager.
        }
    }
}
