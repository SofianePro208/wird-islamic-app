package com.wird.wird

import android.app.PendingIntent
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import androidx.annotation.RequiresApi

/**
 * Android Quick Settings tile toggling Wird's periodic Floating Adhkar overlay.
 * Complies strictly with Android 14/15/16 PendingIntent launch restrictions.
 */
@RequiresApi(Build.VERSION_CODES.N)
class FloatingAdhkarTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        syncTileState()
    }

    override fun onClick() {
        super.onClick()
        if (!FloatingAdhkarManager.hasOverlayPermission(applicationContext)) {
            openOverlayPermissionScreen()
            return
        }
        val next = !FloatingAdhkarManager.isEnabled(applicationContext)
        FloatingAdhkarManager.setEnabled(applicationContext, next)
        syncTileState()
    }

    private fun syncTileState() {
        val tile = qsTile ?: return
        val hasPerm = FloatingAdhkarManager.hasOverlayPermission(applicationContext)
        val enabled = hasPerm && FloatingAdhkarManager.isEnabled(applicationContext)
        tile.state = if (enabled) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.label = getString(R.string.qs_floating_adhkar_label)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = when {
                !hasPerm -> "يتطلب إذن الظهور"
                enabled -> "مفعّلة"
                else -> "متوقفة"
            }
        }
        tile.updateTile()
    }

    private fun openOverlayPermissionScreen() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName"),
            )
        } else {
            Intent(Settings.ACTION_SETTINGS)
        }.apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        launchWithCollapse(intent)
    }

    private fun launchWithCollapse(intent: Intent) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val pi = PendingIntent.getActivity(
                this,
                9301,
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
