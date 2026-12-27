package io.github.schotjechrisman.aiohome

import io.github.schotjechrisman.aiohome.voice.SpeechText
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class SpeechTextTest {
    @Test
    fun `recognises Dutch and English answers`() {
        assertEquals("nl", SpeechText.languageOf("Met mij gaat het goed, en met jou?"))
        assertEquals("nl", SpeechText.languageOf("Gezelligheid is Nederlands."))
        assertEquals("en", SpeechText.languageOf("Cats purr when they feel calm and safe."))
        assertEquals("en", SpeechText.languageOf("Canberra."))
    }

    @Test
    fun `a part ends with a sentence that is long enough`() {
        assertNull(SpeechText.endOfFirstPart("De lucht is blauw omdat het licht van de zon"))
        assertNull(SpeechText.endOfFirstPart("Hoi! "))
        val text = "Hoi! De lucht is blauw door het licht van de zon. En 's avonds"
        assertEquals(text.indexOf("En"), SpeechText.endOfFirstPart(text))
    }

    @Test
    fun `a sentence that is too long is cut at a pause`() {
        val half = List(30) { "word" }.joinToString(" ")
        assertEquals(listOf("$half,", "$half."), SpeechText.partsOf("$half, $half."))
        for (text in listOf("word ".repeat(200), "x".repeat(1000))) {
            val parts = SpeechText.partsOf(text)
            assertEquals(text.replace(" ", ""), parts.joinToString("").replace(" ", ""))
            assertTrue(parts.all { it.length <= 200 })
        }
    }

    @Test
    fun `a row of signs is not spoken`() = assertFalse(SpeechText.canBeSpoken(" ... !"))
}
