package io.github.schotjechrisman.aiohome

import io.github.schotjechrisman.aiohome.screens.shapeFrom
import kotlin.test.Test
import kotlin.test.assertContentEquals

class OneColourIconTest {
    @Test
    fun `what differs from the edges becomes opaque, on light and on dark`() {
        val shape = intArrayOf(0, 0, 0, 0, 255, 0, 0, 0, 0)
        assertContentEquals(shape, shapeFrom(intArrayOf(40, 40, 40, 40, 90, 40, 40, 40, 40), 3))
        assertContentEquals(shape, shapeFrom(intArrayOf(200, 200, 200, 200, 120, 200, 200, 200, 200), 3))
    }

    @Test
    fun `an even picture has no shape`() = assertContentEquals(IntArray(9), shapeFrom(IntArray(9) { 77 }, 3))
}
