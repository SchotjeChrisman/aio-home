package io.github.schotjechrisman.aiohome.voice

import android.content.res.AssetManager
import com.k2fsa.sherpa.onnx.OfflineModelConfig
import com.k2fsa.sherpa.onnx.OfflineRecognizer
import com.k2fsa.sherpa.onnx.OfflineRecognizerConfig
import com.k2fsa.sherpa.onnx.OfflineTransducerModelConfig
import com.k2fsa.sherpa.onnx.SileroVadModelConfig
import com.k2fsa.sherpa.onnx.Vad
import com.k2fsa.sherpa.onnx.VadModelConfig

/** Writes down what was said, in Dutch or English, with Parakeet v3. */
class Hearing(assets: AssetManager) : AutoCloseable {
    private val recognizer = OfflineRecognizer(
        assets,
        OfflineRecognizerConfig(
            modelConfig = OfflineModelConfig(
                transducer = OfflineTransducerModelConfig(
                    encoder = "hearing/encoder.int8.onnx",
                    decoder = "hearing/decoder.int8.onnx",
                    joiner = "hearing/joiner.int8.onnx",
                ),
                tokens = "hearing/tokens.txt",
                modelType = "nemo_transducer",
                numThreads = THREADS,
            ),
        ),
    )

    fun textOf(samples: FloatArray, sampleRate: Int = Microphone.SAMPLE_RATE): String {
        val stream = recognizer.createStream()
        try {
            stream.acceptWaveform(samples, sampleRate)
            recognizer.decode(stream)
            return recognizer.getResult(stream).text.trim()
        } finally {
            stream.release()
        }
    }

    override fun close() = recognizer.release()

    private companion object {
        const val THREADS = 4
    }
}

/** Tells when somebody starts and stops speaking. */
class SpeechDetector(assets: AssetManager) : AutoCloseable {
    private val detector = Vad(
        assets,
        VadModelConfig(
            sileroVadModelConfig = SileroVadModelConfig(
                model = "hearing/silero_vad.int8.onnx",
                minSilenceDuration = SECONDS_OF_SILENCE,
                maxSpeechDuration = LONGEST_SECONDS,
                windowSize = Microphone.SAMPLES_A_READ,
            ),
            sampleRate = Microphone.SAMPLE_RATE,
        ),
    )

    val hearsSpeech: Boolean get() = detector.isSpeechDetected()

    /** Returns what was said once it is over. */
    fun listen(samples: FloatArray): FloatArray? {
        detector.acceptWaveform(samples)
        if (detector.empty()) return null
        val said = detector.front().samples
        detector.pop()
        return said
    }

    fun forget() {
        detector.reset()
        detector.clear()
    }

    override fun close() = detector.release()

    companion object {
        /** A pause in a sentence is shorter than this. */
        const val SECONDS_OF_SILENCE = 0.7f
        private const val LONGEST_SECONDS = 20f
    }
}
