package io.github.schotjechrisman.aiohome.voice

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger

/** The home screen's side of the voice, which lives in another process. */
class VoiceLink(
    private val context: Context,
    private val onEvent: (VoiceEvent, Bundle) -> Unit,
    private val onLost: () -> Unit,
) {
    private val handler = Handler(Looper.getMainLooper()) { message ->
        val event = VoiceEvent.entries[message.what]
        // The voice did not know yet that something else was asked of it.
        val isTooLate = event in OF_A_CONVERSATION && message.arg1 != newest
        if (!isTooLate) onEvent(event, message.data)
        true
    }
    private val events = Messenger(handler)
    private val waiting = mutableListOf<Message>()
    private var voice: Messenger? = null
    private var isBound = false

    /** Counts the commands. The voice says with every event which one it obeyed last. */
    private var newest = 0

    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName, binder: IBinder) {
            val connected = Messenger(binder)
            voice = connected
            waiting.forEach(connected::send)
            waiting.clear()
        }

        override fun onServiceDisconnected(name: ComponentName) {
            letGo()
            onLost()
        }
    }

    fun send(command: VoiceCommand, value: String = "") {
        val message = Message.obtain(null, command.ordinal, ++newest, 0).apply {
            data = Bundle().apply { putString(VoiceService.VALUE, value) }
            replyTo = events
        }
        if (!isBound) isBound = context.bindService(Intent(context, VoiceService::class.java), connection, Context.BIND_AUTO_CREATE)
        voice?.send(message) ?: waiting.add(message)
    }

    /** Ends the other process, and with it the memory it holds. */
    fun letGo() {
        if (isBound) context.unbindService(connection)
        isBound = false
        voice = null
        waiting.clear()
    }

    private companion object {
        val OF_A_CONVERSATION = setOf(VoiceEvent.STATE, VoiceEvent.HEARD, VoiceEvent.ANSWER)
    }
}
