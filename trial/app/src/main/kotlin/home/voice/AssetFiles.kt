package io.github.schotjechrisman.aiohome.voice

import android.content.Context
import java.io.File

private const val COPY_BYTES = 1 shl 20

/** Some engines only read real files, so their models are copied out of the app once. */
internal fun Context.fileOfAsset(name: String): File {
    val file = File(noBackupFilesDir, name.substringAfterLast('/'))
    assets.openFd(name).use { asset ->
        if (file.length() == asset.length) return file
        val unfinished = File(file.path + ".part")
        asset.createInputStream().use { input -> unfinished.outputStream().use { input.copyTo(it, COPY_BYTES) } }
        check(unfinished.renameTo(file)) { "$name could not be put in place" }
    }
    return file
}
