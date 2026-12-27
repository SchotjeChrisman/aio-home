package io.github.schotjechrisman.aiohome.voice

import android.app.Service
import android.content.Intent
import android.media.AudioManager
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import java.util.concurrent.Executors
import kotlin.system.exitProcess

/** What the home screen asks of the voice. */
enum class VoiceCommand { START, STOP, ASK, USE_ROUTE, MEASURE }

/** What the voice tells the home screen. */
enum class VoiceEvent { STATE, HEARD, ANSWER, ANSWERED, MOUTH, FIRST_SOUND, IS_THINKING, MEASURED, MEASURED_ALL }

/** Hears, thinks and speaks in a process of its own. That ends with the service, which frees all its memory. */
class VoiceService : Service(), TalkListener {
    private val work = Executors.newSingleThreadExecutor { Thread(it, "voice commands") }
    private val audio by lazy { getSystemService(AudioManager::class.java) }
    private val models by lazy { Models(this) }
    private val loudspeaker by lazy { Loudspeaker(audio) { send(VoiceEvent.MOUTH) { putFloat(VALUE, it) } } }
    private val talk by lazy { Talk(models, loudspeaker, this, ::isSoundOn) }

    @Volatile
    private var home: Messenger? = null

    private val commands = Messenger(
        Handler(Looper.getMainLooper()) { message ->
            message.replyTo?.let { home = it }
            val value = message.data.getString(VALUE).orEmpty()
            work.execute { obey(VoiceCommand.entries[message.what], value) }
            true
        },
    )

    override fun onBind(intent: Intent): IBinder = commands.binder

    override fun onDestroy() {
        super.onDestroy()
        exitProcess(0)
    }

    override fun onState(state: TalkState) = send(VoiceEvent.STATE) { putString(VALUE, state.name) }
    override fun onHeard(text: String) = send(VoiceEvent.HEARD) { putString(VALUE, text) }
    override fun onAnswer(text: String) = send(VoiceEvent.ANSWER) { putString(VALUE, text) }
    override fun onAnswered(text: String) = send(VoiceEvent.ANSWERED) { putString(VALUE, text) }
    override fun onFirstSound(milliseconds: Long) = send(VoiceEvent.FIRST_SOUND) { putLong(VALUE, milliseconds) }

    private fun obey(command: VoiceCommand, value: String) = when (command) {
        VoiceCommand.START -> talk.start()
        VoiceCommand.STOP -> talk.stop()
        VoiceCommand.ASK -> talk.ask(value)
        VoiceCommand.USE_ROUTE -> loudspeaker.route = Route.valueOf(value)
        VoiceCommand.MEASURE -> measure()
    }

    private fun measure() {
        talk.stop()
        Measurement(
            models,
            loudspeaker,
            onThinking = { send(VoiceEvent.IS_THINKING) { putBoolean(VALUE, it) } },
            report = { send(VoiceEvent.MEASURED) { putString(VALUE, it) } },
        ).run()
        send(VoiceEvent.MEASURED_ALL) {}
    }

    /** Chris's rule: aloud only when the media volume is up and the ringer is on. */
    private fun isSoundOn(): Boolean =
        audio.getStreamVolume(AudioManager.STREAM_MUSIC) > 0 && audio.ringerMode == AudioManager.RINGER_MODE_NORMAL

    private fun send(event: VoiceEvent, fill: Bundle.() -> Unit) {
        home?.send(Message.obtain(null, event.ordinal).apply { data = Bundle().apply(fill) })
    }

    companion object {
        const val VALUE = "value"
    }
}
