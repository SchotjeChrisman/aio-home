package io.github.schotjechrisman.aiohome.voice

import android.content.Context
import android.util.Log
import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.Conversation
import com.google.ai.edge.litertlm.ConversationConfig
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.LiteRtLmJniException
import com.google.ai.edge.litertlm.Message
import com.google.ai.edge.litertlm.MessageCallback
import java.io.File
import java.util.concurrent.CancellationException
import java.util.concurrent.CountDownLatch

/** Thinks up the answers with a small language model on the phone. Knows only the current conversation. */
class Thinking(context: Context) : AutoCloseable {
    private val engine: Engine
    private var conversation: Conversation? = null

    /** The part of the phone it runs on. */
    val place: String

    init {
        val model = modelFile(context)
        val onGraphicsChip = runCatching { start(model, Backend.GPU(), context) }
            .onFailure { Log.w(TAG, "not on the graphics chip", it) }
            .getOrNull()
        engine = onGraphicsChip ?: start(model, Backend.CPU(), context)
        place = if (onGraphicsChip != null) "graphics chip" else "processor"
    }

    fun startAfresh() {
        // Nobody may cancel a closed one meanwhile.
        val old = conversation
        conversation = null
        old?.close()
        conversation = engine.createConversation(
            ConversationConfig(
                systemInstruction = Contents.of(CHARACTER),
                extraContext = mapOf("enable_thinking" to false),
                maxOutputToken = LONGEST_ANSWER,
            ),
        )
    }

    /** Gives the answer in bits to [onText], and returns when it is complete or cancelled. */
    fun answer(question: String, onText: (String) -> Unit) {
        val isFull = conversation?.let { it.getTokenCount() > LONGEST_CONVERSATION - ROOM_FOR_A_TURN } ?: true
        if (isFull) startAfresh()
        val current = checkNotNull(conversation)
        val isOver = CountDownLatch(1)
        var failure: Throwable? = null
        current.sendMessageStream(
            question,
            object : MessageCallback {
                override fun onMessage(message: Message) = onText(message.toString())
                override fun onDone() = isOver.countDown()
                override fun onError(throwable: Throwable) {
                    failure = throwable
                    isOver.countDown()
                }
            },
        )
        isOver.await()
        failure?.let { if (it !is CancellationException) throw it }
    }

    fun cancel() {
        conversation?.cancelProcess()
    }

    override fun close() {
        conversation?.close()
        engine.close()
    }

    private fun start(model: File, backend: Backend, context: Context): Engine {
        val engine = Engine(
            EngineConfig(
                modelPath = model.path,
                backend = backend,
                maxNumTokens = LONGEST_CONVERSATION,
                cacheDir = context.cacheDir.path,
            ),
        )
        try {
            engine.initialize()
        } catch (failure: LiteRtLmJniException) {
            engine.close()
            throw failure
        }
        return engine
    }

    /** The engine only reads real files, so the model is copied out of the app once. */
    private fun modelFile(context: Context): File {
        val file = File(context.noBackupFilesDir, "qwen.litertlm")
        context.assets.openFd(MODEL).use { asset ->
            if (file.length() == asset.length) return file
            val unfinished = File(file.path + ".part")
            asset.createInputStream().use { input -> unfinished.outputStream().use { input.copyTo(it, COPY_BYTES) } }
            check(unfinished.renameTo(file)) { "the language model could not be put in place" }
        }
        return file
    }

    private companion object {
        const val TAG = "Thinking"
        const val MODEL = "thinking/qwen.litertlm"
        const val COPY_BYTES = 1 shl 20

        /** In word pieces. */
        const val LONGEST_CONVERSATION = 2048
        const val LONGEST_ANSWER = 120

        /** A spoken question of twenty seconds and its answer. */
        const val ROOM_FOR_A_TURN = 400
        const val CHARACTER =
            "You are a small, friendly plush tiger who lives on Chris's phone. Answer in the language of the last " +
                "message, Dutch or English. Answer in one or two short sentences, as in a spoken conversation, " +
                "without lists or emoji. You cannot do anything on the phone, and you do not know the time, the " +
                "weather or the news; say so when asked."
    }
}
