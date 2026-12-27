package io.github.schotjechrisman.aiohome.voice

import java.nio.ByteBuffer
import java.nio.ByteOrder

/** What the models need to know about a voice, made once from a recording of it. */
class VoiceExample(file: ByteArray) {
    /** For the language model: how the voice speaks. */
    val style: FloatArray

    /** For the decoder: the sounds of the recording, whose voice it is, and what it sounds like. */
    val sounds: LongArray
    val speaker: FloatArray
    val features: FloatArray

    init {
        val content = ByteBuffer.wrap(file).order(ByteOrder.LITTLE_ENDIAN)
        val styleLength = content.long.toInt()
        val soundCount = content.long.toInt()
        style = FloatArray(styleLength * SoundFinder.WIDTH) { content.float }
        sounds = LongArray(soundCount) { content.long }
        speaker = FloatArray(SPEAKER_SIZE) { content.float }
        features = FloatArray(soundCount * FEATURES_PER_SOUND * FEATURE_SIZE) { content.float }
        check(!content.hasRemaining()) { "this is not a voice file" }
    }

    companion object {
        const val SPEAKER_SIZE = 192
        const val FEATURE_SIZE = 80
        private const val FEATURES_PER_SOUND = 2
    }
}
