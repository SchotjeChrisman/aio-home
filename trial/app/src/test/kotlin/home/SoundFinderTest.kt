package io.github.schotjechrisman.aiohome

import io.github.schotjechrisman.aiohome.voice.SoundFinder
import kotlin.random.Random
import kotlin.test.Test
import kotlin.test.assertEquals

class SoundFinderTest {
    private val random = Random(1)

    @Test
    fun `picks only likely sounds, and each of those now and then`() =
        assertEquals(setOf(1L, 2L), picksFrom(floatArrayOf(-9f, 5f, 4.8f, 0f)))

    @Test
    fun `a sound it had before is less likely`() {
        assertEquals(setOf(1L), picksFrom(floatArrayOf(10f, 9.9f), earlier = listOf(0, 0)))
        assertEquals(setOf(1L), picksFrom(floatArrayOf(-10f, -10.1f), earlier = listOf(0)))
    }

    private fun picksFrom(scores: FloatArray, earlier: List<Long> = emptyList()) =
        List(200) { SoundFinder.pick(scores, earlier, random) }.toSet()
}
