package com.wird.wird

import android.content.Context
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale
import java.util.UUID

/**
 * Lightweight zero-dependency Arabic Text-To-Speech helper backed by Android's
 * system [TextToSpeech] engine. Safely reports unavailability when no Arabic
 * voice pack is installed so the Flutter UI never crashes or hangs.
 */
object ArabicTtsManager {
    private var tts: TextToSpeech? = null
    private var initialized: Boolean = false
    private var arabicAvailable: Boolean = false
    private var pendingInitCallbacks: MutableList<(Boolean) -> Unit> = mutableListOf()
    private var onCompleteCallback: ((String?) -> Unit)? = null

    fun setOnCompleteCallback(callback: ((String?) -> Unit)?) {
        onCompleteCallback = callback
    }

    fun checkArabicAvailability(context: Context, callback: (Boolean) -> Unit) {
        if (initialized && tts != null) {
            callback(arabicAvailable)
            return
        }
        ensureInit(context, callback)
    }

    fun speak(
        context: Context,
        text: String,
        rate: Float = 0.9f,
        callback: (Boolean) -> Unit,
    ) {
        val clean = text.trim()
        if (clean.isEmpty()) {
            callback(false)
            return
        }
        ensureInit(context) { available ->
            if (!available || tts == null) {
                callback(false)
                return@ensureInit
            }
            try {
                val engine = tts ?: run {
                    callback(false)
                    return@ensureInit
                }
                engine.setSpeechRate(rate.coerceIn(0.6f, 1.4f))
                engine.setPitch(1.0f)
                val utteranceId = UUID.randomUUID().toString()
                val result = engine.speak(
                    clean,
                    TextToSpeech.QUEUE_FLUSH,
                    null,
                    utteranceId,
                )
                callback(result == TextToSpeech.SUCCESS)
            } catch (_: Exception) {
                callback(false)
            }
        }
    }

    fun stop() {
        try {
            tts?.stop()
        } catch (_: Exception) {
            // Safe cleanup if engine was already detached.
        }
    }

    fun shutdown() {
        try {
            tts?.stop()
            tts?.shutdown()
        } catch (_: Exception) {
            // Ignore shutdown errors on older vendor TTS engines.
        } finally {
            tts = null
            initialized = false
            arabicAvailable = false
            val callbacks = pendingInitCallbacks.toList()
            pendingInitCallbacks.clear()
            for (cb in callbacks) {
                cb(false)
            }
        }
    }

    private fun ensureInit(context: Context, callback: (Boolean) -> Unit) {
        if (initialized && tts != null) {
            callback(arabicAvailable)
            return
        }
        pendingInitCallbacks.add(callback)
        if (tts != null) {
            return
        }
        try {
            tts = TextToSpeech(context.applicationContext) { status ->
                var ready = false
                if (status == TextToSpeech.SUCCESS) {
                    val engine = tts
                    if (engine != null) {
                        val arabicLocale = Locale("ar")
                        val langResult = engine.isLanguageAvailable(arabicLocale)
                        if (langResult >= TextToSpeech.LANG_AVAILABLE) {
                            val setRes = engine.setLanguage(arabicLocale)
                            ready = setRes != TextToSpeech.LANG_MISSING_DATA &&
                                setRes != TextToSpeech.LANG_NOT_SUPPORTED
                        }
                        if (ready) {
                            engine.setOnUtteranceProgressListener(
                                object : UtteranceProgressListener() {
                                    override fun onStart(utteranceId: String?) = Unit

                                    override fun onDone(utteranceId: String?) {
                                        onCompleteCallback?.invoke(utteranceId)
                                    }

                                    @Deprecated("Deprecated in API 21")
                                    override fun onError(utteranceId: String?) {
                                        onCompleteCallback?.invoke(utteranceId)
                                    }

                                    override fun onError(utteranceId: String?, errorCode: Int) {
                                        onCompleteCallback?.invoke(utteranceId)
                                    }
                                },
                            )
                        }
                    }
                }
                initialized = true
                arabicAvailable = ready
                val callbacks = pendingInitCallbacks.toList()
                pendingInitCallbacks.clear()
                for (cb in callbacks) {
                    cb(ready)
                }
            }
        } catch (_: Exception) {
            initialized = false
            arabicAvailable = false
            tts = null
            val callbacks = pendingInitCallbacks.toList()
            pendingInitCallbacks.clear()
            for (cb in callbacks) {
                cb(false)
            }
        }
    }
}
