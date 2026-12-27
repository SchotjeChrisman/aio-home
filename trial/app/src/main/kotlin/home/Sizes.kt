package io.github.schotjechrisman.aiohome

import android.content.Context

fun Context.dp(size: Int): Int = (size * resources.displayMetrics.density).toInt()
