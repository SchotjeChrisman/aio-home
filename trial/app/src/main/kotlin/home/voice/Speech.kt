package io.github.schotjechrisman.aiohome.voice

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import java.io.File

class Sound(val samples: FloatArray, val sampleRate: Int) {
    val seconds: Float get() = samples.size.toFloat() / sampleRate
}

/**
 * Makes the tiger's voice, the same one as on the desktop, with Chatterbox. It takes two stages:
 * a language model picks the sounds, and a decoder turns those into audio.
 */
class Speech(folder: File, private val letters: Letters, private val example: VoiceExample) : AutoCloseable {
    private val environment = OrtEnvironment.getEnvironment().apply { setTelemetry(false) }
    private val finder: SoundFinder
    private val decoder: OrtSession

    init {
        OrtSession.SessionOptions().use { options ->
            options.setIntraOpNumThreads(THREADS)
            finder = SoundFinder(environment, options, folder, example)
            decoder = environment.createSession(folder.resolve("conditional_decoder_q4.onnx").path, options)
        }
    }

    /** Null when the voice finds no words for the text, or when [isUnwanted] says so meanwhile. */
    fun of(text: String, isUnwanted: () -> Boolean = { false }): Sound? {
        val sounds = finder.soundsOf(letters.numbersOf(text, SpeechText.languageOf(text)), isUnwanted) ?: return null
        return Sound(decode(sounds), SAMPLE_RATE)
    }

    override fun close() {
        finder.close()
        decoder.close()
    }

    private fun decode(sounds: List<Long>): FloatArray {
        val all = example.sounds + sounds + List(SILENT_SOUNDS) { SILENCE }
        val featureCount = (example.features.size / VoiceExample.FEATURE_SIZE).toLong()
        return environment.rowOf(all).use { tokens ->
            environment.tensorOf(example.speaker, 1, VoiceExample.SPEAKER_SIZE.toLong()).use { speaker ->
                environment.tensorOf(example.features, 1, featureCount, VoiceExample.FEATURE_SIZE.toLong()).use { features ->
                    decoder.run(mapOf("speech_tokens" to tokens, "speaker_embeddings" to speaker, "speaker_features" to features))
                        .use { (it.get(0) as OnnxTensor).floatBuffer.toArray() }
                }
            }
        }
    }

    private companion object {
        const val THREADS = 4
        const val SAMPLE_RATE = 24_000
        const val SILENCE = 4299L
        const val SILENT_SOUNDS = 3
    }
}
