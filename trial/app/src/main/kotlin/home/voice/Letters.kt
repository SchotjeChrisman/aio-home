package io.github.schotjechrisman.aiohome.voice

import java.text.Normalizer

/**
 * Turns a text into the numbers that the voice knows its letters by, as the desktop tiger does it.
 * Common groups of letters, such as "the", have a number of their own.
 *
 * @param numberedGroups lines with a number, a tab and a group.
 * @param joins pairs of groups with a space between them, in the order in which they are joined.
 */
class Letters(numberedGroups: List<String>, joins: List<String>) {
    private val numbers = numberedGroups.associate { it.substringAfter('\t') to it.substringBefore('\t').toLong() }
    private val orderOfJoins = joins.withIndex().associate { (order, pair) -> pair to order }

    fun numbersOf(text: String, language: String): List<Long> {
        val words = plain(text).split(" ").map { word -> pieces.findAll(word).flatMap { groupsOf(it.value) }.toList() }
        val groups = words.reduce { before, word -> before + SPACE + word }
        return (listOf("[$language]") + groups).map(numbers::getValue)
    }

    /** Joins the pair that comes first in the order, until no pair is left to join. */
    private fun groupsOf(piece: String): List<String> {
        // A sign without a number, such as an emoji, has no sound.
        val groups = piece.map(Char::toString).filter(numbers::containsKey).toMutableList()
        while (true) {
            val (place, _) = groups.zipWithNext { left, right -> orderOfJoins["$left $right"] }
                .withIndex()
                .filter { it.value != null }
                .minByOrNull { it.value!! } ?: return groups
            groups[place] += groups.removeAt(place + 1)
        }
    }

    private companion object {
        const val SPACE = "[SPACE]"
        const val SENTENCE_ENDS = ".!?,-"

        /** Signs it reads badly, with what sounds the same. Square brackets name noises, such as a laugh. */
        val PLAINER = mapOf(
            "…" to ", ", ": " to ", ", ";" to ", ", "—" to "-", "–" to "-", "“" to "\"", "”" to "\"", "‘" to "'", "’" to "'",
            "[" to " ", "]" to " ",
        )
        val spaces = Regex("[\\s\\h]+")

        /** Letters and signs are never joined with each other. */
        val pieces = Regex("[\\p{L}\\p{M}\\p{N}_]+|[^\\p{L}\\p{M}\\p{N}_]+")

        fun plain(text: String): String {
            val spoken = PLAINER.entries.fold(text) { plainer, (written, same) -> plainer.replace(written, same) }
            // The voice learned from texts with accents as signs of their own.
            val plain = Normalizer.normalize(spoken, Normalizer.Form.NFD).replace(spaces, " ").trim()
            return if (plain.isEmpty() || plain.last() in SENTENCE_ENDS) plain else "$plain."
        }
    }
}
