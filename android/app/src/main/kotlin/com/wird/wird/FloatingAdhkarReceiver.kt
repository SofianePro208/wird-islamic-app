package com.wird.wird

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Handles periodic floating Dhikr alarms and auto-reschedules cleanly after
 * device reboot (`BOOT_COMPLETED`) or app update (`MY_PACKAGE_REPLACED`).
 */
class FloatingAdhkarReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        when (action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            -> FloatingAdhkarManager.scheduleNextIfEnabled(context)

            FloatingAdhkarManager.ACTION_SHOW_FLOATING_DHIKR -> {
                FloatingAdhkarManager.scheduleNextIfEnabled(context)
                if (FloatingAdhkarManager.isEnabled(context) &&
                    FloatingAdhkarManager.hasOverlayPermission(context)
                ) {
                    FloatingAdhkarService.startShow(context, isPreview = false)
                }
            }
        }
    }
}
