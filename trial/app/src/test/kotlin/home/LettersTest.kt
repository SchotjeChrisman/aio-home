package io.github.schotjechrisman.aiohome

import io.github.schotjechrisman.aiohome.voice.Letters
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals

/** The numbers come from Hugging Face's tokenizers library, which the makers of the voice use. */
class LettersTest {
    private val folder = File("../voice/speech")
    private val letters = Letters(folder.resolve("groups.txt").readLines(), folder.resolve("joins.txt").readLines())

    @Test
    fun `letters become the numbers the voice knows`() {
        assertNumbers("en", "Good morning, Chris.", 708, 283, 28, 207, 2, 26, 57, 27, 52, 7, 2, 279, 21, 31, 54, 9)
        assertNumbers("nl", "Eén update: “geüpload”!", 709, 281, 18, 764, 27, 2, 152, 17, 186, 7, 2, 256, 112, 34, 762, 29, 99, 68, 256, 3)
        assertNumbers("en", "It's 5% of a_b [laughter]…", 708, 285, 33, 4, 32, 2, 268, 259, 2, 58, 2, 14, 307, 15, 2, 25, 14, 34, 104, 44, 2, 7)
        assertNumbers("nl", "Haal even\nrustig  adem", 709, 284, 14, 56, 2, 18, 200, 2, 31, 163, 22, 20, 2, 68, 225, 9)
        assertNumbers("en", "Path /home/x-1.txt (ok)?!", 708, 292, 14, 40, 2, 10, 21, 129, 10, 37, 8, 264, 9, 33, 37, 33, 2, 5, 166, 6, 13, 3)
        assertNumbers("nl", "Één ÜBER-Ç", 709, 281, 764, 18, 764, 27, 2, 297, 762, 278, 281, 294, 8, 279, 766, 9)
        assertNumbers("en", "Version 1.2.3, isn't it", 708, 298, 173, 107, 2, 264, 9, 265, 9, 266, 7, 2, 54, 27, 4, 33, 2, 60, 9)
    }

    @Test
    fun `every kind of space is a space`() =
        assertEquals(letters.numbersOf("a b c", "en"), letters.numbersOf("a\u00a0b\u2003c", "en"))

    @Test
    fun `an emoji has no sound`() = assertEquals(letters.numbersOf("Hoi !", "nl"), letters.numbersOf("Hoi 🐯!", "nl"))

    private fun assertNumbers(language: String, text: String, vararg numbers: Long) =
        assertEquals(numbers.toList(), letters.numbersOf(text, language), text)
}
