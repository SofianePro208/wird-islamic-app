package com.wird.wird

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle

class WirdCalligraphicPrayerWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == WirdCalligraphicWidgets.ACTION_REFRESH_CALLIGRAPHIC_PRAYER) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, WirdCalligraphicPrayerWidgetProvider::class.java),
            )
            if (ids.isNotEmpty()) {
                WirdCalligraphicWidgets.updatePrayerWidgets(context, manager, ids)
                WirdCalligraphicWidgets.schedulePrayerMinuteTick(context)
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        WirdCalligraphicWidgets.updatePrayerWidgets(context, appWidgetManager, appWidgetIds)
        WirdCalligraphicWidgets.schedulePrayerMinuteTick(context)
        WirdWidgetStore.scheduleNextBoundaryAlarm(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle?,
    ) {
        WirdCalligraphicWidgets.updatePrayerWidgets(
            context,
            appWidgetManager,
            intArrayOf(appWidgetId),
        )
    }

    override fun onDisabled(context: Context) {
        WirdCalligraphicWidgets.schedulePrayerMinuteTick(context)
        WirdWidgetStore.updateAllWidgetsAndScheduleNext(context)
    }
}
