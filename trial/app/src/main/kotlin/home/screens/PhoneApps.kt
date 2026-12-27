package io.github.schotjechrisman.aiohome.screens

import android.app.ActivityOptions
import android.content.ComponentName
import android.content.Context
import android.content.pm.LauncherApps
import android.graphics.Bitmap
import android.graphics.Rect
import android.os.Process
import android.view.View
import androidx.core.graphics.drawable.toBitmap
import java.io.ByteArrayOutputStream
import java.text.Collator

/** The apps that can be opened, from A to Z. */
class PhoneApps(private val context: Context) {
    private val launcher = context.getSystemService(LauncherApps::class.java)
    private val user = Process.myUserHandle()

    fun all(): List<Map<String, String>> =
        launcher.getActivityList(null, user)
            .filter { it.componentName.packageName != context.packageName }
            .map { mapOf("id" to it.componentName.flattenToString(), "name" to it.label.toString()) }
            .sortedWith(compareBy(Collator.getInstance()) { it.getValue("name") })

    fun icon(id: String): ByteArray? {
        val component = componentOf(id)
        val app = launcher.getActivityList(component.packageName, user).firstOrNull { it.componentName == component }
            ?: return null
        val picture = app.getBadgedIcon(0).toBitmap(ICON_PIXELS, ICON_PIXELS)
        return ByteArrayOutputStream().also { picture.compress(Bitmap.CompressFormat.PNG, 100, it) }.toByteArray()
    }

    /** The app grows out of [place] in [view], which is where its icon is. */
    fun open(id: String, place: Rect, view: View) {
        val growing = ActivityOptions.makeClipRevealAnimation(view, place.left, place.top, place.width(), place.height())
        launcher.startMainActivity(componentOf(id), user, place, growing.toBundle())
    }

    /** Android's own page about the app, where it can be removed. */
    fun openInfo(id: String) = launcher.startAppDetailsActivity(componentOf(id), user, null, null)

    fun onChange(action: () -> Unit) = launcher.registerCallback(
        object : LauncherApps.Callback() {
            override fun onPackageRemoved(name: String, user: android.os.UserHandle) = action()
            override fun onPackageAdded(name: String, user: android.os.UserHandle) = action()
            override fun onPackageChanged(name: String, user: android.os.UserHandle) = action()
            override fun onPackagesAvailable(names: Array<String>, user: android.os.UserHandle, isReplacing: Boolean) = action()
            override fun onPackagesUnavailable(names: Array<String>, user: android.os.UserHandle, isReplacing: Boolean) = action()
        },
    )

    private fun componentOf(id: String): ComponentName =
        requireNotNull(ComponentName.unflattenFromString(id)) { "not an app: $id" }

    private companion object {
        const val ICON_PIXELS = 192
    }
}
