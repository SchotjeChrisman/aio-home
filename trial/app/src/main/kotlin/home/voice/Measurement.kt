package io.github.schotjechrisman.aiohome.voice

import android.os.Debug
import android.os.SystemClock

/** Finds out how fast and how well the models work on this phone. */
class Measurement(
    private val models: Models,
    private val loudspeaker: Loudspeaker,
    private val onThinking: (Boolean) -> Unit,
    private val report: (String) -> Unit,
) {
    private val sounds by lazy { SENTENCES.mapNotNull { models.speech.of(it) } }

    fun run() {
        measureLoading()
        report("Voice process: ${memoryOfThisProcess()}")
        measureVoiceAndHearing()
        measureAnswers()
        report("Voice process: ${memoryOfThisProcess()}")
        Route.entries.forEach(::measureEcho)
    }

    private fun measureLoading() {
        val detector = secondsFor { models.detector }
        val hearing = secondsFor { models.hearing }
        val speech = secondsFor { models.speech }
        val thinking = secondsFor { models.thinking }
        report(
            "Loading: hearing %.1f s, voice %.1f s, thinking %.1f s (on the %s)"
                .format(detector + hearing, speech, thinking, models.thinking.place),
        )
    }

    /** From the end of a spoken question to the first sound of the answer, without a person. */
    private fun measureVoiceAndHearing() {
        for (question in SPOKEN_QUESTIONS) {
            var made: Sound? = null
            val making = secondsFor { made = models.speech.of(question) }
            val spoken = made
            if (spoken == null) {
                report("The voice finds no words for: $question")
                continue
            }
            var heard = ""
            val hearing = secondsFor { heard = models.hearing.textOf(spoken.samples, spoken.sampleRate) }
            val thinking = secondsToFirstPart(heard)
            val speaking = secondsFor { models.speech.of(thinking.second) }
            report("Said:  $question\nHeard: $heard")
            report(
                "  first sound after %.1f s: pause %.1f, hearing %.1f, thinking %.1f, voice %.1f (making %.1f s of speech took %.1f)"
                    .format(
                        SpeechDetector.SECONDS_OF_SILENCE + hearing + thinking.first + speaking,
                        SpeechDetector.SECONDS_OF_SILENCE, hearing, thinking.first, speaking, spoken.seconds, making,
                    ),
            )
        }
    }

    private fun secondsToFirstPart(question: String): Pair<Float, String> {
        val text = StringBuilder()
        var seconds = 0f
        var part = ""
        models.thinking.startAfresh()
        val start = SystemClock.elapsedRealtime()
        thinkAbout(question) { bit ->
            text.append(bit)
            val end = SpeechText.endOfFirstPart(text.toString())
            if (part.isEmpty() && end != null) {
                part = text.substring(0, end)
                seconds = secondsSince(start)
            }
        }
        return if (part.isEmpty()) secondsSince(start) to text.toString() else seconds to part
    }

    private fun measureAnswers() {
        for (question in QUESTIONS) {
            var bits = 0
            var firstAt = 0L
            val text = StringBuilder()
            models.thinking.startAfresh()
            val start = SystemClock.elapsedRealtime()
            thinkAbout(question) { bit ->
                if (bits++ == 0) firstAt = SystemClock.elapsedRealtime()
                text.append(bit)
            }
            val speed = if (bits > 1) (bits - 1) / secondsSince(firstAt) else 0f
            report("Q: $question\nA: ${text.trim()}")
            report("  begins after %.1f s, %.0f word pieces/s".format((firstAt - start) / 1000f, speed))
        }
    }

    private fun thinkAbout(question: String, onText: (String) -> Unit) {
        onThinking(true)
        try {
            models.thinking.answer(question, onText)
        } finally {
            onThinking(false)
        }
    }

    /** The tiger speaks to nobody. Whatever the speech detector hears then is the tiger itself. */
    private fun measureEcho(route: Route) {
        val usualRoute = loudspeaker.route
        loudspeaker.route = route
        loudspeaker.prepare()
        var hasHeardItself = false
        var speechWindows = 0
        models.detector.forget()
        val microphone = Microphone { sound ->
            // What it takes for a sentence would be answered too.
            if (models.detector.listen(sound) != null) hasHeardItself = true
            speechWindows = if (models.detector.hearsSpeech) speechWindows + 1 else 0
            if (speechWindows > WINDOWS_OF_AN_INTERRUPTION) hasHeardItself = true
        }
        var interruptions = 0
        try {
            repeat(ECHO_ANSWERS) { index ->
                hasHeardItself = false
                loudspeaker.play(sounds[index % sounds.size]) { false }
                Thread.sleep(PAUSE)
                if (hasHeardItself) interruptions++
            }
            report(
                "Echo over ${route.name.lowercase()}: the tiger heard itself $interruptions of $ECHO_ANSWERS times, at volume ${loudspeaker.volumePercentage}% " +
                    "(echo filter ${if (microphone.filtersEcho) "on" else "not available"})",
            )
        } finally {
            microphone.close()
            loudspeaker.letGo()
            loudspeaker.route = usualRoute
        }
    }

    private fun secondsFor(work: () -> Any?): Float {
        val start = SystemClock.elapsedRealtime()
        work()
        return secondsSince(start)
    }

    private fun secondsSince(start: Long): Float = (SystemClock.elapsedRealtime() - start) / 1000f

    companion object {
        /** Everything this process holds, in memory and swapped out. */
        fun memoryOfThisProcess(): String {
            val memory = Debug.MemoryInfo().also(Debug::getMemoryInfo)
            fun megabytes(name: String) = memory.getMemoryStat(name).toInt() / 1024
            return "%d MB, of which %d MB graphics and %d MB swapped out"
                .format(megabytes("summary.total-pss"), megabytes("summary.graphics"), megabytes("summary.total-swap"))
        }

        private const val ECHO_ANSWERS = 20

        /** In milliseconds. A sentence counts as finished within it. */
        private const val PAUSE = 1_000L
        private const val WINDOWS_OF_AN_INTERRUPTION = 8

        private val SPOKEN_QUESTIONS = listOf(
            "Hoi tijger, waarom is de lucht eigenlijk blauw?",
            "Ik ben een beetje moe vandaag, heb je een tip voor mij?",
            "Hi tiger, can you tell me something nice about cats?",
        )
        private val QUESTIONS = listOf(
            "Hoi tijger, hoe gaat het met je?",
            "Waarom is de lucht blauw?",
            "Ik ben moe vandaag. Heb je een tip?",
            "Wat kan ik koken met eieren, tomaten en brood?",
            "Vertel eens een kort grapje.",
            "Wat is de hoofdstad van Australië?",
            "Wat betekent het woord gezellig?",
            "Zet een wekker om zeven uur.",
            "Hoeveel is twaalf keer acht?",
            "Wat vind jij van regen?",
            "Hi tiger, how are you?",
            "Why do cats purr?",
            "Open my mail, please.",
        )
        private val SENTENCES = listOf(
            "Dat is een goede vraag, daar moet ik even over nadenken.",
            "Ik lig hier lekker op mijn gemak te luisteren.",
            "Neem een glas water en ga even naar buiten.",
            "A cat purrs when it feels calm and safe.",
            "I like the sound of rain on the window.",
        )
    }
}
