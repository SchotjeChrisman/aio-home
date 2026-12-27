package io.github.schotjechrisman.aiohome.tiger

import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

interface TigerListener {
    fun onTigerReady()
    fun onTigerDrawn()
    fun onFramesCounted(framesASecond: Double)
}

/** Speaks with the tiger's own script, godot/home/tiger_home.gd, which knows the same names. */
class TigerBridge(godot: Godot, private val listener: TigerListener) : GodotPlugin(godot) {
    private var isReady = false

    override fun getPluginName() = "AioHome"

    override fun getPluginSignals() = setOf(backgroundChanged, moodAsked, mouthMoved, movingAsked)

    fun changeBackground(colour: Int) = tell(backgroundChanged, "%06x".format(colour and 0xffffff))

    /** One of the moods the tiger knows, or nothing to leave it to itself. */
    fun askMood(mood: String) = tell(moodAsked, mood)

    fun moveMouth(opening: Float) = tell(mouthMoved, opening.toDouble())

    fun keepMoving(isMoving: Boolean) = tell(movingAsked, isMoving)

    @UsedByGodot
    fun onTigerReady() = runOnUiThread {
        isReady = true
        listener.onTigerReady()
    }

    @UsedByGodot
    fun onTigerDrawn() = runOnUiThread(listener::onTigerDrawn)

    @UsedByGodot
    fun onFramesCounted(framesASecond: Double) = runOnUiThread { listener.onFramesCounted(framesASecond) }

    private fun tell(signal: SignalInfo, value: Any) {
        if (isReady) emitSignal(signal, value)
    }

    private companion object {
        val backgroundChanged = SignalInfo("background_changed", String::class.java)
        val moodAsked = SignalInfo("mood_asked", String::class.java)
        val mouthMoved = SignalInfo("mouth_moved", Double::class.javaObjectType)
        val movingAsked = SignalInfo("moving_asked", Boolean::class.javaObjectType)
    }
}
