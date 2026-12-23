package com.wird.wird

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context

class WirdExpandedWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        WirdWidgetStore.updateExpandedWidgets(context, appWidgetManager, appWidgetIds)
        WirdWidgetStore.scheduleNextBoundaryAlarm(context)
    }

    override fun onDisabled(context: Context) {
        WirdWidgetStore.updateAllWidgetsAndScheduleNext(context)
    }
}
