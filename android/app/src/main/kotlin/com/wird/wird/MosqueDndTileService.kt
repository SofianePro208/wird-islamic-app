package com.wird.wird

import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import androidx.annotation.RequiresApi

/**
 * Android Quick Settings tile toggling Mosque Auto-Silent (Alarms-Only DND)
 * with guaranteed 30-minute auto-restore so the phone is never stuck muted.
 * Complies strictly with Android 14/15/16 PendingIntent launch restrictions.
 */
@RequiresApi(Build.VERSION_CODES.N)
class MosqueDndTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        MosqueDndManager.checkAndRestoreIfOverdue(applicationContext)
        syncTileState()
    }

    override fun onClick() {
        super.onClick()
        if (!MosqueDndManager.hasDndPermission(applicationContext)) {
            openDndPermissionScreen()
            return
        }
        if (MosqueDndManager.isCurrentlySilenced(applicationContext)) {
            MosqueDndManager.restoreNow(applicationContext)
        } else {
            MosqueDndManager.activateManualSilence(applicationContext, durationMinutes = 30)
        }
        syncTileState()
    }

    private fun syncTileState() {
        val tile = qsTile ?: return
        val hasPerm = MosqueDndManager.hasDndPermission(applicationContext)
        val silenced = hasPerm && MosqueDndManager.isCurrentlySilenced(applicationContext)
        tile.state = if (silenced) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.label = getString(R.string.qs_mosque_dnd_label)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = when {
                !hasPerm -> "يتطلب إذن عدم الإزعاج"
                silenced -> "صامت المسجد فعّال"
                else -> "كتم 30 دقيقة"
            }
        }
        tile.updateTile()
    }

    private fun openDndPermissionScreen() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
        } else {
            Intent(Settings.ACTION_SETTINGS)
        }.apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val pi = PendingIntent.getActivity(
                this,
                9302,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            startActivityAndCollapse(pi)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }
}
