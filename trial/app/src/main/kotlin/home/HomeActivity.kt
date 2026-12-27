package io.github.schotjechrisman.aiohome

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.os.SystemClock
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.TextView
import androidx.activity.OnBackPressedCallback
import androidx.activity.result.contract.ActivityResultContracts.RequestPermission
import androidx.core.view.WindowCompat
import androidx.fragment.app.FragmentActivity
import io.github.schotjechrisman.aiohome.screens.AppScreen
import io.github.schotjechrisman.aiohome.screens.AppScreens
import io.github.schotjechrisman.aiohome.tiger.TigerBridge
import io.github.schotjechrisman.aiohome.tiger.TigerListener
import io.github.schotjechrisman.aiohome.trial.TrialActions
import io.github.schotjechrisman.aiohome.trial.TrialLog
import io.github.schotjechrisman.aiohome.trial.TrialPanel
import io.github.schotjechrisman.aiohome.trial.TrialReport
import io.github.schotjechrisman.aiohome.voice.Route
import io.github.schotjechrisman.aiohome.voice.TalkState
import io.github.schotjechrisman.aiohome.voice.VoiceCommand
import io.github.schotjechrisman.aiohome.voice.VoiceEvent
import io.github.schotjechrisman.aiohome.voice.VoiceLink
import io.github.schotjechrisman.aiohome.voice.VoiceService.Companion.VALUE
import org.godotengine.godot.Godot
import org.godotengine.godot.GodotFragment
import org.godotengine.godot.GodotHost
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.utils.ProcessPhoenix
import kotlin.system.exitProcess

/** The home screen: the tiger, with the mic button and AIO's screens over it. */
class HomeActivity : FragmentActivity(), GodotHost, TigerListener, TrialActions {
    private val clock = Handler(Looper.getMainLooper())
    private val swipes = SwipeReader()
    private val report by lazy { TrialReport(this) }
    private val voice by lazy { VoiceLink(this, ::onVoice, ::onVoiceLost) }
    private lateinit var tiger: GodotFragment
    private lateinit var controls: HomeControls
    private lateinit var screens: AppScreens
    private lateinit var panel: TrialPanel
    private lateinit var trialButton: TextView
    private var bridge: TigerBridge? = null
    private var talkState = TalkState.OVER
    private var isMeasuring = false
    private var isModelThinking = false
    private var isFirstCountOfPhase = true
    private var route = Route.MEDIA
    private var isNightShown = false
    private var cameFrom = TrialLog.FROM_NOTHING
    private var isInFront = false
    private var startedAt = 0L
    private var isWaitingForTiger = true

    private val askForMicrophone = registerForActivityResult(RequestPermission()) { isAllowed ->
        if (isAllowed) startTalking() else controls.say("The tiger cannot hear without the microphone.")
    }
    private val askForMicrophoneToMeasure = registerForActivityResult(RequestPermission()) { isAllowed ->
        if (isAllowed) startMeasuring()
    }
    private val askForContacts = registerForActivityResult(RequestPermission()) {}

    override fun onCreate(savedInstanceState: Bundle?) {
        // What Android kept of an earlier run cannot be put back: Godot starts afresh.
        super.onCreate(null)
        if (hasTigerStarted) {
            startOver()
            return
        }
        hasTigerStarted = true
        report.log.keepNewEnds()
        isNightShown = resources.configuration.isNightModeActive
        WindowCompat.setDecorFitsSystemWindows(window, false)
        val tigerFrame = FrameLayout(this).apply { id = R.id.tiger }
        val screensFrame = FrameLayout(this).apply { id = R.id.screens }
        controls = HomeControls(this, ::onMicrophone)
        panel = TrialPanel(this, this)
        trialButton = TextView(this).apply {
            text = "Trial"
            setPadding(dp(16), dp(12), dp(16), dp(12))
            setOnClickListener { panel.open() }
        }
        val root = FrameLayout(this)
        root.addView(tigerFrame)
        root.addView(controls)
        root.addView(
            trialButton,
            FrameLayout.LayoutParams(FrameLayout.LayoutParams.WRAP_CONTENT, FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.TOP or Gravity.END)
                .apply { topMargin = dp(40) },
        )
        root.addView(screensFrame)
        root.addView(panel)
        setContentView(root)

        tiger = GodotFragment()
        supportFragmentManager.beginTransaction().replace(R.id.tiger, tiger).commitNowAllowingStateLoss()
        screens = AppScreens(this, screensFrame, ::askByText)
        onBackPressedDispatcher.addCallback(
            this,
            object : OnBackPressedCallback(true) {
                // There is nothing behind the home screen.
                override fun handleOnBackPressed() = closeEverything()
            },
        )
    }

    override fun onStart() {
        super.onStart()
        startedAt = if (cameFrom == TrialLog.FROM_NOTHING) Process.getStartElapsedRealtime() else SystemClock.elapsedRealtime()
        isWaitingForTiger = true
    }

    override fun onStop() {
        super.onStop()
        clock.removeCallbacks(noteBeingInFront)
        isInFront = false
        cameFrom = if (getSystemService(PowerManager::class.java).isInteractive) TrialLog.FROM_APP else TrialLog.FROM_LOCK
        if (talkState != TalkState.OVER) voice.send(VoiceCommand.STOP)
    }

    override fun onResume() {
        super.onResume()
        clock.post(noteBeingInFront)
    }

    override fun onDestroy() {
        voice.letGo()
        super.onDestroy()
    }

    /** The home gesture while already at home opens the app list. */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (screens.shown != AppScreen.NONE || panel.visibility == View.VISIBLE) {
            closeEverything()
        } else if (isInFront && intent.hasCategory(Intent.CATEGORY_HOME)) {
            screens.show(AppScreen.APPS)
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (newConfig.isNightModeActive != isNightShown) report.addThemeChange()
        isNightShown = newConfig.isNightModeActive
        followTheme()
    }

    override fun dispatchTouchEvent(event: MotionEvent): Boolean {
        if (screens.shown == AppScreen.NONE && panel.visibility != View.VISIBLE) readSwipe(event)
        return super.dispatchTouchEvent(event)
    }

    override fun getActivity(): Activity = this

    override fun getGodot(): Godot? = tiger.godot

    override fun getHostPlugins(engine: Godot): Set<GodotPlugin> =
        setOf(bridge ?: TigerBridge(engine, this).also { bridge = it })

    override fun onTigerReady() = followTheme()

    override fun onTigerDrawn() {
        if (!isWaitingForTiger) return
        isWaitingForTiger = false
        report.log.addTime(cameFrom, SystemClock.elapsedRealtime() - startedAt)
    }

    override fun onFramesCounted(framesASecond: Double) {
        if (!isMeasuring) return
        // The first count is partly of the time before.
        if (isFirstCountOfPhase) isFirstCountOfPhase = false
        else report.addFrames(if (isModelThinking) "while the model writes" else "alone or speaking", framesASecond)
    }

    override fun report(): String = report.text()

    override fun onRouteChosen(route: Route) {
        this.route = route
    }

    override fun onMeasure() {
        if (isMeasuring) return
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) startMeasuring()
        else askForMicrophoneToMeasure.launch(Manifest.permission.RECORD_AUDIO)
    }

    private fun startMeasuring() {
        clock.removeCallbacks(endVoice)
        report.startMeasuring()
        isMeasuring = true
        isFirstCountOfPhase = true
        panel.visibility = View.GONE
        controls.say("Measuring. Please leave the phone alone, and be quiet.")
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        bridge?.keepMoving(true)
        clock.postDelayed({ voice.send(VoiceCommand.MEASURE) }, MOVING_ALONE)
    }

    private fun stopMeasuring(message: String) {
        isMeasuring = false
        bridge?.keepMoving(false)
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        controls.say("")
        clock.postDelayed(endVoice, QUIET_WHILE)
        report.addMeasured(message)
        panel.open()
    }

    private fun onMicrophone() {
        if (isMeasuring) return
        controls.say("")
        when {
            talkState != TalkState.OVER -> voice.send(VoiceCommand.STOP)
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED -> startTalking()
            else -> askForMicrophone.launch(Manifest.permission.RECORD_AUDIO)
        }
    }

    private fun startTalking() {
        // The voice forgets this every time its process ends.
        voice.send(VoiceCommand.USE_ROUTE, route.name)
        voice.send(VoiceCommand.START)
    }

    private fun askByText(question: String) {
        if (isMeasuring) return
        controls.say("…")
        clock.removeCallbacks(endVoice)
        report.addConversation("Typed: $question")
        voice.send(VoiceCommand.ASK, question)
    }

    private fun onVoice(event: VoiceEvent, data: Bundle) {
        when (event) {
            VoiceEvent.STATE -> show(TalkState.valueOf(data.getString(VALUE)!!))
            VoiceEvent.HEARD -> {
                controls.say("")
                report.addConversation("Heard: ${data.getString(VALUE)}")
            }
            VoiceEvent.ANSWERED -> report.addConversation("Tiger: ${data.getString(VALUE)}")
            VoiceEvent.ANSWER -> controls.say(data.getString(VALUE)!!.trim())
            VoiceEvent.MOUTH -> bridge?.moveMouth(data.getFloat(VALUE))
            VoiceEvent.FIRST_SOUND -> report.addConversation("  first sound after %.1f s".format(data.getLong(VALUE) / 1000f))
            VoiceEvent.IS_THINKING -> {
                isModelThinking = data.getBoolean(VALUE)
                isFirstCountOfPhase = true
            }
            VoiceEvent.MEASURED -> report.addMeasured(data.getString(VALUE)!!)
            VoiceEvent.MEASURED_ALL -> stopMeasuring("Measured everything.")
        }
    }

    private fun onVoiceLost() {
        report.log.keepNewEnds()
        if (isMeasuring) stopMeasuring("The voice process ended before everything was measured.")
        show(TalkState.OVER)
        controls.say("The tiger lost its voice. Tap the button to try again.")
    }

    private fun show(state: TalkState) {
        talkState = state
        controls.show(state)
        if (isMeasuring) return
        bridge?.askMood(
            when (state) {
                TalkState.OVER -> ""
                TalkState.LISTENING -> "curious"
                TalkState.THINKING -> "thinking"
                TalkState.SPEAKING -> "happy"
            },
        )
        clock.removeCallbacks(endVoice)
        if (state == TalkState.OVER) {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            clock.postDelayed(endVoice, QUIET_WHILE)
        } else {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    private val endVoice = Runnable { voice.letGo() }

    /** The home gesture pauses the screen for a moment before it says so. */
    private val noteBeingInFront = Runnable { isInFront = true }

    /** Android made a second home screen, but Godot starts only once in a process. */
    private fun startOver() {
        if (intent.hasCategory(Intent.CATEGORY_HOME)) exitProcess(0) // Android starts its launcher again by itself.
        ProcessPhoenix.triggerRebirth(this, Intent(this, HomeActivity::class.java))
    }

    private fun readSwipe(event: MotionEvent) {
        val density = resources.displayMetrics.density
        val x = event.x / density
        val y = event.y / density
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> swipes.press(x, y, event.eventTime)
            MotionEvent.ACTION_MOVE -> swipes.move(y)
            MotionEvent.ACTION_UP -> when (swipes.release(x, y, event.eventTime, window.decorView.height / density)) {
                Swipe.DOWN -> openSearch()
                Swipe.UP_FROM_BOTTOM -> screens.show(AppScreen.APPS)
                null -> Unit
            }
        }
    }

    private fun openSearch() {
        screens.show(AppScreen.SEARCH)
        if (checkSelfPermission(Manifest.permission.READ_CONTACTS) != PackageManager.PERMISSION_GRANTED) {
            askForContacts.launch(Manifest.permission.READ_CONTACTS)
        }
    }

    private fun closeEverything() {
        screens.show(AppScreen.NONE)
        panel.visibility = View.GONE
    }

    private fun followTheme() {
        bridge?.changeBackground(getColor(R.color.background))
        window.decorView.setBackgroundColor(getColor(R.color.background))
        val isLight = resources.getBoolean(R.bool.is_light)
        WindowCompat.getInsetsController(window, window.decorView).apply {
            isAppearanceLightStatusBars = isLight
            isAppearanceLightNavigationBars = isLight
        }
        trialButton.setTextColor(getColor(R.color.text))
        controls.followTheme()
        controls.show(talkState)
        panel.followTheme()
    }

    private companion object {
        /** In milliseconds. */
        const val MOVING_ALONE = 10_000L
        const val QUIET_WHILE = 60_000L

        var hasTigerStarted = false
    }
}
