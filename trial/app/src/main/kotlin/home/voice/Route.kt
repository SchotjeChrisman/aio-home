package io.github.schotjechrisman.aiohome.voice

import android.media.AudioAttributes
import android.media.AudioManager

/** The way the voice takes to the speaker. Android may only filter calls out of the microphone. */
enum class Route(val usage: Int, val stream: Int) {
    MEDIA(AudioAttributes.USAGE_MEDIA, AudioManager.STREAM_MUSIC),
    CALL(AudioAttributes.USAGE_VOICE_COMMUNICATION, AudioManager.STREAM_VOICE_CALL),
}
