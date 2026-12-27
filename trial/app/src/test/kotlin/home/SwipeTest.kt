package io.github.schotjechrisman.aiohome

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class SwipeTest {
    private fun swipe(vararg ys: Float, x: Float = 0f, milliseconds: Long = 200): Swipe? {
        val reader = SwipeReader()
        reader.press(0f, ys.first(), 0)
        ys.drop(1).forEach(reader::move)
        return reader.release(x, ys.last(), milliseconds, screenHeight = 900f)
    }

    @Test
    fun `down anywhere and up from the bottom`() {
        assertEquals(Swipe.DOWN, swipe(300f, 400f, 500f))
        assertEquals(Swipe.UP_FROM_BOTTOM, swipe(850f, 700f, 600f))
        assertNull(swipe(500f, 400f, 300f))
    }

    @Test
    fun `stroking the tiger, a tap and a slow drag are no swipes`() {
        assertNull(swipe(300f, 420f, 350f, 450f))
        assertNull(swipe(300f, 305f))
        assertNull(swipe(300f, 400f, 500f, milliseconds = 900))
        assertNull(swipe(300f, 400f, x = 200f))
    }
}
