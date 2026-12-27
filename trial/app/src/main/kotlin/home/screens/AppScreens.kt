package io.github.schotjechrisman.aiohome.screens

import android.view.View
import androidx.fragment.app.FragmentActivity
import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.android.TransparencyMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

enum class AppScreen(val nameInFlutter: String) { NONE(""), SEARCH("search"), APPS("apps") }

/** Search and the app list, drawn by Flutter with AIO's components over the tiger. */
class AppScreens(
    private val activity: FragmentActivity,
    private val frame: View,
    private val onAskTiger: (String) -> Unit,
) {
    private val apps = PhoneApps(activity)
    private val contacts = PhoneContacts(activity)
    private val lookups = Executors.newSingleThreadExecutor { Thread(it, "lookups") }
    private val engine = FlutterEngine(activity.applicationContext)
    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "aio_home/screens")

    var shown = AppScreen.NONE
        private set

    init {
        channel.setMethodCallHandler(::answer)
        engine.dartExecutor.executeDartEntrypoint(DartEntrypoint.createDefault())
        FlutterEngineCache.getInstance().put(ENGINE, engine)
        val fragment = FlutterFragment.withCachedEngine(ENGINE)
            // Godot has the only surface, so this one is part of the picture above it.
            .renderMode(RenderMode.texture)
            .transparencyMode(TransparencyMode.opaque)
            .build<FlutterFragment>()
        activity.supportFragmentManager.beginTransaction().replace(frame.id, fragment).commitNowAllowingStateLoss()
        frame.visibility = View.GONE
        apps.onChange { channel.invokeMethod("appsChanged", null) }
    }

    fun show(screen: AppScreen) {
        if (screen == shown) return
        shown = screen
        channel.invokeMethod("show", screen.nameInFlutter)
        frame.visibility = if (screen == AppScreen.NONE) View.GONE else View.VISIBLE
    }

    private fun answer(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "apps" -> lookUp(result, apps::all)
            "icon" -> lookUp(result) { apps.icon(call.arguments()!!) }
            "contacts" -> lookUp(result) { contacts.find(call.arguments()!!) }
            "openApp" -> leave(result) { apps.open(call.arguments()!!) }
            "openAppInfo" -> leave(result) { apps.openInfo(call.arguments()!!) }
            "openContact" -> leave(result) { contacts.open(call.arguments()!!) }
            "askTiger" -> leave(result) { onAskTiger(call.arguments()!!) }
            else -> result.notImplemented()
        }
    }

    private fun lookUp(result: MethodChannel.Result, look: () -> Any?) = lookups.execute {
        val found = look()
        activity.runOnUiThread { result.success(found) }
    }

    private fun leave(result: MethodChannel.Result, action: () -> Unit) {
        action()
        show(AppScreen.NONE)
        result.success(null)
    }

    private companion object {
        const val ENGINE = "screens"
    }
}
