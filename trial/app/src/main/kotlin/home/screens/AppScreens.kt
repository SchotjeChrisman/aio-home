package io.github.schotjechrisman.aiohome.screens

import android.content.Context
import android.graphics.Rect
import android.util.Log
import android.view.View
import androidx.core.content.edit
import androidx.fragment.app.FragmentActivity
import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.android.TransparencyMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.github.schotjechrisman.aiohome.voice.TalkState
import java.util.concurrent.Executors
import kotlin.math.roundToInt

interface ScreensListener {
    fun onMicrophone()
    fun onAskTiger(question: String)
    fun onOpenTrial()
    fun onAskForContacts()

    /** Down to [height] in pixels the tiger may feel a finger too. */
    fun onShareTouches(height: Float)
    fun onTakeTouch()
}

/** Everything over the tiger, drawn by Flutter with AIO's components. screens/lib/phone.dart is its other side. */
class AppScreens(private val activity: FragmentActivity, private val frame: View, private val listener: ScreensListener) {
    private val apps = PhoneApps(activity)
    private val contacts = PhoneContacts(activity)
    private val kept = activity.getSharedPreferences("home", Context.MODE_PRIVATE)
    private val lookups = Executors.newSingleThreadExecutor { Thread(it, "lookups") }
    private val engine = FlutterEngine(activity.applicationContext)
    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "aio_home/screens")

    init {
        channel.setMethodCallHandler(::answer)
        engine.dartExecutor.executeDartEntrypoint(DartEntrypoint.createDefault())
        FlutterEngineCache.getInstance().put(ENGINE, engine)
        val fragment = FlutterFragment.withCachedEngine(ENGINE)
            // Godot has the only surface, so this one is part of the picture above it.
            .renderMode(RenderMode.texture)
            .transparencyMode(TransparencyMode.transparent)
            .build<FlutterFragment>()
        activity.supportFragmentManager.beginTransaction().replace(frame.id, fragment).commitNowAllowingStateLoss()
        apps.onChange { channel.invokeMethod("appsChanged", null) }
    }

    /** The home gesture while at home: closes what is open, or opens the app list. */
    fun goHome() = channel.invokeMethod("home", null)

    /** Another app is in front, so everything can close unseen. */
    fun leave() = channel.invokeMethod("left", null)

    fun moveBack(progress: Float) = channel.invokeMethod("backMoved", progress.toDouble())

    fun goBack() = channel.invokeMethod("back", null)

    fun cancelBack() = channel.invokeMethod("backCancelled", null)

    fun show(state: TalkState) = channel.invokeMethod("talk", state.name.lowercase())

    /** In the bubble; nothing puts it away. */
    fun say(text: String) = channel.invokeMethod("say", text)

    /** There may be others to suggest. */
    fun readContactsAgain() = channel.invokeMethod("contactsChanged", null)

    private fun answer(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "apps" -> lookUp(result, apps::all)
            "icon" -> lookUp(result) { apps.icon(call.arguments()!!) }
            "contacts" -> lookUp(result) { contacts.find(call.arguments()!!) }
            "suggestedContacts" -> lookUp(result) { contacts.suggest(call.arguments()!!) }
            "openApp" -> act(result) { apps.open(call.argument("id")!!, placeIn(call), frame) }
            "openAppInfo" -> act(result) { apps.openInfo(call.arguments()!!) }
            "openContact" -> act(result) { contacts.open(call.arguments()!!) }
            "layout" -> result.success(kept.getString(LAYOUT, null))
            "saveLayout" -> act(result) { kept.edit { putString(LAYOUT, call.arguments()) } }
            "habits" -> result.success(kept.getString(HABITS, null))
            "saveHabits" -> act(result) { kept.edit { putString(HABITS, call.arguments()) } }
            "askTiger" -> act(result) { listener.onAskTiger(call.arguments()!!) }
            "pressMicrophone" -> act(result, listener::onMicrophone)
            "openTrial" -> act(result, listener::onOpenTrial)
            "askForContacts" -> act(result, listener::onAskForContacts)
            "shareTouches" -> act(result) { listener.onShareTouches(call.arguments<Double>()!!.toFloat() * density) }
            "takeTouch" -> act(result, listener::onTakeTouch)
            else -> result.notImplemented()
        }
    }

    private val density get() = activity.resources.displayMetrics.density

    private fun placeIn(call: MethodCall): Rect {
        fun pixels(name: String) = (call.argument<Double>(name)!! * density).roundToInt()
        val left = pixels("left")
        val top = pixels("top")
        return Rect(left, top, left + pixels("width"), top + pixels("height"))
    }

    private fun lookUp(result: MethodChannel.Result, look: () -> Any?) = lookups.execute {
        val found = runCatching(look)
        activity.runOnUiThread {
            found.onSuccess(result::success).onFailure {
                Log.e(TAG, "looking up failed", it)
                result.error("lookup", it.message, null)
            }
        }
    }

    private fun act(result: MethodChannel.Result, action: () -> Unit) {
        action()
        result.success(null)
    }

    private companion object {
        const val TAG = "AppScreens"
        const val ENGINE = "screens"
        const val LAYOUT = "layout"
        const val HABITS = "habits"
    }
}
