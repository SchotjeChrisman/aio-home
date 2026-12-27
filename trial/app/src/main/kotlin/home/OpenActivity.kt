package io.github.schotjechrisman.aiohome

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle

/** The app's icon. As the phone's launcher the app already runs, and a second home screen would find Godot taken. */
class OpenActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val launcher = packageManager.resolveActivity(home, PackageManager.MATCH_DEFAULT_ONLY)?.activityInfo?.packageName
        val target = if (launcher == packageName) home else Intent(this, HomeActivity::class.java)
        startActivity(target.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        finish()
    }
}
