package io.github.schotjechrisman.aiohome.voice

import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import kotlin.math.min
import kotlin.math.sqrt

/** Plays sounds, and tells how far the mouth is open meanwhile. */
class Loudspeaker(private val audio: AudioManager, private val onMouthMoved: (Float) -> Unit) {
    var route = Route.MEDIA

    /** Of the loudest that the chosen route can be. */
    val volumePercentage: Int
        get() = 100 * audio.getStreamVolume(route.stream) / audio.getStreamMaxVolume(route.stream)

    /** Returns when the sound is over or [isUnwanted] says so. */
    fun play(sound: Sound, isUnwanted: () -> Boolean) {
        val track = trackFor(sound)
        try {
            track.play()
            val step = sound.sampleRate / MOUTH_MOVES_A_SECOND
            var place = 0
            while (place < sound.samples.size && !isUnwanted()) {
                val count = min(step, sound.samples.size - place)
                onMouthMoved(openingOf(sound.samples, place, count))
                val written = track.write(sound.samples, place, count, AudioTrack.WRITE_BLOCKING)
                check(written >= 0) { "the speaker stopped with error $written" }
                place += written
            }
            if (isUnwanted()) track.pause() else waitForTheLastBit(track, place, isUnwanted)
        } finally {
            onMouthMoved(0f)
            track.release()
        }
    }

    /** Calls go to the ear unless told otherwise. */
    fun prepare() {
        if (route == Route.MEDIA) return
        audio.mode = AudioManager.MODE_IN_COMMUNICATION
        val isWorn = audio.availableCommunicationDevices.any { it.type in WORN }
        if (isWorn) return
        audio.availableCommunicationDevices.firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
            ?.let(audio::setCommunicationDevice)
    }

    fun letGo() {
        audio.clearCommunicationDevice()
        audio.mode = AudioManager.MODE_NORMAL
    }

    private fun trackFor(sound: Sound): AudioTrack {
        val format = AudioFormat.Builder()
            .setEncoding(AudioFormat.ENCODING_PCM_FLOAT)
            .setSampleRate(sound.sampleRate)
            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
            .build()
        val smallest = AudioTrack.getMinBufferSize(sound.sampleRate, format.channelMask, format.encoding)
        return AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(route.usage)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            .setAudioFormat(format)
            .setBufferSizeInBytes(smallest)
            .build()
    }

    private fun waitForTheLastBit(track: AudioTrack, samples: Int, isUnwanted: () -> Boolean) {
        track.stop()
        val latest = System.nanoTime() + LONGEST_LAST_BIT_NANOSECONDS
        while (track.playbackHeadPosition < samples && !isUnwanted() && System.nanoTime() < latest) Thread.sleep(10)
    }

    private fun openingOf(samples: FloatArray, start: Int, count: Int): Float {
        var power = 0f
        for (index in start until start + count) power += samples[index] * samples[index]
        return min(sqrt(power / count) * MOUTH_WIDTH, 1f)
    }

    private companion object {
        const val MOUTH_MOVES_A_SECOND = 30
        const val MOUTH_WIDTH = 5f
        const val LONGEST_LAST_BIT_NANOSECONDS = 1_000_000_000L
        val WORN = setOf(
            AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
            AudioDeviceInfo.TYPE_BLE_HEADSET,
            AudioDeviceInfo.TYPE_WIRED_HEADSET,
            AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
            AudioDeviceInfo.TYPE_USB_HEADSET,
        )
    }
}
