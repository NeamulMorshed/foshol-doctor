package dev.fasoldoctor.fd_platform

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.UUID

// The dev and staging stand-in for TTS-placeholder audio (phase-1b decision P1b-7).
// A speak call completes when its utterance ends, so screens can play lines in order.
// Everything here runs on the main thread; engine callbacks are posted back to it.
internal class Speech(private val context: Context) {
    private enum class State { OFF, STARTING, READY, FAILED }

    private val main = Handler(Looper.getMainLooper())
    private val pending = HashMap<String, MethodChannel.Result>()
    private val queued = ArrayList<(Boolean) -> Unit>()
    private var engine: TextToSpeech? = null
    private var state = State.OFF

    private val listener = object : UtteranceProgressListener() {
        override fun onStart(utteranceId: String) {}

        override fun onDone(utteranceId: String) {
            finish(utteranceId, true)
        }

        @Deprecated("Deprecated in Java")
        override fun onError(utteranceId: String) {
            finish(utteranceId, false)
        }

        // A newer line flushed this one, or the screen stopped it: it counts as heard.
        override fun onStop(utteranceId: String, interrupted: Boolean) {
            finish(utteranceId, true)
        }
    }

    fun speak(text: String, language: String, result: MethodChannel.Result) {
        whenReady { ready -> if (ready) say(text, language, result) else result.success(false) }
    }

    fun stop() {
        engine?.stop()
        val results = pending.values.toList()
        pending.clear()
        results.forEach { it.success(true) }
    }

    fun shutdown() {
        stop()
        engine?.shutdown()
        engine = null
        state = State.OFF
    }

    private fun whenReady(action: (Boolean) -> Unit) {
        when (state) {
            State.READY -> action(true)
            State.FAILED -> action(false)
            State.STARTING -> queued.add(action)
            State.OFF -> {
                state = State.STARTING
                queued.add(action)
                engine = TextToSpeech(context) { status ->
                    main.post {
                        state = if (status == TextToSpeech.SUCCESS) State.READY else State.FAILED
                        if (state == State.READY) engine?.setOnUtteranceProgressListener(listener)
                        val actions = ArrayList(queued)
                        queued.clear()
                        actions.forEach { it(state == State.READY) }
                    }
                }
            }
        }
    }

    private fun say(text: String, language: String, result: MethodChannel.Result) {
        val tts = engine ?: return result.success(false)
        val locale = Locale.forLanguageTag(language)
        if (tts.isLanguageAvailable(locale) < TextToSpeech.LANG_AVAILABLE) {
            return result.success(false)
        }
        tts.language = locale
        val id = UUID.randomUUID().toString()
        pending[id] = result
        if (tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, id) != TextToSpeech.SUCCESS) {
            pending.remove(id)?.success(false)
        }
    }

    private fun finish(id: String, spoke: Boolean) {
        main.post { pending.remove(id)?.success(spoke) }
    }
}
