package io.github.schotjechrisman.aiohome.voice

import android.content.Context
import kotlin.concurrent.thread

/** The models, each loaded when it is first needed. */
class Models(private val context: Context) {
    val detector by lazy { SpeechDetector(context.assets) }
    val hearing by lazy { Hearing(context.assets) }
    val thinking by lazy { Thinking(context) }
    val speech by lazy { Speech(context.assets) }

    /** So they load while the person is still speaking. */
    fun loadAhead() {
        thread(name = "load hearing") { hearing }
        thread(name = "load thinking") { thinking }
        thread(name = "load speech") { speech }
    }
}
