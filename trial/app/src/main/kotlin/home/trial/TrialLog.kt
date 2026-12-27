package io.github.schotjechrisman.aiohome.trial

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Context
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** What must outlive the app: how it ended, and how long it took to come back. */
class TrialLog(private val context: Context) {
    private val kept = context.getSharedPreferences("trial", Context.MODE_PRIVATE)

    val ends: List<String> get() = lines(ENDS)

    fun times(kind: String): List<Long> = lines(kind).map(String::toLong)

    fun addTime(kind: String, milliseconds: Long) = add(kind, listOf(milliseconds.toString()))

    /** Android keeps only the newest ends, and the voice ends itself many times a day, which is as it should be. */
    fun keepNewEnds() {
        val last = kept.getLong(NEWEST_END, 0)
        val new = context.getSystemService(ActivityManager::class.java)
            .getHistoricalProcessExitReasons(context.packageName, 0, 0)
            .filter { it.timestamp > last && !it.processName.endsWith(":phoenix") }
            .sortedBy { it.timestamp }
        if (new.isEmpty()) return
        add(ENDS, new.filterNot(::isVoiceGoingToRest).map(::describe))
        kept.edit().putLong(NEWEST_END, new.last().timestamp).apply()
    }

    private fun isVoice(end: ApplicationExitInfo) = end.processName.endsWith(":voice")

    private fun isVoiceGoingToRest(end: ApplicationExitInfo) =
        isVoice(end) && end.reason == ApplicationExitInfo.REASON_EXIT_SELF

    private fun describe(end: ApplicationExitInfo): String {
        val time = SimpleDateFormat("dd MMM HH:mm", Locale.ENGLISH).format(Date(end.timestamp))
        val part = if (isVoice(end)) "voice" else "home"
        return "$time $part: ${nameOf(end.reason)}, ${end.pss / 1024} MB ${end.description.orEmpty().replace('\n', ' ')}"
    }

    private fun nameOf(reason: Int): String = when (reason) {
        ApplicationExitInfo.REASON_EXIT_SELF -> "ended itself"
        ApplicationExitInfo.REASON_LOW_MEMORY -> "closed for lack of memory"
        ApplicationExitInfo.REASON_CRASH -> "crash"
        ApplicationExitInfo.REASON_CRASH_NATIVE -> "crash in a library"
        ApplicationExitInfo.REASON_ANR -> "did not respond"
        ApplicationExitInfo.REASON_SIGNALED -> "killed"
        ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE -> "used too much"
        ApplicationExitInfo.REASON_USER_REQUESTED -> "closed by Chris or an update"
        else -> "reason $reason"
    }

    private fun lines(name: String) = kept.getString(name, "").orEmpty().lines().filter(String::isNotEmpty)

    private fun add(name: String, new: List<String>) =
        kept.edit().putString(name, (lines(name) + new).takeLast(MOST).joinToString("\n")).apply()

    companion object {
        const val FROM_APP = "from another app"
        const val FROM_LOCK = "from the lock screen"
        const val FROM_NOTHING = "started again from nothing"
        private const val ENDS = "ends"
        private const val NEWEST_END = "newest end"
        private const val MOST = 100
    }
}
