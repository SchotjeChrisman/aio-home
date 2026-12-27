package io.github.schotjechrisman.aiohome.trial

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import io.github.schotjechrisman.aiohome.voice.Measurement

/** Keeps what was measured and seen, as text for Chris to copy. */
class TrialReport(private val context: Context) {
    val log = TrialLog(context)
    private val measured = mutableListOf<String>()
    private val frames = linkedMapOf<String, MutableList<Double>>()
    private val conversation = mutableListOf<String>()
    private var themeChanges = 0

    fun startMeasuring() {
        measured.clear()
        frames.clear()
    }

    fun addMeasured(line: String) {
        measured += line
    }

    fun addFrames(during: String, framesASecond: Double) {
        frames.getOrPut(during) { mutableListOf() } += framesASecond
    }

    fun addConversation(line: String) {
        conversation += line
    }

    fun addThemeChange() {
        themeChanges++
    }

    fun text(): String = buildList {
        log.keepNewEnds()
        add("AIO Home trial ${version()}, ${Build.MODEL}, Android ${Build.VERSION.RELEASE} (${Build.VERSION.INCREMENTAL})")
        add("Home process: ${Measurement.memoryOfThisProcess()}")
        add(freeMemory())
        add("Seconds until the tiger was there:")
        listOf(TrialLog.FROM_APP, TrialLog.FROM_LOCK, TrialLog.FROM_NOTHING).forEach { add("  $it: ${summary(log.times(it))}") }
        add("Light and dark changed $themeChanges times since the last start")
        frames.forEach { (during, counts) ->
            add("Tiger, $during: %.0f frames/s, lowest %.0f (%d counts)".format(counts.average(), counts.min(), counts.size))
        }
        addAll(measured)
        add("Conversations since the last start:")
        addAll(conversation.takeLast(MOST_LINES).ifEmpty { listOf("  none") })
        add("Unexpected ends of the app:")
        addAll(log.ends.takeLast(MOST_LINES).map { "  $it" }.ifEmpty { listOf("  none") })
    }.joinToString("\n")

    private fun version() = context.packageManager.getPackageInfo(context.packageName, 0).versionName

    private fun summary(times: List<Long>): String {
        if (times.isEmpty()) return "not yet"
        val sorted = times.sorted()
        return "mostly %.1f, longest %.1f (%d times)".format(sorted[sorted.size / 2] / 1000f, sorted.last() / 1000f, sorted.size)
    }

    private fun freeMemory(): String {
        val memory = ActivityManager.MemoryInfo()
        context.getSystemService(ActivityManager::class.java).getMemoryInfo(memory)
        return "Phone: %d of %d MB free, short of memory: %b".format(memory.availMem shr 20, memory.totalMem shr 20, memory.lowMemory)
    }

    private companion object {
        const val MOST_LINES = 60
    }
}
