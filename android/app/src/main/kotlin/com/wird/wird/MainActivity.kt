package com.wird.wird

import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : AudioServiceActivity() {
    private var platformChannel: MethodChannel? = null
    private var pendingRoute: String? = null
    private var previewPlayer: MediaPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pendingRoute = intent?.getStringExtra(WirdWidgetStore.EXTRA_ROUTE)

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.wird.wird/platform")
        platformChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "takeLaunchRoute" -> {
                    val route = pendingRoute
                    pendingRoute = null
                    result.success(route)
                }

                "updateHomeWidgets" -> {
                    try {
                        @Suppress("UNCHECKED_CAST")
                        val map = call.arguments as? Map<String, Any?>
                        if (map != null) {
                            val json = JSONObject(map).toString()
                            WirdWidgetStore.saveSnapshot(applicationContext, json)
                            WirdWidgetStore.updateAllWidgetsAndScheduleNext(applicationContext)
                        }
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("widget_update_failed", e.message, null)
                    }
                }

                "playAdhanPreview" -> {
                    val resourceName = call.argument<String>("resource")
                    result.success(playPreview(resourceName))
                }

                "stopAdhanPreview" -> {
                    stopPreview()
                    result.success(null)
                }

                "setKeepScreenOn" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    runOnUiThread {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                    }
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val route = intent.getStringExtra(WirdWidgetStore.EXTRA_ROUTE)
        if (!route.isNullOrBlank()) {
            pendingRoute = route
            platformChannel?.invokeMethod("onOpenRoute", route)
        }
    }

    private fun playPreview(resourceName: String?): Boolean {
        stopPreview()
        if (resourceName.isNullOrBlank()) return false
        return try {
            val resId = resources.getIdentifier(resourceName, "raw", packageName)
            if (resId == 0) return false
            val uri = Uri.parse("android.resource://$packageName/$resId")
            val player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build(),
                )
                setDataSource(applicationContext, uri)
                setOnCompletionListener { mp ->
                    mp.release()
                    if (previewPlayer === mp) {
                        previewPlayer = null
                    }
                }
                setOnErrorListener { mp, _, _ ->
                    mp.release()
                    if (previewPlayer === mp) {
                        previewPlayer = null
                    }
                    true
                }
                prepare()
                start()
            }
            previewPlayer = player
            true
        } catch (_: Exception) {
            stopPreview()
            false
        }
    }

    private fun stopPreview() {
        try {
            previewPlayer?.let { player ->
                if (player.isPlaying) {
                    player.stop()
                }
                player.release()
            }
        } catch (_: Exception) {
            // Safe cleanup if player was already released.
        } finally {
            previewPlayer = null
        }
    }

    override fun onDestroy() {
        stopPreview()
        super.onDestroy()
    }
}
