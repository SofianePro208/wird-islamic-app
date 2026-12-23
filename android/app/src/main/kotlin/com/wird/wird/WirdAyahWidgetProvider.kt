package com.wird.wird

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle

class WirdAyahWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        WirdWidgetStore.updateAyahWidgets(context, appWidgetManager, appWidgetIds)
        WirdWidgetStore.scheduleNextBoundaryAlarm(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle?,
    ) {
        WirdWidgetStore.updateAyahWidgets(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onDisabled(context: Context) {
        WirdWidgetStore.updateAllWidgetsAndScheduleNext(context)
    }
}
