package io.github.schotjechrisman.aiohome

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.drawable.GradientDrawable
import android.text.method.ScrollingMovementMethod
import android.view.Gravity
import android.view.View
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.TextView
import io.github.schotjechrisman.aiohome.voice.TalkState

/** The mic button and the bubble over the tiger. */
class HomeControls(context: Context, onMicrophone: () -> Unit) : FrameLayout(context) {
    private val microphone = ImageButton(context).apply {
        setImageResource(R.drawable.microphone)
        contentDescription = "Talk to the tiger"
        setOnClickListener { onMicrophone() }
    }
    private val bubble = TextView(context).apply {
        textSize = BUBBLE_TEXT
        visibility = View.GONE
        movementMethod = ScrollingMovementMethod()
        maxLines = BUBBLE_LINES
        setPadding(dp(18), dp(14), dp(18), dp(14))
        setOnClickListener { visibility = View.GONE }
    }

    init {
        addView(
            microphone,
            LayoutParams(dp(72), dp(72), Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply { bottomMargin = dp(72) },
        )
        addView(
            bubble,
            LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT, Gravity.TOP).apply {
                setMargins(dp(24), dp(96), dp(24), 0)
            },
        )
        show(TalkState.OVER)
        followTheme()
    }

    fun show(state: TalkState) {
        val colour = when (state) {
            TalkState.OVER -> context.getColor(R.color.button)
            TalkState.LISTENING -> LISTENING
            TalkState.THINKING -> THINKING
            TalkState.SPEAKING -> SPEAKING
        }
        microphone.background = round(dp(36), colour)
    }

    fun say(text: String) {
        bubble.text = text
        bubble.visibility = if (text.isEmpty()) View.GONE else View.VISIBLE
    }

    /** Light and dark change while the app runs. */
    fun followTheme() {
        bubble.background = round(dp(20), context.getColor(R.color.field))
        bubble.setTextColor(context.getColor(R.color.text))
        microphone.imageTintList = ColorStateList.valueOf(context.getColor(R.color.on_button))
    }

    private fun round(radius: Int, colour: Int) = GradientDrawable().apply {
        cornerRadius = radius.toFloat()
        setColor(colour)
    }

    private fun dp(size: Int) = context.dp(size)

    private companion object {
        const val BUBBLE_TEXT = 17f
        const val BUBBLE_LINES = 8

        /** AIO's colours for its agent: gold, maroon and navy. */
        const val LISTENING = 0xFFC8102E.toInt()
        const val THINKING = 0xFFE3A500.toInt()
        const val SPEAKING = 0xFF1E44C8.toInt()
    }
}

fun Context.dp(size: Int): Int = (size * resources.displayMetrics.density).toInt()
