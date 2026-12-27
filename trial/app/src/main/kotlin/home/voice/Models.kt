package io.github.schotjechrisman.aiohome.voice

import android.content.Context
import kotlin.concurrent.thread

/** The models, each loaded when it is first needed. */
class Models(private val context: Context) {
    val detector by lazy { SpeechDetector(context.assets) }
    val hearing by lazy { Hearing(context.assets) }
    val thinking by lazy { Thinking(context) }
    val speech by lazy { loadSpeech() }

    /** So they load while the person is still speaking. */
    fun loadAhead() {
        thread(name = "load hearing") { hearing }
        thread(name = "load thinking") { thinking }
        thread(name = "load speech") { speech }
    }

    private fun loadSpeech(): Speech {
        val files = SPEECH_MODELS.map { context.fileOfAsset("speech/$it") }
        fun linesOf(name: String) = context.assets.open("speech/$name").bufferedReader().use { it.readLines() }
        return Speech(
            folder = files.first().parentFile!!,
            letters = Letters(linesOf("groups.txt"), linesOf("joins.txt")),
            example = VoiceExample(context.assets.open("speech/tiger.voice").use { it.readBytes() }),
        )
    }

    private companion object {
        val SPEECH_MODELS = listOf("embed_tokens", "language_model_q4", "conditional_decoder_q4")
            .flatMap { listOf("$it.onnx", "$it.onnx_data") }
    }
}
