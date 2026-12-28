package io.github.schotjechrisman.aiohome.screens

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.drawable.AdaptiveIconDrawable
import android.graphics.drawable.Drawable
import kotlin.math.roundToInt

/** Of an adaptive icon only the middle is seen; its layers are this much larger. */
private const val LAYER_SCALE = 1.5f

/** An old icon has no room around it, so it gets some. */
private const val OLD_ICON_SCALE = 0.62f
private const val OPAQUE = 255

/**
 * The icon as a shape: only its opacity counts, and whoever draws it picks the colour. Apps bring
 * such a shape for Android's themed icons; for the others it is made from light and dark, as
 * Android's own launcher does.
 */
fun Drawable.inOneColour(size: Int): Bitmap {
    val icon = this as? AdaptiveIconDrawable
    icon?.monochrome?.let { return Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888).draw(it, LAYER_SCALE) }
    val picture = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
    val scale = if (icon == null) OLD_ICON_SCALE else LAYER_SCALE
    picture.eraseColor(if (icon == null) Color.WHITE else Color.BLACK)
    icon?.background?.let { picture.draw(it, scale) }
    val front = if (icon == null) this else icon.foreground
    front?.let { picture.draw(it, scale) }
    val opacities = shapeFrom(picture.brightnesses(), size)
    if (opacities.any { it > 0 }) return picture.withOpacities(opacities)
    // As bright as what is behind it: its outline says it all.
    picture.eraseColor(Color.TRANSPARENT)
    return front?.let { picture.draw(it, scale) } ?: picture
}

/**
 * How opaque each point of a square picture becomes, from how bright it is: the background, which
 * is what the upper and lower edge show, becomes clear, and what differs most from it opaque.
 */
fun shapeFrom(brightnesses: IntArray, width: Int): IntArray {
    val darkest = brightnesses.min()
    val range = brightnesses.max() - darkest
    if (range == 0) return IntArray(brightnesses.size)
    val edges = brightnesses.take(width) + brightnesses.takeLast(width)
    val isBackgroundLight = edges.average() - darkest > range / 2f
    return IntArray(brightnesses.size) {
        val opacity = ((brightnesses[it] - darkest) * OPAQUE.toFloat() / range).roundToInt()
        if (isBackgroundLight) OPAQUE - opacity else opacity
    }
}

private fun Bitmap.draw(drawable: Drawable, scale: Float): Bitmap {
    val margin = (width * (1 - scale) / 2).roundToInt()
    drawable.setBounds(margin, margin, width - margin, height - margin)
    drawable.draw(Canvas(this))
    return this
}

private fun Bitmap.brightnesses(): IntArray {
    val pixels = IntArray(width * height)
    getPixels(pixels, 0, width, 0, 0, width, height)
    return IntArray(pixels.size) { (Color.luminance(pixels[it]) * OPAQUE).roundToInt() }
}

private fun Bitmap.withOpacities(opacities: IntArray): Bitmap {
    setPixels(IntArray(opacities.size) { opacities[it] shl 24 }, 0, width, 0, 0, width, height)
    return this
}
