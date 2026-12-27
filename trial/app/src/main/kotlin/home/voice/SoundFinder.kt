package io.github.schotjechrisman.aiohome.voice

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import java.io.File
import kotlin.math.exp
import kotlin.math.min
import kotlin.random.Random

/** The first stage of the voice: a language model that picks 25 sounds a second for the letters of a text. */
internal class SoundFinder(
    private val environment: OrtEnvironment,
    options: OrtSession.SessionOptions,
    folder: File,
    private val example: VoiceExample,
) : AutoCloseable {
    private val embedder = environment.createSession(folder.resolve("embed_tokens.onnx").path, options)
    private val languageModel = environment.createSession(folder.resolve("language_model_q4.onnx").path, options)
    private val random = Random(SEED)

    /** Null when it finds none, or when [isUnwanted] says so meanwhile. */
    fun soundsOf(text: List<Long>, isUnwanted: () -> Boolean): List<Long>? {
        val letters = longArrayOf(FEELING, TEXT_START, *text.toLongArray(), TEXT_END, SOUND_START, SOUND_START)
        val mostSounds = min(SOUNDS_TO_SPARE + MOST_SOUNDS_PER_LETTER * text.size, MOST_SOUNDS)
        var sounds: List<Long>? = null
        repeat(MOST_TRIES) {
            sounds = tryToFind(letters, mostSounds, isUnwanted)
            if (isUnwanted()) return null
            // The model sometimes breaks off early or does not find the end.
            if (sounds.orEmpty().size >= text.size * FEWEST_SOUNDS_PER_LETTER) return sounds
        }
        return sounds?.ifEmpty { null }
    }

    override fun close() {
        embedder.close()
        languageModel.close()
    }

    /** Null when it does not come to an end. */
    private fun tryToFind(letters: LongArray, mostSounds: Int, isUnwanted: () -> Boolean): List<Long>? {
        val places = LongArray(letters.size) { if (letters[it] >= SOUND_START) 0 else it - 1L }
        var embedded = example.style + embed(letters, places)
        var length = embedded.size / WIDTH
        val sounds = mutableListOf(SOUND_START)
        // What the model remembers of all that came before. It wants it back for the next sound.
        var remembered = emptyMemory()
        val nothing = remembered.values
        var memory = AutoCloseable { nothing.forEach(OnnxTensor::close) }
        try {
            while (sounds.size <= mostSounds && !isUnwanted()) {
                val result = listen(embedded, length, remembered)
                memory.close()
                memory = result
                remembered = result.filter { it.key != SCORES }
                    .associate { (name, value) -> name.replace("present", "past_key_values") to value as OnnxTensor }
                val scores = (result.get(SCORES).get() as OnnxTensor).floatBuffer.toArray()
                val kinds = scores.size / (embedded.size / WIDTH)
                val sound = pick(scores.copyOfRange(scores.size - kinds, scores.size), sounds, random)
                if (sound == SOUND_END) return sounds.drop(1)
                embedded = embed(longArrayOf(sound), longArrayOf(sounds.size.toLong()))
                sounds += sound
                length++
            }
            return null
        } finally {
            memory.close()
        }
    }

    private fun emptyMemory(): Map<String, OnnxTensor> =
        languageModel.inputNames.filter { it.startsWith("past_key_values") }
            .associateWith { environment.tensorOf(FloatArray(0), 1, HEADS, 0, HEAD_SIZE) }

    private fun listen(embedded: FloatArray, length: Int, remembered: Map<String, OnnxTensor>): OrtSession.Result =
        environment.tensorOf(embedded, 1, (embedded.size / WIDTH).toLong(), WIDTH.toLong()).use { new ->
            environment.rowOf(LongArray(length) { 1 }).use { mask ->
                languageModel.run(remembered + mapOf("inputs_embeds" to new, "attention_mask" to mask))
            }
        }

    /** What the language model should see for these letters or sounds. */
    private fun embed(items: LongArray, places: LongArray): FloatArray =
        environment.rowOf(items).use { ids ->
            environment.rowOf(places).use { positions ->
                environment.tensorOf(floatArrayOf(LIVELINESS), 1).use { liveliness ->
                    embedder.run(mapOf("input_ids" to ids, "position_ids" to positions, "exaggeration" to liveliness))
                        .use { (it.get(0) as OnnxTensor).floatBuffer.toArray() }
                }
            }
        }

    companion object {
        const val WIDTH = 1024
        private const val HEADS = 16L
        private const val HEAD_SIZE = 64L
        private const val SCORES = "logits"

        /** What the models call the edges of a text and of its sounds. */
        private const val TEXT_START = 255L
        private const val TEXT_END = 0L
        private const val SOUND_START = 6561L
        private const val SOUND_END = 6562L
        private const val FEELING = 6563L

        /** Speech has about 2 sounds a letter, and 10 for a digit. */
        private const val FEWEST_SOUNDS_PER_LETTER = 1
        private const val MOST_SOUNDS_PER_LETTER = 10
        private const val SOUNDS_TO_SPARE = 75
        private const val MOST_SOUNDS = 1000
        private const val MOST_TRIES = 3

        /** Less random than the makers of Chatterbox set it: at 0.7 its Dutch is harder to understand. */
        private const val LIVELINESS = 0.5f
        private const val TEMPERATURE = 0.4
        private const val REPETITION_PENALTY = 1.2f
        private const val SMALLEST_CHANCE = 0.05
        private const val SEED = 1

        /** Draws one of the likely sounds; those it had [earlier] become less likely. */
        internal fun pick(scores: FloatArray, earlier: List<Long>, random: Random): Long {
            val adjusted = scores.copyOf()
            for (sound in earlier.distinct()) {
                val score = scores[sound.toInt()]
                adjusted[sound.toInt()] = if (score < 0) score * REPETITION_PENALTY else score / REPETITION_PENALTY
            }
            val highest = adjusted.max()
            val chances = adjusted.map { exp((it - highest) / TEMPERATURE) }.map { if (it < SMALLEST_CHANCE) 0.0 else it }
            var left = random.nextDouble() * chances.sum()
            val likely = chances.indices.filter { chances[it] > 0 }
            check(likely.isNotEmpty()) { "the language model gives no usable scores" }
            return (likely.firstOrNull { left -= chances[it]; left < 0 } ?: likely.last()).toLong()
        }
    }
}
