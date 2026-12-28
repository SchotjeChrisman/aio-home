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
import android.view.WindowManager
import android.widget.FrameLayout
import androidx.activity.BackEventCompat
import androidx.activity.OnBackPressedCallback
import androidx.activity.result.contract.ActivityResultContracts.RequestPermission
import androidx.core.view.WindowCompat
import androidx.core.view.isVisible
import androidx.fragment.app.FragmentActivity
import io.github.schotjechrisman.aiohome.screens.AppScreens
import io.github.schotjechrisman.aiohome.screens.ScreensListener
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

/** The home screen: the tiger, with the screens that Flutter draws over it. */
class HomeActivity : FragmentActivity(), GodotHost, TigerListener, ScreensListener, TrialActions {
    private val clock = Handler(Looper.getMainLooper())
    private val report by lazy { TrialReport(this) }
    private val voice by lazy { VoiceLink(this, ::onVoice, ::onVoiceLost) }
    private lateinit var tiger: GodotFragment
    private lateinit var layers: HomeLayers
    private lateinit var screens: AppScreens
    private lateinit var panel: TrialPanel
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
        if (isAllowed) startTalking() else screens.say("The tiger cannot hear without the microphone.")
    }
    private val askForMicrophoneToMeasure = registerForActivityResult(RequestPermission()) { isAllowed ->
        if (isAllowed) startMeasuring()
    }
    private val askForContacts = registerForActivityResult(RequestPermission()) { screens.readContactsAgain() }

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
        panel = TrialPanel(this, this)
        layers = HomeLayers(this, tigerFrame, screensFrame, panel)
        setContentView(layers)

        tiger = GodotFragment()
        supportFragmentManager.beginTransaction().replace(R.id.tiger, tiger).commitNowAllowingStateLoss()
        screens = AppScreens(this, screensFrame, this)
        onBackPressedDispatcher.addCallback(
            this,
            object : OnBackPressedCallback(true) {
                // There is nothing behind the home screen.
                override fun handleOnBackPressed() {
                    if (panel.isVisible) panel.isVisible = false else screens.goBack()
                }

                override fun handleOnBackProgressed(backEvent: BackEventCompat) {
                    if (!panel.isVisible) screens.moveBack(backEvent.progress)
                }

                override fun handleOnBackCancelled() = screens.cancelBack()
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
        if (talkState != TalkState.OVER) stopTalking()
        screens.leave()
    }

    override fun onResume() {
        super.onResume()
        clock.post(noteBeingInFront)
    }

    override fun onDestroy() {
        voice.letGo()
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (!intent.hasCategory(Intent.CATEGORY_HOME)) return
        if (panel.isVisible) panel.isVisible = false else if (isInFront) screens.goHome()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (newConfig.isNightModeActive != isNightShown) report.addThemeChange()
        isNightShown = newConfig.isNightModeActive
        followTheme()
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
        panel.isVisible = false
        screens.say("Measuring. Please leave the phone alone, and be quiet.")
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        bridge?.keepMoving(true)
        clock.postDelayed({ voice.send(VoiceCommand.MEASURE) }, MOVING_ALONE)
    }

    private fun stopMeasuring(message: String) {
        isMeasuring = false
        bridge?.keepMoving(false)
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        screens.say("")
        clock.postDelayed(endVoice, QUIET_WHILE)
        report.addMeasured(message)
        panel.open()
    }

    override fun onMicrophone() {
        if (isMeasuring) return
        screens.say("")
        when {
            talkState != TalkState.OVER -> stopTalking()
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED -> startTalking()
            else -> askForMicrophone.launch(Manifest.permission.RECORD_AUDIO)
        }
    }

    private fun startTalking() {
        // The voice forgets this every time its process ends.
        voice.send(VoiceCommand.USE_ROUTE, route.name)
        voice.send(VoiceCommand.START)
        // The first time it takes seconds before the voice answers.
        show(TalkState.STARTING)
    }

    private fun stopTalking() {
        voice.send(VoiceCommand.STOP)
        screens.say("")
        show(TalkState.OVER)
    }

    override fun onAskTiger(question: String) {
        if (isMeasuring) return
        screens.say("…")
        clock.removeCallbacks(endVoice)
        report.addConversation("Typed: $question")
        voice.send(VoiceCommand.ASK, question)
        show(TalkState.THINKING)
    }

    private fun onVoice(event: VoiceEvent, data: Bundle) {
        when (event) {
            VoiceEvent.STATE -> show(TalkState.valueOf(data.getString(VALUE)!!))
            VoiceEvent.HEARD -> {
                screens.say("")
                report.addConversation("Heard: ${data.getString(VALUE)}")
            }
            VoiceEvent.ANSWERED -> report.addConversation("Tiger: ${data.getString(VALUE)}")
            VoiceEvent.ANSWER -> screens.say(data.getString(VALUE)!!.trim())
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
        screens.say("The tiger lost its voice. Tap the button to try again.")
    }

    private fun show(state: TalkState) {
        talkState = state
        screens.show(state)
        if (isMeasuring) return
        bridge?.askMood(
            when (state) {
                TalkState.OVER -> ""
                TalkState.STARTING, TalkState.LISTENING -> "curious"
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

    override fun onOpenTrial() = panel.open()

    override fun onAskForContacts() {
        if (checkSelfPermission(Manifest.permission.READ_CONTACTS) != PackageManager.PERMISSION_GRANTED) {
            askForContacts.launch(Manifest.permission.READ_CONTACTS)
        }
    }

    override fun onShareTouches(height: Float) {
        layers.sharedHeight = height
    }

    override fun onTakeTouch() = layers.takeTouchFromTiger(SystemClock.uptimeMillis())

    private fun followTheme() {
        bridge?.changeBackground(getColor(R.color.background))
        window.decorView.setBackgroundColor(getColor(R.color.background))
        val isLight = resources.getBoolean(R.bool.is_light)
        WindowCompat.getInsetsController(window, window.decorView).apply {
            isAppearanceLightStatusBars = isLight
            isAppearanceLightNavigationBars = isLight
        }
        panel.followTheme()
    }

    private companion object {
        /** In milliseconds. */
        const val MOVING_ALONE = 10_000L
        const val QUIET_WHILE = 60_000L

        var hasTigerStarted = false
    }
}
