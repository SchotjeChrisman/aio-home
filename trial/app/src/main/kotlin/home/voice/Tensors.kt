package io.github.schotjechrisman.aiohome.voice

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import java.nio.FloatBuffer
import java.nio.LongBuffer

internal fun OrtEnvironment.tensorOf(numbers: FloatArray, vararg shape: Long): OnnxTensor =
    OnnxTensor.createTensor(this, FloatBuffer.wrap(numbers), shape)

internal fun OrtEnvironment.rowOf(numbers: LongArray): OnnxTensor =
    OnnxTensor.createTensor(this, LongBuffer.wrap(numbers), longArrayOf(1, numbers.size.toLong()))

internal fun FloatBuffer.toArray() = FloatArray(remaining()).also(::get)
