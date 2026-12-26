package com.wird.wird

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * BroadcastReceiver driving Mosque Auto-Silent start/restore alarms and
 * ensuring overdue silent states are always restored after reboot or clock shifts.
 */
class MosqueDndReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            MosqueDndManager.ACTION_MOSQUE_DND_START -> {
                val endMs = intent.getLongExtra(MosqueDndManager.EXTRA_END_MS, 0L)
                MosqueDndManager.activateSilence(context.applicationContext, endMs)
            }

            MosqueDndManager.ACTION_MOSQUE_DND_RESTORE -> {
                MosqueDndManager.restoreNow(context.applicationContext)
            }

            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            -> {
                MosqueDndManager.handleBootOrTimeChange(context.applicationContext)
            }
        }
    }
}
