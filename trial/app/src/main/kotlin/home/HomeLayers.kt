package io.github.schotjechrisman.aiohome

import android.annotation.SuppressLint
import android.content.Context
import android.view.MotionEvent
import android.view.View
import android.widget.FrameLayout

/**
 * The tiger with the screens over it. Android gives a finger to the topmost view only; here the
 * tiger feels it too, until the screens take it for a swipe.
 */
@SuppressLint("ViewConstructor")
class HomeLayers(context: Context, private val tiger: View, private val screens: View, private val top: View) :
    FrameLayout(context) {
    /** From the top of the screen, in pixels. Nothing is shared where something covers the tiger. */
    var sharedHeight = 0f
    private var isShared = false

    init {
        addView(tiger)
        addView(screens)
        addView(top)
    }

    override fun dispatchTouchEvent(event: MotionEvent): Boolean {
        if (event.actionMasked == MotionEvent.ACTION_DOWN) isShared = event.y < sharedHeight && top.visibility != VISIBLE
        if (isShared) tiger.dispatchTouchEvent(event)
        return super.dispatchTouchEvent(event)
    }

    fun takeTouchFromTiger(time: Long) {
        if (!isShared) return
        isShared = false
        val cancel = MotionEvent.obtain(time, time, MotionEvent.ACTION_CANCEL, 0f, 0f, 0)
        tiger.dispatchTouchEvent(cancel)
        cancel.recycle()
    }
}
