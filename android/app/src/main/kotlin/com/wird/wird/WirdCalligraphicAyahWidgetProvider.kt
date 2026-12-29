package com.wird.wird

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Bundle

class WirdCalligraphicAyahWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            WirdCalligraphicWidgets.ACTION_NEXT_AYAH,
            WirdCalligraphicWidgets.ACTION_AUTO_NEXT_AYAH,
            -> WirdCalligraphicWidgets.advanceAndRefreshAyahWidgets(context)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        WirdCalligraphicWidgets.updateAyahWidgets(context, appWidgetManager, appWidgetIds)
        WirdCalligraphicWidgets.scheduleAyahRotationAlarm(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle?,
    ) {
        WirdCalligraphicWidgets.updateAyahWidgets(
            context,
            appWidgetManager,
            intArrayOf(appWidgetId),
        )
    }

    override fun onDisabled(context: Context) {
        WirdCalligraphicWidgets.scheduleAyahRotationAlarm(context)
    }
}
