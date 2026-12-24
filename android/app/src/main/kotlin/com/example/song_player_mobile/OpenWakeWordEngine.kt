package com.example.song_player_mobile

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.util.Log
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer

/**
 * High-performance on-device wake-word detection engine powered by openWakeWord & ONNX Runtime.
 * Runs 100% offline and locally without sending any audio over the network.
 */
class OpenWakeWordEngine(
    melModelBytes: ByteArray,
    embModelBytes: ByteArray,
    wwModelBytes: ByteArray
) {
    companion object {
        private const val TAG = "OpenWakeWordEngine"
        const val CHUNK_SAMPLES = 1280 // 80ms at 16kHz
        const val HISTORY_SAMPLES = 480 // 30ms lookback for smooth STFT mel windows
        const val TOTAL_MEL_INPUT_SAMPLES = CHUNK_SAMPLES + HISTORY_SAMPLES // 1760 samples -> 8 mel frames
        const val NUM_MELS = 32
        const val EMB_WINDOW_SIZE = 76 // 76 mel frames (~775ms)
        const val EMB_STEP_SIZE = 8    // 8 mel frames (80ms)
        const val EMB_FEATURES = 96
        const val WW_FEATURES = 16    // 16 embedding vectors (~1.28s)
        const val DEFAULT_THRESHOLD = 0.5f
        const val DEFAULT_TRIGGER_LEVEL = 2 // Consecutive frames required
    }

    private val env: OrtEnvironment = OrtEnvironment.getEnvironment()
    private val melSession: OrtSession
    private val embSession: OrtSession
    private val wwSession: OrtSession
    private val wakeInput: String

    @Volatile
    private var isClosed = false

    // Pre-allocated buffers for zero-allocation streaming loop
    private val sampleHistory = FloatArray(HISTORY_SAMPLES)
    private var hasHistory = false

    // Mel buffer: 76 frames of 32 bins = 2432 floats
    private val melBuffer = FloatArray(EMB_WINDOW_SIZE * NUM_MELS) { 2.0f }
    private var melFramesAvailable = 0

    // Feature buffer: 16 embeddings of 96 floats = 1536 floats
    private val featureBuffer = FloatArray(WW_FEATURES * EMB_FEATURES)
    private var featuresAvailable = 0

    // Native direct FloatBuffers for ONNX Tensor inputs (MUST be direct ByteBuffers for ONNX Runtime)
    private val melInputFloatBuffer: FloatBuffer = ByteBuffer
        .allocateDirect(TOTAL_MEL_INPUT_SAMPLES * 4)
        .order(ByteOrder.nativeOrder())
        .asFloatBuffer()

    private val embInputFloatBuffer: FloatBuffer = ByteBuffer
        .allocateDirect(EMB_WINDOW_SIZE * NUM_MELS * 4)
        .order(ByteOrder.nativeOrder())
        .asFloatBuffer()

    private val wwInputFloatBuffer: FloatBuffer = ByteBuffer
        .allocateDirect(WW_FEATURES * EMB_FEATURES * 4)
        .order(ByteOrder.nativeOrder())
        .asFloatBuffer()

    // Tensor shape definitions
    private val melShape = longArrayOf(1, TOTAL_MEL_INPUT_SAMPLES.toLong())
    private val embShape = longArrayOf(1, EMB_WINDOW_SIZE.toLong(), NUM_MELS.toLong(), 1)
    private val wwShape = longArrayOf(1, WW_FEATURES.toLong(), EMB_FEATURES.toLong())

    // Debouncing and cooldown counters
    private var activationCount = 0
    private var lastProbability = 0.0f

    init {
        OrtSession.SessionOptions().use { options ->
            options.setIntraOpNumThreads(1)
            options.setInterOpNumThreads(1)
            options.setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
            melSession = env.createSession(melModelBytes, options)
            embSession = env.createSession(embModelBytes, options)
            wwSession = env.createSession(wwModelBytes, options)
        }
        wakeInput = wwSession.inputNames.single()
        Log.i(TAG, "OpenWakeWordEngine initialized successfully with all 3 ONNX models.")
    }

    // Prime both sliding windows with actual silence features before opening the
    // mic. Otherwise the first ~2 seconds after every restart go unclassified.
    @Synchronized
    fun prepareForListening() {
        resetState()
        val silence = ShortArray(CHUNK_SAMPLES)
        val chunksToFirstEmbedding = (EMB_WINDOW_SIZE + EMB_STEP_SIZE - 1) / EMB_STEP_SIZE
        // One chunk short of a full classifier window. The next chunk is live.
        repeat(chunksToFirstEmbedding + WW_FEATURES - 2) { processChunk(silence) }
    }

    /**
     * Process 1280 samples of 16-bit PCM audio (80ms at 16kHz).
     * Returns true when the selected wake phrase is detected with confidence.
     */
    @Synchronized
    fun processChunk(pcm16: ShortArray, threshold: Float = DEFAULT_THRESHOLD): Boolean {
        if (isClosed) return false
        if (pcm16.size < CHUNK_SAMPLES) return false

        // 1. Prepare 1760 samples (480 historical + 1280 current)
        melInputFloatBuffer.clear()
        if (hasHistory) {
            for (i in 0 until HISTORY_SAMPLES) {
                melInputFloatBuffer.put(sampleHistory[i])
            }
        } else {
            for (i in 0 until HISTORY_SAMPLES) {
                melInputFloatBuffer.put(0.0f)
            }
            hasHistory = true
        }

        // Copy new 1280 samples as Float values (-32768f to 32767f)
        for (i in 0 until CHUNK_SAMPLES) {
            val sampleVal = pcm16[i].toFloat()
            melInputFloatBuffer.put(sampleVal)
            // Save last 480 samples for next iteration history
            if (i >= CHUNK_SAMPLES - HISTORY_SAMPLES) {
                sampleHistory[i - (CHUNK_SAMPLES - HISTORY_SAMPLES)] = sampleVal
            }
        }
        melInputFloatBuffer.rewind()

        // 2. Run Melspectrogram model
        var melTensor: OnnxTensor? = null
        var melResult: OrtSession.Result? = null
        try {
            if (isClosed) return false
            melTensor = OnnxTensor.createTensor(env, melInputFloatBuffer, melShape)
            melResult = melSession.run(mapOf("input" to melTensor))

            // rawMelOut shape is [1, 1, 8, 32]
            // Extract and apply openWakeWord formula: (mel / 10.0f) + 2.0f
            val newMels = FloatArray(8 * NUM_MELS)
            val melTensorOut = melResult.get(0) as? OnnxTensor
            if (melTensorOut != null) {
                val outBuf = melTensorOut.floatBuffer
                val count = minOf(outBuf.remaining(), 8 * NUM_MELS)
                outBuf.get(newMels, 0, count)
                for (i in 0 until count) {
                    newMels[i] = (newMels[i] / 10.0f) + 2.0f
                }
            } else {
                val rawMelOut = melResult.get(0).value
                var idx = 0
                if (rawMelOut is Array<*>) {
                    val b0 = rawMelOut.firstOrNull() as? Array<*>
                    val b1 = b0?.firstOrNull() as? Array<*>
                    if (b1 != null) {
                        for (frame in b1) {
                            val bins = frame as? FloatArray ?: continue
                            for (bin in bins) {
                                if (idx < newMels.size) {
                                    newMels[idx++] = (bin / 10.0f) + 2.0f
                                }
                            }
                        }
                    }
                }
            }

            // Shift existing melBuffer left by 8 frames (8 * 32 = 256 floats) and append new 8 frames
            val shiftFloats = EMB_STEP_SIZE * NUM_MELS
            System.arraycopy(melBuffer, shiftFloats, melBuffer, 0, (EMB_WINDOW_SIZE - EMB_STEP_SIZE) * NUM_MELS)
            System.arraycopy(newMels, 0, melBuffer, (EMB_WINDOW_SIZE - EMB_STEP_SIZE) * NUM_MELS, shiftFloats)
            melFramesAvailable = (melFramesAvailable + EMB_STEP_SIZE).coerceAtMost(EMB_WINDOW_SIZE)

        } catch (e: Exception) {
            Log.e(TAG, "Error in melspectrogram inference: ${e.message}")
            return false
        } finally {
            try { melTensor?.close() } catch (_: Exception) {}
            try { melResult?.close() } catch (_: Exception) {}
        }

        // Wait until we have enough mel history (76 frames)
        if (melFramesAvailable < EMB_WINDOW_SIZE) {
            return false
        }

        // 3. Run Embedding model
        embInputFloatBuffer.clear()
        embInputFloatBuffer.put(melBuffer)
        embInputFloatBuffer.rewind()

        val newEmbedding = FloatArray(EMB_FEATURES)
        var embTensor: OnnxTensor? = null
        var embResult: OrtSession.Result? = null
        try {
            if (isClosed) return false
            embTensor = OnnxTensor.createTensor(env, embInputFloatBuffer, embShape)
            embResult = embSession.run(mapOf("input_1" to embTensor))

            // rawEmbOut shape is [1, 1, 1, 96]
            val embTensorOut = embResult.get(0) as? OnnxTensor
            if (embTensorOut != null) {
                val outBuf = embTensorOut.floatBuffer
                val count = minOf(outBuf.remaining(), EMB_FEATURES)
                outBuf.get(newEmbedding, 0, count)
            } else {
                val rawEmbOut = embResult.get(0).value
                if (rawEmbOut is Array<*>) {
                    val b0 = rawEmbOut.firstOrNull() as? Array<*>
                    val b1 = b0?.firstOrNull() as? Array<*>
                    val b2 = b1?.firstOrNull() as? FloatArray
                    if (b2 != null) {
                        System.arraycopy(b2, 0, newEmbedding, 0, minOf(b2.size, EMB_FEATURES))
                    }
                }
            }

            // Shift featureBuffer left by 1 embedding (96 floats) and append new embedding
            System.arraycopy(featureBuffer, EMB_FEATURES, featureBuffer, 0, (WW_FEATURES - 1) * EMB_FEATURES)
            System.arraycopy(newEmbedding, 0, featureBuffer, (WW_FEATURES - 1) * EMB_FEATURES, EMB_FEATURES)
            featuresAvailable = (featuresAvailable + 1).coerceAtMost(WW_FEATURES)

        } catch (e: Exception) {
            Log.e(TAG, "Error in embedding inference: ${e.message}")
            return false
        } finally {
            try { embTensor?.close() } catch (_: Exception) {}
            try { embResult?.close() } catch (_: Exception) {}
        }

        // Wait until we have enough feature history (16 embeddings)
        if (featuresAvailable < WW_FEATURES) {
            return false
        }

        // 4. Run selected wake-word ONNX Model
        wwInputFloatBuffer.clear()
        wwInputFloatBuffer.put(featureBuffer)
        wwInputFloatBuffer.rewind()

        var detected = false
        var wwTensor: OnnxTensor? = null
        var wwResult: OrtSession.Result? = null
        try {
            if (isClosed) return false
            wwTensor = OnnxTensor.createTensor(env, wwInputFloatBuffer, wwShape)
            wwResult = wwSession.run(mapOf(wakeInput to wwTensor))

            // rawWwOut shape is [1, 1]
            var prob = 0.0f
            val wwTensorOut = wwResult.get(0) as? OnnxTensor
            if (wwTensorOut != null) {
                val outBuf = wwTensorOut.floatBuffer
                if (outBuf.hasRemaining()) {
                    prob = outBuf.get()
                }
            } else {
                val rawWwOut = wwResult.get(0).value
                if (rawWwOut is Array<*>) {
                    val b0 = rawWwOut.firstOrNull() as? FloatArray
                    if (b0 != null && b0.isNotEmpty()) {
                        prob = b0[0]
                    }
                }
            }
            lastProbability = prob

            // A short word can peak in just one 80 ms window. Accept strong
            // peaks immediately, or require two adjacent moderate scores.
            val peak = when {
                threshold < DEFAULT_THRESHOLD -> 0.5f
                threshold == DEFAULT_THRESHOLD -> 0.85f
                else -> Float.POSITIVE_INFINITY
            }
            activationCount = if (prob >= threshold) activationCount + 1 else 0
            detected = prob >= peak || activationCount >= DEFAULT_TRIGGER_LEVEL
            if (detected) resetState()
        } catch (e: Exception) {
            Log.e(TAG, "Error in jarvis wake word inference: ${e.message}")
        } finally {
            try { wwTensor?.close() } catch (_: Exception) {}
            try { wwResult?.close() } catch (_: Exception) {}
        }

        return detected
    }

    fun getLastProbability(): Float = lastProbability

    /**
     * Resets internal audio history and sliding window state.
     * Called during cooldown or after wake word detection.
     */
    @Synchronized
    fun resetState() {
        hasHistory = false
        sampleHistory.fill(0.0f)
        melBuffer.fill(2.0f)
        melFramesAvailable = 0
        featureBuffer.fill(0.0f)
        featuresAvailable = 0
        activationCount = 0
        lastProbability = 0.0f
    }

    /**
     * Releases all ONNX runtime sessions and environment resources.
     */
    @Synchronized
    fun close() {
        if (isClosed) return
        isClosed = true
        try {
            melSession.close()
            embSession.close()
            wwSession.close()
        } catch (e: Exception) {
            Log.e(TAG, "Error closing ONNX sessions: ${e.message}")
        }
    }
}
