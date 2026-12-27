package io.github.schotjechrisman.aiohome.voice

import android.os.SystemClock
import android.util.Log
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

enum class TalkState { LISTENING, THINKING, SPEAKING, OVER }

interface TalkListener {
    fun onState(state: TalkState)
    fun onHeard(text: String)

    /** The answer so far, when it has to be read instead of heard. */
    fun onAnswer(text: String)
    fun onAnswered(text: String)
    fun onFirstSound(milliseconds: Long)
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

    /** Sentences that wait for an answer, the first time also for the models to load. */
    private val unanswered = AtomicInteger()

    @Volatile
    private var state = TalkState.OVER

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
        show(TalkState.LISTENING)
        microphone = Microphone(::onSound)
    }

    fun stop() {
        conversation.incrementAndGet()
        interrupt()
        microphone?.close()
        microphone = null
        loudspeaker.letGo()
        show(TalkState.OVER)
    }

    /** A typed question gets a written answer. */
    fun ask(question: String) {
        models.loadAhead()
        thoughts.execute { answer(question, isAloud = false, askedAt = SystemClock.elapsedRealtime()) }
    }

    private fun onSound(sound: FloatArray) {
        val now = SystemClock.elapsedRealtime()
        val said = models.detector.listen(sound)
        if (models.detector.hearsSpeech) {
            if (hearsSince == 0L) hearsSince = now
            silentSince = now
            if (state != TalkState.LISTENING && now - hearsSince > SHORTEST_INTERRUPTION) interrupt()
        } else {
            hearsSince = 0L
        }
        if (said != null) {
            val askedAt = now - (SpeechDetector.SECONDS_OF_SILENCE * 1000).toLong()
            val saidIn = conversation.get()
            unanswered.incrementAndGet()
            thoughts.execute {
                respond(said, saidIn, askedAt)
                unanswered.decrementAndGet()
            }
        }
        if (state != TalkState.LISTENING || unanswered.get() > 0) silentSince = now
        if (now - silentSince > LONGEST_SILENCE) stop()
    }

    private fun interrupt() {
        turn.incrementAndGet()
        if (state == TalkState.THINKING || state == TalkState.SPEAKING) models.thinking.cancel()
    }

    private fun respond(said: FloatArray, saidIn: Int, askedAt: Long) {
        val question = models.hearing.textOf(said)
        if (conversation.get() != saidIn || !SpeechText.canBeSpoken(question)) return
        listener.onHeard(question)
        answer(question, isSoundOn(), askedAt)
    }

    private fun answer(question: String, isAloud: Boolean, askedAt: Long) {
        val ownTurn = turn.incrementAndGet()
        val whole = StringBuilder()
        val unspoken = StringBuilder()
        var isFirst = true
        fun say(text: String) {
            for (part in SpeechText.partsOf(text)) {
                val isStart = isFirst
                isFirst = false
                // Making a sentence takes about as long as saying it, so the next one is made meanwhile.
                val sound = voice.submit<Sound?> { soundOf(part, ownTurn) }
                mouth.execute { speak(sound.get(), ownTurn, if (isStart) askedAt else null) }
            }
        }
        show(TalkState.THINKING)
        models.thinking.answer(question) { bit ->
            if (turn.get() != ownTurn) return@answer
            whole.append(bit)
            if (!isAloud) {
                listener.onAnswer(whole.toString())
                return@answer
            }
            unspoken.append(bit)
            SpeechText.endOfFirstPart(unspoken.toString())?.let { end ->
                say(unspoken.substring(0, end).trim())
                unspoken.delete(0, end)
            }
        }
        if (turn.get() == ownTurn) say(unspoken.toString().trim())
        listener.onAnswered(whole.toString().trim())
        mouth.submit {}.get()
        show(if (microphone != null) TalkState.LISTENING else TalkState.OVER)
    }

    private fun soundOf(text: String, ownTurn: Int): Sound? {
        val isUnwanted = { turn.get() != ownTurn }
        if (isUnwanted()) return null
        val sound = models.speech.of(text, isUnwanted)
        if (sound == null && !isUnwanted()) Log.w(TAG, "the voice finds no words for a sentence")
        return sound
    }

    private fun speak(sound: Sound?, ownTurn: Int, askedAt: Long?) {
        if (sound == null || turn.get() != ownTurn) return
        askedAt?.let { listener.onFirstSound(SystemClock.elapsedRealtime() - it) }
        show(TalkState.SPEAKING)
        loudspeaker.play(sound) { turn.get() != ownTurn }
    }

    private fun show(new: TalkState) {
        if (new == state) return
        state = new
        listener.onState(new)
    }

    private companion object {
        const val TAG = "Talk"

        /** In milliseconds. */
        const val LONGEST_SILENCE = 8_000L
        const val SHORTEST_INTERRUPTION = 250L
    }
}
