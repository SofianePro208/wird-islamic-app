package com.wird.wird

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle

class WirdCompactWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        WirdWidgetStore.updateCompactWidgets(context, appWidgetManager, appWidgetIds)
        WirdWidgetStore.scheduleNextBoundaryAlarm(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle?,
    ) {
        WirdWidgetStore.updateCompactWidgets(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onDisabled(context: Context) {
        WirdWidgetStore.updateAllWidgetsAndScheduleNext(context)
    }
}
