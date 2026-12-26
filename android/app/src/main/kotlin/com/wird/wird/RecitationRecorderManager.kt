package com.wird.wird

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Self-contained native Android recitation self-check recorder and player.
 * Uses MediaRecorder (AAC/M4A 64kbps mono) with runtime RECORD_AUDIO permission,
 * atomic cleanup on cancel/error, and clean lifecycle release.
 */
object RecitationRecorderManager {
    private const val PREFS_NAME = "wird_recordings_meta"
    private const val KEY_ITEMS = "items_json"
    private const val DIR_NAME = "wird_recordings"
    private const val MAX_DURATION_MS = 180_000
    const val REQ_RECORD_AUDIO = 9201

    private var recorder: MediaRecorder? = null
    private var activeFile: File? = null
    private var activeStartMs: Long = 0L
    private var activeSurahId: Int = 1
    private var activeSurahNameAr: String = ""
    private var activeAyahNumber: Int = 1
    private var activePageNumber: Int = 1

    private var player: MediaPlayer? = null
    private var playingId: String? = null

    fun hasRecordPermission(context: Context): Boolean {
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED
    }

    fun requestRecordPermission(activity: Activity) {
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.RECORD_AUDIO),
            REQ_RECORD_AUDIO,
        )
    }

    private fun recordingsDir(context: Context): File {
        val dir = File(context.filesDir, DIR_NAME)
        if (!dir.exists()) {
            dir.mkdirs()
        }
        return dir
    }

    @Synchronized
    fun startRecording(
        context: Context,
        surahId: Int,
        surahNameAr: String,
        ayahNumber: Int,
        pageNumber: Int,
    ): Boolean {
        if (!hasRecordPermission(context)) {
            return false
        }
        stopPlayback()
        cancelRecording()

        return try {
            val id = "rec_${surahId}_${ayahNumber}_${System.currentTimeMillis()}"
            val outFile = File(recordingsDir(context), "$id.m4a")
            val mediaRecorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(context)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            mediaRecorder.apply {
                setAudioSource(MediaRecorder.AudioSource.MIC)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                setAudioSamplingRate(44100)
                setAudioChannels(1)
                setAudioEncodingBitRate(64000)
                setMaxDuration(MAX_DURATION_MS)
                setOutputFile(outFile.absolutePath)
                prepare()
                start()
            }
            recorder = mediaRecorder
            activeFile = outFile
            activeStartMs = System.currentTimeMillis()
            activeSurahId = surahId
            activeSurahNameAr = surahNameAr
            activeAyahNumber = ayahNumber
            activePageNumber = pageNumber
            true
        } catch (_: Exception) {
            cancelRecording()
            false
        }
    }

    @Synchronized
    fun stopRecording(context: Context): Map<String, Any>? {
        val current = recorder ?: return null
        val file = activeFile
        val startMs = activeStartMs
        val surahId = activeSurahId
        val surahNameAr = activeSurahNameAr
        val ayahNumber = activeAyahNumber
        val pageNumber = activePageNumber

        recorder = null
        activeFile = null
        activeStartMs = 0L

        return try {
            current.stop()
            current.reset()
            current.release()
            if (file == null || !file.exists() || file.length() < 128L) {
                file?.delete()
                return null
            }
            val durationMs = (System.currentTimeMillis() - startMs).coerceAtLeast(300L)
            val id = file.nameWithoutExtension
            val meta = JSONObject().apply {
                put("id", id)
                put("path", file.absolutePath)
                put("surahId", surahId)
                put("surahNameAr", surahNameAr)
                put("ayahNumber", ayahNumber)
                put("pageNumber", pageNumber)
                put("durationMs", durationMs)
                put("sizeBytes", file.length())
                put("createdAtMs", System.currentTimeMillis())
            }
            appendMetadata(context, meta)
            jsonToMap(meta)
        } catch (_: Exception) {
            try {
                current.reset()
                current.release()
            } catch (_: Exception) {
                // Ignore double release errors.
            }
            file?.delete()
            null
        }
    }

    @Synchronized
    fun cancelRecording() {
        val current = recorder
        val file = activeFile
        recorder = null
        activeFile = null
        activeStartMs = 0L
        if (current != null) {
            try {
                current.stop()
            } catch (_: Exception) {
                // May throw if stopped immediately after start.
            }
            try {
                current.reset()
                current.release()
            } catch (_: Exception) {
                // Safe cleanup.
            }
        }
        try {
            file?.delete()
        } catch (_: Exception) {
            // Safe cleanup.
        }
    }

    @Synchronized
    fun playRecording(
        context: Context,
        id: String,
        onCompleted: () -> Unit,
    ): Boolean {
        if (recorder != null) {
            return false
        }
        stopPlayback()
        val entry = findMetadata(context, id) ?: return false
        val path = entry.optString("path", "")
        val file = File(path)
        if (!file.exists() || !file.isFile) {
            deleteRecording(context, id)
            return false
        }
        return try {
            val mp = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build(),
                )
                setDataSource(file.absolutePath)
                setOnCompletionListener { finished ->
                    releasePlayerIfMatches(finished)
                    onCompleted()
                }
                setOnErrorListener { failed, _, _ ->
                    releasePlayerIfMatches(failed)
                    onCompleted()
                    true
                }
                prepare()
                start()
            }
            player = mp
            playingId = id
            true
        } catch (_: Exception) {
            stopPlayback()
            false
        }
    }

    @Synchronized
    private fun releasePlayerIfMatches(target: MediaPlayer) {
        try {
            target.release()
        } catch (_: Exception) {
            // Safe cleanup.
        }
        if (player === target) {
            player = null
            playingId = null
        }
    }

    @Synchronized
    fun stopPlayback() {
        val current = player
        player = null
        playingId = null
        if (current != null) {
            try {
                if (current.isPlaying) {
                    current.stop()
                }
                current.release()
            } catch (_: Exception) {
                // Safe cleanup.
            }
        }
    }

    @Synchronized
    fun listRecordings(context: Context): List<Map<String, Any>> {
        val arr = readMetadataArray(context)
        val cleaned = JSONArray()
        val result = ArrayList<Map<String, Any>>()
        var mutated = false
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val path = obj.optString("path", "")
            val file = File(path)
            if (file.exists() && file.isFile) {
                cleaned.put(obj)
                result.add(jsonToMap(obj))
            } else {
                mutated = true
            }
        }
        if (mutated) {
            writeMetadataArray(context, cleaned)
        }
        result.sortByDescending { (it["createdAtMs"] as? Number)?.toLong() ?: 0L }
        return result
    }

    @Synchronized
    fun deleteRecording(context: Context, id: String): Boolean {
        if (playingId == id) {
            stopPlayback()
        }
        val arr = readMetadataArray(context)
        val next = JSONArray()
        var removed = false
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            if (obj.optString("id") == id) {
                val path = obj.optString("path", "")
                if (path.isNotBlank()) {
                    try {
                        File(path).delete()
                    } catch (_: Exception) {
                        // Safe cleanup.
                    }
                }
                removed = true
            } else {
                next.put(obj)
            }
        }
        if (removed) {
            writeMetadataArray(context, next)
        }
        return removed
    }

    @Synchronized
    fun clearAllRecordings(context: Context): Boolean {
        stopPlayback()
        cancelRecording()
        val dir = recordingsDir(context)
        dir.listFiles()?.forEach { file ->
            try {
                file.delete()
            } catch (_: Exception) {
                // Safe cleanup.
            }
        }
        writeMetadataArray(context, JSONArray())
        return true
    }

    @Synchronized
    fun releaseAll() {
        stopPlayback()
        cancelRecording()
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private fun readMetadataArray(context: Context): JSONArray {
        val raw = prefs(context).getString(KEY_ITEMS, null) ?: return JSONArray()
        return try {
            JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }
    }

    private fun writeMetadataArray(context: Context, arr: JSONArray) {
        prefs(context).edit().putString(KEY_ITEMS, arr.toString()).apply()
    }

    private fun appendMetadata(context: Context, item: JSONObject) {
        val arr = readMetadataArray(context)
        arr.put(item)
        writeMetadataArray(context, arr)
    }

    private fun findMetadata(context: Context, id: String): JSONObject? {
        val arr = readMetadataArray(context)
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            if (obj.optString("id") == id) {
                return obj
            }
        }
        return null
    }

    private fun jsonToMap(obj: JSONObject): Map<String, Any> {
        return mapOf(
            "id" to obj.optString("id"),
            "path" to obj.optString("path"),
            "surahId" to obj.optInt("surahId", 1),
            "surahNameAr" to obj.optString("surahNameAr"),
            "ayahNumber" to obj.optInt("ayahNumber", 1),
            "pageNumber" to obj.optInt("pageNumber", 1),
            "durationMs" to obj.optLong("durationMs", 0L),
            "sizeBytes" to obj.optLong("sizeBytes", 0L),
            "createdAtMs" to obj.optLong("createdAtMs", 0L),
        )
    }
}
