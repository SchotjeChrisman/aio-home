package io.github.schotjechrisman.aiohome.voice

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import kotlin.concurrent.thread

/** Gives every bit of sound to [onSound] until it is closed. The screen has asked for permission before. */
@SuppressLint("MissingPermission")
class Microphone(private val onSound: (FloatArray) -> Unit) : AutoCloseable {
    private val recorder = AudioRecord.Builder()
        // This source leaves out what the phone itself plays, as far as the phone can.
        .setAudioSource(MediaRecorder.AudioSource.VOICE_COMMUNICATION)
        .setAudioFormat(
            AudioFormat.Builder()
                .setEncoding(AudioFormat.ENCODING_PCM_FLOAT)
                .setSampleRate(SAMPLE_RATE)
                .setChannelMask(AudioFormat.CHANNEL_IN_MONO)
                .build(),
        )
        .setBufferSizeInBytes(BUFFER_SECONDS * SAMPLE_RATE * Float.SIZE_BYTES)
        .build()
    private val echoCanceler: AcousticEchoCanceler? =
        if (AcousticEchoCanceler.isAvailable()) AcousticEchoCanceler.create(recorder.audioSessionId) else null

    @Volatile
    private var isOpen = true
    private val listener: Thread

    val filtersEcho: Boolean get() = echoCanceler?.enabled == true

    init {
        echoCanceler?.enabled = true
        recorder.startRecording()
        listener = thread(name = "microphone", priority = Thread.MAX_PRIORITY) { listen() }
    }

    override fun close() {
        isOpen = false
        // The listener itself may be the one that ends the conversation.
        if (Thread.currentThread() != listener) listener.join()
    }

    private fun listen() {
        val sound = FloatArray(SAMPLES_A_READ)
        try {
            while (isOpen) {
                val count = recorder.read(sound, 0, sound.size, AudioRecord.READ_BLOCKING)
                check(count >= 0) { "the microphone stopped with error $count" }
                if (count == sound.size) onSound(sound.copyOf())
            }
        } finally {
            echoCanceler?.release()
            recorder.release()
        }
    }

    companion object {
        const val SAMPLE_RATE = 16_000

        /** What the speech detector wants at once: 32 milliseconds. */
        const val SAMPLES_A_READ = 512
        private const val BUFFER_SECONDS = 2
    }
}
