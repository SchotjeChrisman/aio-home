package io.github.schotjechrisman.aiohome.voice

import android.content.res.AssetManager
import com.k2fsa.sherpa.onnx.GenerationConfig
import com.k2fsa.sherpa.onnx.OfflineTts
import com.k2fsa.sherpa.onnx.OfflineTtsConfig
import com.k2fsa.sherpa.onnx.OfflineTtsModelConfig
import com.k2fsa.sherpa.onnx.OfflineTtsSupertonicModelConfig

class Sound(val samples: FloatArray, val sampleRate: Int) {
    val seconds: Float get() = samples.size.toFloat() / sampleRate
}

/** Makes the tiger's voice, the same one as on the desktop. */
class Speech(assets: AssetManager) : AutoCloseable {
    private val maker = OfflineTts(
        assets,
        OfflineTtsConfig(
            model = OfflineTtsModelConfig(
                supertonic = OfflineTtsSupertonicModelConfig(
                    durationPredictor = "speech/duration_predictor.int8.onnx",
                    textEncoder = "speech/text_encoder.int8.onnx",
                    vectorEstimator = "speech/vector_estimator.int8.onnx",
                    vocoder = "speech/vocoder.int8.onnx",
                    ttsJson = "speech/tts.json",
                    unicodeIndexer = "speech/unicode_indexer.bin",
                    voiceStyle = "speech/voice.bin",
                ),
                numThreads = THREADS,
            ),
        ),
    )

    fun of(text: String): Sound {
        val audio = maker.generateWithConfig(
            text,
            GenerationConfig(
                sid = SPEAKER,
                speed = SPEED,
                numSteps = STEPS,
                extra = mapOf("lang" to SpeechText.languageOf(text)),
            ),
        )
        // Slower playback makes a voice lower.
        return Sound(audio.samples, (audio.sampleRate * LOWER).toInt())
    }

    override fun close() = maker.release()

    private companion object {
        const val THREADS = 4
        const val SPEAKER = 6
        const val SPEED = 0.96f
        const val LOWER = 0.92f

        /** The desktop takes 8, but there it matters less how long it takes. */
        const val STEPS = 5
    }
}
