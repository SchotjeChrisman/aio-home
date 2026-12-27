package io.github.schotjechrisman.aiohome.trial

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import io.github.schotjechrisman.aiohome.R
import io.github.schotjechrisman.aiohome.dp
import io.github.schotjechrisman.aiohome.voice.Route

interface TrialActions {
    fun onMeasure()
    fun onRouteChosen(route: Route)
    fun report(): String
}

/** Where the measuring is started and its results are copied. Only for the trial. */
class TrialPanel(context: Context, private val actions: TrialActions) : ScrollView(context) {
    private var route = Route.MEDIA
    private val column = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(16), dp(56), dp(16), dp(56))
    }
    private val text = TextView(context).apply { setTextIsSelectable(true) }
    private val copy = button("Copy the results") {
        val clipboard = context.getSystemService(ClipboardManager::class.java)
        clipboard.setPrimaryClip(ClipData.newPlainText("AIO Home trial", actions.report()))
    }

    init {
        column.addView(button("Close") { visibility = View.GONE })
        column.addView(button("Measure (about 6 minutes, in a quiet room)") { actions.onMeasure() })
        val routeButton = button("") {}
        fun showRoute() {
            routeButton.text = "The tiger speaks as ${route.name.lowercase()} sound (tap to change)"
        }
        routeButton.setOnClickListener {
            route = if (route == Route.MEDIA) Route.CALL else Route.MEDIA
            actions.onRouteChosen(route)
            showRoute()
        }
        showRoute()
        column.addView(routeButton)
        column.addView(copy)
        column.addView(text)
        addView(column)
        visibility = View.GONE
        isClickable = true
        followTheme()
    }

    fun open() {
        refresh()
        visibility = View.VISIBLE
    }

    fun refresh() {
        text.text = actions.report()
    }

    fun followTheme() {
        setBackgroundColor(context.getColor(R.color.background))
        text.setTextColor(context.getColor(R.color.text))
    }

    private fun button(title: String, onPress: () -> Unit) = Button(context).apply {
        text = title
        isAllCaps = false
        setOnClickListener { onPress() }
    }

    private fun dp(size: Int) = context.dp(size)
}
