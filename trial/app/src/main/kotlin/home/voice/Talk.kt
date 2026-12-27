package io.github.schotjechrisman.aiohome.voice

import android.os.SystemClock
import android.util.Log
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/** The home screen shows STARTING by itself, until the voice listens. */
enum class TalkState { STARTING, LISTENING, THINKING, SPEAKING, OVER }

interface TalkListener {
    fun onState(state: TalkState)
    fun onHeard(text: String)

    /** The answer so far, when it has to be read instead of heard. */
    fun onAnswer(text: String)
    fun onAnswered(text: String)
    fun onFirstSound(milliseconds: Long)

    /** Nobody has said anything for a while. */
    fun onSilence()
}

/**
 * A conversation: listens, answers, and listens again until the person stays silent.
 * Somebody who speaks while it thinks or speaks interrupts it.
 */
class Talk(
    private val models: Models,
    private val loudspeaker: Loudspeaker,
    private val listener: TalkListener,
    private val isSoundOn: () -> Boolean,
) {
    private val thoughts = Executors.newSingleThreadExecutor { Thread(it, "thoughts") }
    private val voice = Executors.newSingleThreadExecutor { Thread(it, "voice") }
    private val mouth = Executors.newSingleThreadExecutor { Thread(it, "mouth") }

    /** An answer that belongs to an earlier turn is not wanted any more. */
    private val turn = AtomicInteger()

    /** What was said before a conversation ended is not answered after it. */
    private val conversation = AtomicInteger()

    @Volatile
    private var state = TalkState.OVER

    @Volatile
    private var isAnswering = false

    @Volatile
    private var microphone: Microphone? = null
    private var silentSince = 0L
    private var hearsSince = 0L

    fun start() {
        if (microphone != null) return
        models.loadAhead()
        thoughts.execute { models.thinking.startAfresh() }
        models.detector.forget()
        loudspeaker.prepare()
        silentSince = SystemClock.elapsedRealtime()
        hearsSince = 0L
        val current = conversation.get()
        microphone = Microphone { onSound(it, current) }
        show(TalkState.LISTENING, current)
    }

    fun stop() {
        synchronized(this) {
            show(TalkState.OVER, conversation.get())
            conversation.incrementAndGet()
            turn.incrementAndGet()
        }
        cancelThinking()
        microphone?.close()
        microphone = null
        loudspeaker.letGo()
    }

    /** A typed question gets a written answer. */
    fun ask(question: String) {
        models.loadAhead()
        val askedIn = conversation.get()
        thoughts.execute { answer(question, isAloud = false, askedIn, askedAt = SystemClock.elapsedRealtime()) }
    }

    private fun onSound(sound: FloatArray, current: Int) {
        val now = SystemClock.elapsedRealtime()
        val said = models.detector.listen(sound)
        if (models.detector.hearsSpeech) {
            if (hearsSince == 0L) hearsSince = now
            silentSince = now
            if (state != TalkState.LISTENING && now - hearsSince > SHORTEST_INTERRUPTION) interrupt(current)
        } else {
            hearsSince = 0L
        }
        if (said != null) {
            // Shows that it has heard the person, before it knows what was said.
            if (state == TalkState.LISTENING) show(TalkState.THINKING, current)
            val askedAt = now - (SpeechDetector.SECONDS_OF_SILENCE * 1000).toLong()
            thoughts.execute { respond(said, current, askedAt) }
        }
        if (state != TalkState.LISTENING) silentSince = now
        if (now - silentSince > LONGEST_SILENCE) {
            silentSince = now
            listener.onSilence()
        }
    }

    private fun interrupt(current: Int) {
        turn.incrementAndGet()
        cancelThinking()
        show(TalkState.LISTENING, current)
    }

    private fun cancelThinking() {
        // Asking for the model while it still loads would wait for it.
        if (isAnswering) models.thinking.cancel()
    }

    private fun respond(said: FloatArray, saidIn: Int, askedAt: Long) {
        if (conversation.get() != saidIn) return
        show(TalkState.THINKING, saidIn)
        val question = models.hearing.textOf(said)
        if (conversation.get() != saidIn) return
        if (!SpeechText.canBeSpoken(question)) return show(TalkState.LISTENING, saidIn)
        listener.onHeard(question)
        answer(question, isSoundOn(), saidIn, askedAt)
    }

    private fun answer(question: String, isAloud: Boolean, askedIn: Int, askedAt: Long) {
        val ownTurn = synchronized(this) {
            if (conversation.get() != askedIn) return
            turn.incrementAndGet()
        }
        val whole = StringBuilder()
        val unspoken = StringBuilder()
        var isFirst = true
        fun say(text: String) {
            for (part in SpeechText.partsOf(text)) {
                val isStart = isFirst
                isFirst = false
                // Making a sentence takes about as long as saying it, so the next one is made meanwhile.
                val sound = voice.submit<Sound?> { soundOf(part, ownTurn) }
                mouth.execute { speak(sound.get(), ownTurn, askedIn, if (isStart) askedAt else null) }
            }
        }
        show(TalkState.THINKING, askedIn)
        think(question, ownTurn) { bit ->
            if (turn.get() != ownTurn) return@think
            whole.append(bit)
            if (!isAloud) {
                listener.onAnswer(whole.toString())
                return@think
            }
            unspoken.append(bit)
            SpeechText.endOfFirstPart(unspoken.toString())?.let { end ->
                say(unspoken.substring(0, end).trim())
                unspoken.delete(0, end)
            }
        }
        if (turn.get() == ownTurn) say(unspoken.toString().trim())
        listener.onAnswered(whole.toString().trim())
        val lastWord = mouth.submit {}
        while (!lastWord.isDone && turn.get() == ownTurn) Thread.sleep(MOMENT)
        if (turn.get() == ownTurn) show(if (microphone != null) TalkState.LISTENING else TalkState.OVER, askedIn)
    }

    private fun think(question: String, ownTurn: Int, onText: (String) -> Unit) {
        val thinking = models.thinking
        isAnswering = true
        try {
            // It may have been interrupted while the model loaded.
            if (turn.get() == ownTurn) thinking.answer(question, onText)
        } finally {
            isAnswering = false
        }
    }

    private fun soundOf(text: String, ownTurn: Int): Sound? {
        val isUnwanted = { turn.get() != ownTurn }
        if (isUnwanted()) return null
        val sound = models.speech.of(text, isUnwanted)
        if (sound == null && !isUnwanted()) Log.w(TAG, "the voice finds no words for a sentence")
        return sound
    }

    private fun speak(sound: Sound?, ownTurn: Int, askedIn: Int, askedAt: Long?) {
        if (sound == null || turn.get() != ownTurn) return
        askedAt?.let { listener.onFirstSound(SystemClock.elapsedRealtime() - it) }
        show(TalkState.SPEAKING, askedIn)
        loudspeaker.play(sound) { turn.get() != ownTurn }
    }

    /** What belongs to a conversation that is over is not shown any more. */
    @Synchronized
    private fun show(new: TalkState, during: Int) {
        if (new == state || conversation.get() != during) return
        state = new
        listener.onState(new)
    }

    private companion object {
        const val TAG = "Talk"

        /** In milliseconds. */
        const val LONGEST_SILENCE = 8_000L
        const val SHORTEST_INTERRUPTION = 250L
        const val MOMENT = 20L
    }
}
