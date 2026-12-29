package com.wird.wird

import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.view.Surface
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.lang.ref.WeakReference

class MainActivity : AudioServiceFragmentActivity() {
    private var platformChannel: MethodChannel? = null
    private var compassChannel: EventChannel? = null
    private var compassControlChannel: MethodChannel? = null
    private var compassHandler: NativeCompassStreamHandler? = null
    private var pendingRoute: String? = null
    private var previewPlayer: MediaPlayer? = null
    private var pendingSaveContent: String? = null
    private var pendingSaveResult: MethodChannel.Result? = null
    private var pendingPickResult: MethodChannel.Result? = null
    private var pendingRecordPermResult: MethodChannel.Result? = null

    companion object {
        private const val REQ_SAVE_BACKUP = 9101
        private const val REQ_PICK_BACKUP = 9102
        private const val MAX_BACKUP_BYTES = 10 * 1024 * 1024
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pendingRoute = resolveRouteFromIntent(intent)

        val weakActivity = WeakReference(this)
        val nativeCompass = NativeCompassStreamHandler(applicationContext) {
            val activity = weakActivity.get() ?: return@NativeCompassStreamHandler Surface.ROTATION_0
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    activity.display?.rotation ?: Surface.ROTATION_0
                } else {
                    @Suppress("DEPRECATION")
                    activity.windowManager.defaultDisplay?.rotation ?: Surface.ROTATION_0
                }
            } catch (_: Exception) {
                Surface.ROTATION_0
            }
        }
        compassHandler = nativeCompass
        compassChannel = EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.wird.wird/compass",
        ).also { it.setStreamHandler(nativeCompass) }
        compassControlChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.wird.wird/compass_control",
        ).also { ctrl ->
            ctrl.setMethodCallHandler { call, result ->
                when (call.method) {
                    "checkAvailability" -> result.success(nativeCompass.checkAvailability())
                    "setLocation" -> {
                        val lat = call.argument<Double>("latitude") ?: 36.7538
                        val lng = call.argument<Double>("longitude") ?: 3.0588
                        nativeCompass.setLocation(lat, lng)
                        result.success(null)
                    }
                    "getDeclination" -> {
                        val lat = call.argument<Double>("latitude") ?: 36.7538
                        val lng = call.argument<Double>("longitude") ?: 3.0588
                        result.success(nativeCompass.getGeomagneticInfo(lat, lng))
                    }
                    else -> result.notImplemented()
                }
            }
        }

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

                "saveBackupFile" -> {
                    val fileName = call.argument<String>("fileName") ?: "wird_backup.json"
                    val content = call.argument<String>("content")
                    if (content == null) {
                        result.error("invalid_args", "Backup content missing", null)
                        return@setMethodCallHandler
                    }
                    if (pendingSaveResult != null) {
                        result.error("busy", "Another save operation is active", null)
                        return@setMethodCallHandler
                    }
                    pendingSaveContent = content
                    pendingSaveResult = result
                    try {
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                            putExtra(Intent.EXTRA_TITLE, fileName)
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQ_SAVE_BACKUP)
                    } catch (e: Exception) {
                        pendingSaveContent = null
                        pendingSaveResult = null
                        result.error("saf_unavailable", e.message, null)
                    }
                }

                "pickBackupFile" -> {
                    if (pendingPickResult != null) {
                        result.error("busy", "Another pick operation is active", null)
                        return@setMethodCallHandler
                    }
                    pendingPickResult = result
                    try {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf("application/json", "text/plain", "application/octet-stream"),
                            )
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQ_PICK_BACKUP)
                    } catch (e: Exception) {
                        pendingPickResult = null
                        result.error("saf_unavailable", e.message, null)
                    }
                }

                "hasOverlayPermission" -> {
                    result.success(FloatingAdhkarManager.hasOverlayPermission(applicationContext))
                }

                "requestOverlayPermission" -> {
                    result.success(FloatingAdhkarManager.openOverlayPermissionSettings(this))
                }

                "configureFloatingAdhkar" -> {
                    try {
                        @Suppress("UNCHECKED_CAST")
                        val map = call.arguments as? Map<String, Any?>
                        if (map != null) {
                            val json = JSONObject(map).toString()
                            FloatingAdhkarManager.saveConfig(applicationContext, json)
                            FloatingAdhkarManager.scheduleNextIfEnabled(applicationContext)
                            FloatingAdhkarManager.syncQuickSettingsTile(applicationContext)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("floating_adhkar_config_failed", e.message, null)
                    }
                }

                "previewFloatingAdhkar" -> {
                    try {
                        @Suppress("UNCHECKED_CAST")
                        val map = call.arguments as? Map<String, Any?>
                        val json = map?.let { JSONObject(it).toString() }
                        if (!FloatingAdhkarManager.hasOverlayPermission(applicationContext)) {
                            result.success(false)
                        } else {
                            FloatingAdhkarService.startShow(
                                context = applicationContext,
                                isPreview = true,
                                overrideConfigJson = json,
                            )
                            result.success(true)
                        }
                    } catch (e: Exception) {
                        result.error("floating_adhkar_preview_failed", e.message, null)
                    }
                }

                "updateExtraWidgetsSnapshot" -> {
                    try {
                        @Suppress("UNCHECKED_CAST")
                        val map = call.arguments as? Map<String, Any?>
                        if (map != null) {
                            val json = JSONObject(map).toString()
                            WirdWidgetStore.saveExtraSnapshot(applicationContext, json)
                            WirdWidgetStore.updateAllWidgetsAndScheduleNext(applicationContext)
                        }
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("extra_widget_update_failed", e.message, null)
                    }
                }

                "applyWidgetStyle" -> {
                    try {
                        @Suppress("UNCHECKED_CAST")
                        val map = call.arguments as? Map<String, Any?>
                        if (map != null) {
                            val json = JSONObject(map).toString()
                            WirdWidgetStore.saveStyle(applicationContext, json)
                            WirdWidgetStore.updateAllWidgetsAndScheduleNext(applicationContext)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("widget_style_failed", e.message, null)
                    }
                }

                "applyCalligraphicWidgetConfig" -> {
                    try {
                        @Suppress("UNCHECKED_CAST")
                        val map = call.arguments as? Map<String, Any?>
                        if (map != null) {
                            val json = JSONObject(map).toString()
                            WirdCalligraphicWidgets.saveConfig(applicationContext, json)
                            WirdWidgetStore.updateAllWidgetsAndScheduleNext(applicationContext)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("calligraphic_widget_failed", e.message, null)
                    }
                }

                "advanceCalligraphicAyah" -> {
                    try {
                        WirdCalligraphicWidgets.advanceAndRefreshAyahWidgets(applicationContext)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("calligraphic_ayah_advance_failed", e.message, null)
                    }
                }

                "hasDndPermission" -> {
                    result.success(MosqueDndManager.hasDndPermission(applicationContext))
                }

                "requestDndPermission" -> {
                    result.success(MosqueDndManager.openDndPermissionSettings(this))
                }

                "configureMosqueDnd" -> {
                    try {
                        @Suppress("UNCHECKED_CAST")
                        val map = call.arguments as? Map<String, Any?>
                        if (map != null) {
                            val json = JSONObject(map).toString()
                            MosqueDndManager.saveConfigAndSchedule(applicationContext, json)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("mosque_dnd_failed", e.message, null)
                    }
                }

                "restoreDndNow" -> {
                    result.success(MosqueDndManager.restoreNow(applicationContext))
                }

                "isMosqueSilenced" -> {
                    result.success(MosqueDndManager.isCurrentlySilenced(applicationContext))
                }

                "openNearbyMosques" -> {
                    val lat = call.argument<Double>("latitude")
                    val lng = call.argument<Double>("longitude")
                    result.success(openNearbyMosques(lat, lng))
                }

                "hasRecordPermission" -> {
                    result.success(RecitationRecorderManager.hasRecordPermission(applicationContext))
                }

                "requestRecordPermission" -> {
                    if (RecitationRecorderManager.hasRecordPermission(applicationContext)) {
                        result.success(true)
                        return@setMethodCallHandler
                    }
                    if (pendingRecordPermResult != null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    pendingRecordPermResult = result
                    RecitationRecorderManager.requestRecordPermission(this)
                }

                "startRecitationRecording" -> {
                    val surahId = call.argument<Int>("surahId") ?: 1
                    val surahNameAr = call.argument<String>("surahNameAr") ?: ""
                    val ayahNumber = call.argument<Int>("ayahNumber") ?: 1
                    val pageNumber = call.argument<Int>("pageNumber") ?: 1
                    result.success(
                        RecitationRecorderManager.startRecording(
                            context = applicationContext,
                            surahId = surahId,
                            surahNameAr = surahNameAr,
                            ayahNumber = ayahNumber,
                            pageNumber = pageNumber,
                        ),
                    )
                }

                "stopRecitationRecording" -> {
                    result.success(RecitationRecorderManager.stopRecording(applicationContext))
                }

                "cancelRecitationRecording" -> {
                    RecitationRecorderManager.cancelRecording()
                    result.success(null)
                }

                "playRecitationRecording" -> {
                    val id = call.argument<String>("id") ?: ""
                    val ok = RecitationRecorderManager.playRecording(
                        context = applicationContext,
                        id = id,
                    ) {
                        runOnUiThread {
                            platformChannel?.invokeMethod("onRecorderPlaybackComplete", id)
                        }
                    }
                    result.success(ok)
                }

                "stopRecitationPlayback" -> {
                    RecitationRecorderManager.stopPlayback()
                    result.success(null)
                }

                "listRecitationRecordings" -> {
                    result.success(RecitationRecorderManager.listRecordings(applicationContext))
                }

                "deleteRecitationRecording" -> {
                    val id = call.argument<String>("id") ?: ""
                    result.success(RecitationRecorderManager.deleteRecording(applicationContext, id))
                }

                "clearRecitationRecordings" -> {
                    result.success(RecitationRecorderManager.clearAllRecordings(applicationContext))
                }

                "isArabicTtsAvailable" -> {
                    ArabicTtsManager.checkArabicAvailability(applicationContext) { available ->
                        runOnUiThread {
                            result.success(available)
                        }
                    }
                }

                "speakArabic" -> {
                    val text = call.argument<String>("text") ?: ""
                    val rate = (call.argument<Double>("rate") ?: 0.9).toFloat()
                    ArabicTtsManager.setOnCompleteCallback {
                        runOnUiThread {
                            platformChannel?.invokeMethod("onTtsComplete", null)
                        }
                    }
                    ArabicTtsManager.speak(applicationContext, text, rate) { started ->
                        runOnUiThread {
                            result.success(started)
                        }
                    }
                }

                "stopArabicTts" -> {
                    ArabicTtsManager.stop()
                    result.success(null)
                }

                "getMaterialYouSeedColor" -> {
                    if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.S) {
                        try {
                            val colorInt = getColor(android.R.color.system_accent1_600)
                            result.success(colorInt)
                        } catch (_: Exception) {
                            result.success(null)
                        }
                    } else {
                        result.success(null)
                    }
                }

                "getAdhanDiagnostics" -> {
                    result.success(AdhanDiagnosticsManager.getDiagnostics(applicationContext))
                }

                "openBatteryOptimizationSettings" -> {
                    result.success(AdhanDiagnosticsManager.openBatteryOptimizationSettings(this))
                }

                "openExactAlarmSettings" -> {
                    result.success(AdhanDiagnosticsManager.openExactAlarmSettings(this))
                }

                "openNotificationSettings" -> {
                    result.success(AdhanDiagnosticsManager.openNotificationSettings(this))
                }

                "openAppDetailsSettings" -> {
                    result.success(AdhanDiagnosticsManager.openAppDetailsSettings(this))
                }

                "saveImageToGallery" -> {
                    val fileName = call.argument<String>("fileName") ?: "wird_card.png"
                    val bytes = call.argument<ByteArray>("bytes")
                    if (bytes == null || bytes.isEmpty()) {
                        result.success(false)
                    } else {
                        result.success(saveImageToGallery(fileName, bytes))
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        MosqueDndManager.checkAndRestoreIfOverdue(applicationContext)
    }

    private fun openNearbyMosques(latitude: Double?, longitude: Double?): Boolean {
        val hasCoords = latitude != null && longitude != null
        val geoUri = if (hasCoords) {
            Uri.parse("geo:$latitude,$longitude?q=${Uri.encode("مسجد")}")
        } else {
            Uri.parse("geo:0,0?q=${Uri.encode("مسجد")}")
        }
        val geoIntent = Intent(Intent.ACTION_VIEW, geoUri).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            if (geoIntent.resolveActivity(packageManager) != null) {
                startActivity(geoIntent)
                return true
            }
        } catch (_: Exception) {
            // Fall through to web maps fallback.
        }
        val webUri = if (hasCoords) {
            Uri.parse("https://www.google.com/maps/search/?api=1&query=mosque+$latitude,$longitude")
        } else {
            Uri.parse("https://www.google.com/maps/search/?api=1&query=mosque")
        }
        val webIntent = Intent(Intent.ACTION_VIEW, webUri).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try {
            startActivity(webIntent)
            true
        } catch (_: Exception) {
            false
        }
    }

    @Deprecated("Deprecated in Android API; retained for AudioServiceActivity compatibility")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode == REQ_SAVE_BACKUP) {
            val cb = pendingSaveResult
            val content = pendingSaveContent
            pendingSaveResult = null
            pendingSaveContent = null
            if (cb == null) return
            if (resultCode != RESULT_OK || data?.data == null || content == null) {
                cb.success(false)
                return
            }
            try {
                contentResolver.openOutputStream(data.data!!, "wt")?.use { out ->
                    out.write(content.toByteArray(Charsets.UTF_8))
                    out.flush()
                } ?: throw IllegalStateException("Cannot open output stream")
                cb.success(true)
            } catch (e: Exception) {
                cb.error("save_failed", e.message, null)
            }
            return
        }

        if (requestCode == REQ_PICK_BACKUP) {
            val cb = pendingPickResult
            pendingPickResult = null
            if (cb == null) return
            if (resultCode != RESULT_OK || data?.data == null) {
                cb.success(null)
                return
            }
            try {
                val bytes = contentResolver.openInputStream(data.data!!)?.use { input ->
                    val buffer = ByteArray(8192)
                    val out = java.io.ByteArrayOutputStream()
                    var total = 0
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        total += read
                        if (total > MAX_BACKUP_BYTES) {
                            throw IllegalStateException("Backup file exceeds 10 MB limit")
                        }
                        out.write(buffer, 0, read)
                    }
                    out.toByteArray()
                } ?: throw IllegalStateException("Cannot open input stream")
                cb.success(String(bytes, Charsets.UTF_8))
            } catch (e: Exception) {
                cb.error("read_failed", e.message, null)
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val route = resolveRouteFromIntent(intent)
        if (!route.isNullOrBlank()) {
            pendingRoute = route
            platformChannel?.invokeMethod("onOpenRoute", route)
        }
    }

    private fun resolveRouteFromIntent(intent: Intent?): String? {
        if (intent == null) return null
        val extraRoute = intent.getStringExtra(WirdWidgetStore.EXTRA_ROUTE)
        if (!extraRoute.isNullOrBlank() && extraRoute.startsWith("/")) {
            return extraRoute
        }
        val data = intent.data
        if (data != null && data.scheme == "wird" && data.host == "open") {
            val path = data.path
            if (!path.isNullOrBlank() && path.startsWith("/")) {
                return when (path) {
                    "/quran", "/adhkar", "/qibla", "/tasbih", "/prayer-times", "/" -> path
                    else -> null
                }
            }
        }
        return null
    }

    private fun saveImageToGallery(fileName: String, bytes: ByteArray): Boolean {
        val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return try {
                val values = android.content.ContentValues().apply {
                    put(android.provider.MediaStore.Images.Media.DISPLAY_NAME, safeName)
                    put(android.provider.MediaStore.Images.Media.MIME_TYPE, "image/png")
                    put(android.provider.MediaStore.Images.Media.RELATIVE_PATH, "Pictures/Wird")
                    put(android.provider.MediaStore.Images.Media.IS_PENDING, 1)
                }
                val uri = contentResolver.insert(
                    android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                    values,
                ) ?: return false
                try {
                    contentResolver.openOutputStream(uri)?.use { out ->
                        out.write(bytes)
                        out.flush()
                    } ?: throw IllegalStateException("Cannot open gallery output stream")
                    values.clear()
                    values.put(android.provider.MediaStore.Images.Media.IS_PENDING, 0)
                    contentResolver.update(uri, values, null, null)
                    true
                } catch (e: Exception) {
                    contentResolver.delete(uri, null, null)
                    false
                }
            } catch (_: Exception) {
                false
            }
        }
        return try {
            val pictures = android.os.Environment.getExternalStoragePublicDirectory(
                android.os.Environment.DIRECTORY_PICTURES,
            )
            val dir = java.io.File(pictures, "Wird")
            if (!dir.exists()) {
                dir.mkdirs()
            }
            val file = java.io.File(dir, safeName)
            file.writeBytes(bytes)
            true
        } catch (_: Exception) {
            false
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

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == RecitationRecorderManager.REQ_RECORD_AUDIO) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == android.content.pm.PackageManager.PERMISSION_GRANTED
            pendingRecordPermResult?.success(granted)
            pendingRecordPermResult = null
        }
    }

    override fun onStop() {
        RecitationRecorderManager.releaseAll()
        ArabicTtsManager.stop()
        super.onStop()
    }

    override fun onDestroy() {
        compassHandler?.release()
        compassHandler = null
        compassChannel?.setStreamHandler(null)
        compassChannel = null
        compassControlChannel?.setMethodCallHandler(null)
        compassControlChannel = null
        stopPreview()
        RecitationRecorderManager.releaseAll()
        ArabicTtsManager.setOnCompleteCallback(null)
        ArabicTtsManager.shutdown()
        pendingSaveResult = null
        pendingSaveContent = null
        pendingPickResult = null
        pendingRecordPermResult = null
        super.onDestroy()
    }
}
