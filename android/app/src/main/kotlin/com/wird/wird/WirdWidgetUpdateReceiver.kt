package com.wird.wird

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Refreshes Wird home screen widgets cleanly on prayer transitions, midnight,
 * reboot (`BOOT_COMPLETED`), package updates, or system clock/timezone shifts.
 */
class WirdWidgetUpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        when (action) {
            WirdWidgetStore.ACTION_UPDATE_WIDGETS,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_DATE_CHANGED,
            -> WirdWidgetStore.updateAllWidgetsAndScheduleNext(context)
        }
    }
}
