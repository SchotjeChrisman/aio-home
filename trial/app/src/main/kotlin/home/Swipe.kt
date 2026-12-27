package io.github.schotjechrisman.aiohome

import kotlin.math.abs
import kotlin.math.max

enum class Swipe { DOWN, UP_FROM_BOTTOM }

/** Tells a quick swipe from a stroke over the tiger, which goes back and forth or takes longer. In dp. */
class SwipeReader {
    private var startX = 0f
    private var startY = 0f
    private var startedAt = 0L
    private var lastY = 0f
    private var wayDown = 0f
    private var wayUp = 0f

    fun press(x: Float, y: Float, time: Long) {
        startX = x
        startY = y
        lastY = y
        startedAt = time
        wayDown = 0f
        wayUp = 0f
    }

    fun move(y: Float) {
        wayDown += max(y - lastY, 0f)
        wayUp += max(lastY - y, 0f)
        lastY = y
    }

    fun release(x: Float, y: Float, time: Long, screenHeight: Float): Swipe? {
        move(y)
        val across = abs(x - startX)
        val along = y - startY
        val isQuick = time - startedAt < LONGEST_MILLISECONDS
        val isStraight = abs(along) > SHORTEST_WAY && abs(along) > 2 * across && minOf(wayDown, wayUp) < UNSTEADY_WAY
        return when {
            !isQuick || !isStraight -> null
            along > 0 -> Swipe.DOWN
            startY > screenHeight * BOTTOM_PART -> Swipe.UP_FROM_BOTTOM
            else -> null
        }
    }

    private companion object {
        const val LONGEST_MILLISECONDS = 500L
        const val SHORTEST_WAY = 90f
        const val UNSTEADY_WAY = 16f

        /** The lowest quarter of the screen. */
        const val BOTTOM_PART = 0.75f
    }
}
