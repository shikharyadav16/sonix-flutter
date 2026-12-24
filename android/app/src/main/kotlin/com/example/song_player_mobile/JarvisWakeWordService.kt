package com.example.song_player_mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.IBinder
import android.os.Process
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import io.flutter.FlutterInjector
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.random.Random

/**
 * Android Foreground Service for continuous local Jarvis wake-word detection.
 * Operates offline in the background without sending any microphone data to external servers.
 */
class JarvisWakeWordService : Service() {

    companion object {
        private const val TAG = "JarvisWakeWordService"
        private const val NOTIFICATION_ID = 2001
        private const val CHANNEL_ID = "jarvis_wakeword_service_channel"
        private const val COOLDOWN_DURATION_MS = 1500L // Recording is already paused throughout the command.

        val GREETING_FILES = listOf(
            "greeting_1.mp3",
            "greeting_2.mp3",
            "greeting_3.mp3",
            "greeting_4.mp3",
            "greeting_5.mp3",
            "greeting_6.mp3"
        )

        @Volatile
        var isServiceRunning: Boolean = false
            private set

        @Volatile
        var isListening: Boolean = false
            private set

        @Volatile
        var isSpeaking: Boolean = false
            private set

        @Volatile
        var instance: JarvisWakeWordService? = null
            private set

        interface Listener {
            fun onWakeWordDetected(greeting: String)
            fun onGreetingComplete(greeting: String)
            fun onStatusChanged(status: String)
        }

        @Volatile
        var listener: Listener? = null
    }

    private enum class Phrase(val label: String, val asset: String) {
        ALEXA("Alexa", "alexa"),
        MYCROFT("Hey Mycroft", "hey_mycroft"),
        JARVIS("Hey Jarvis", "jarvis")
    }

    @Volatile private var phrase = Phrase.ALEXA
    @Volatile private var threshold = OpenWakeWordEngine.DEFAULT_THRESHOLD
    private var engine: OpenWakeWordEngine? = null
    private var audioRecord: AudioRecord? = null
    private var audioThread: Thread? = null
    private val shouldStop = AtomicBoolean(false)

    private var lastTriggerTime: Long = 0L

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
        Log.i(TAG, "JarvisWakeWordService onCreate")
        try {
            createNotificationChannel()
            startForegroundServiceNotification("Starting voice control…")
        } catch (e: Exception) {
            Log.e(TAG, "Failed in onCreate initialization: ${e.message}", e)
        }
    }

    @Synchronized
    fun stopListeningAndReleaseMic() {
        Log.i(TAG, "stopListeningAndReleaseMic: completely stopping wake-word listener and releasing AudioRecord mic")
        isListening = false
        shouldStop.set(true)
        try {
            audioRecord?.apply {
                if (recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                    stop()
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Error stopping audioRecord: ${e.message}")
        }

        try {
            val worker = audioThread
            if (worker != Thread.currentThread()) {
                worker?.interrupt()
                worker?.join(800)
            }
            audioThread = null
        } catch (_: Exception) {}

        try {
            audioRecord?.release()
        } catch (e: Exception) {
            Log.w(TAG, "Error releasing audioRecord: ${e.message}")
        } finally {
            audioRecord = null
        }
        listener?.onStatusChanged("mic_released")
    }

    @Synchronized
    fun restartListening() {
        Log.i(TAG, "restartListening: restarting wake-word audio recording")
        if (!isServiceRunning) return
        isSpeaking = false
        stopListeningAndReleaseMic()
        updateNotification("Starting voice control…")
        startListening()
    }

    fun pauseListening() {
        stopListeningAndReleaseMic()
    }

    fun resumeListening() {
        restartListening()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.i(TAG, "JarvisWakeWordService onStartCommand action=${intent?.action}")
        try {
            val requested = Phrase.values().firstOrNull {
                it.asset == intent?.getStringExtra("phrase")
            } ?: Phrase.ALEXA
            threshold = when (intent?.getStringExtra("sensitivity")) {
                "high" -> 0.15f
                "low" -> 0.75f
                else -> OpenWakeWordEngine.DEFAULT_THRESHOLD
            }
            val changed = phrase != requested
            if (changed && isServiceRunning) {
                stopListeningAndReleaseMic()
                cleanupAudio()
            }
            phrase = requested
            if (!isServiceRunning || changed) {
                isSpeaking = false
                isServiceRunning = true
                listener?.onStatusChanged("starting")
                startListening()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error in onStartCommand: ${e.message}", e)
        }
        return START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        Log.i(TAG, "JarvisWakeWordService onTaskRemoved -> stopping self")
        try {
            stopListeningAndReleaseMic()
            stopSelf()
        } catch (e: Exception) {
            Log.w(TAG, "Error in onTaskRemoved: ${e.message}")
        }
        super.onTaskRemoved(rootIntent)
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Jarvis Wake Word Service",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Listens for the selected wake phrase while Sonix Music is open"
                setShowBadge(false)
            }
            val manager = getSystemService(NotificationManager::class.java)
            manager?.createNotificationChannel(channel)
        }
    }

    private fun startForegroundServiceNotification(contentText: String) {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            this.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = if (launchIntent != null) {
            PendingIntent.getActivity(
                this,
                0,
                launchIntent,
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                } else {
                    PendingIntent.FLAG_UPDATE_CURRENT
                }
            )
        } else {
            null
        }

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Sonix Music Voice Assistant")
            .setContentText(contentText)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)

        if (pendingIntent != null) {
            builder.setContentIntent(pendingIntent)
        }

        val notification: Notification = builder.build()

        try {
            val hasMicPermission = ContextCompat.checkSelfPermission(
                this,
                android.Manifest.permission.RECORD_AUDIO
            ) == PackageManager.PERMISSION_GRANTED

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                // Android 14+ requires RECORD_AUDIO runtime permission for microphone FGS
                if (hasMicPermission) {
                    startForeground(
                        NOTIFICATION_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
                    )
                } else {
                    Log.w(TAG, "RECORD_AUDIO not granted yet; starting standard foreground notification")
                    startForeground(NOTIFICATION_ID, notification)
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (e: Exception) {
            Log.e(TAG, "startForeground with microphone type failed: ${e.message}, attempting generic fallback", e)
            try {
                startForeground(NOTIFICATION_ID, notification)
            } catch (e2: Exception) {
                Log.e(TAG, "Fatal startForeground fallback failure: ${e2.message}", e2)
                stopSelf()
            }
        }
    }

    private fun updateNotification(text: String) {
        try {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
            val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
                this.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = if (launchIntent != null) {
                PendingIntent.getActivity(
                    this,
                    0,
                    launchIntent,
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    } else {
                        PendingIntent.FLAG_UPDATE_CURRENT
                    }
                )
            } else {
                null
            }

            val builder = NotificationCompat.Builder(this, CHANNEL_ID)
                .setContentTitle("Sonix Music Voice Assistant")
                .setContentText(text)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setOngoing(true)
                .setPriority(NotificationCompat.PRIORITY_LOW)

            if (pendingIntent != null) {
                builder.setContentIntent(pendingIntent)
            }

            manager.notify(NOTIFICATION_ID, builder.build())
        } catch (e: Exception) {
            Log.e(TAG, "Failed to update notification: ${e.message}")
        }
    }

    @Synchronized
    private fun startListening() {
        shouldStop.set(false)

        // Ensure any previous listening thread is cleanly terminated before starting a new one
        try {
            if (audioThread != null && audioThread?.isAlive == true) {
                audioThread?.interrupt()
                audioThread?.join(500)
            }
        } catch (_: Exception) {}

        audioThread = Thread {
            Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
            var localRecord: AudioRecord? = null
            try {
                // 1. Initialize ONNX Engine from Assets (kept alive across listen cycles)
                if (engine == null) {
                    Log.i(TAG, "Loading ONNX models from assets...")
                    val melBytes = loadAssetBytes("lib/models/melspectrogram.onnx")
                    val embBytes = loadAssetBytes("lib/models/embedding_model.onnx")
                    val wwBytes = loadAssetBytes("lib/models/${phrase.asset}.onnx")
                    engine = OpenWakeWordEngine(melBytes, embBytes, wwBytes)
                }

                if (shouldStop.get()) return@Thread
                engine?.prepareForListening()
                if (shouldStop.get()) return@Thread

                // Verify microphone permission before touching AudioRecord
                val hasMic = ContextCompat.checkSelfPermission(
                    this@JarvisWakeWordService,
                    android.Manifest.permission.RECORD_AUDIO
                ) == PackageManager.PERMISSION_GRANTED

                if (!hasMic) {
                    Log.w(TAG, "Microphone permission not granted; cannot start AudioRecord")
                    listener?.onStatusChanged("error_permission")
                    return@Thread
                }

                // 2. Setup Native AudioRecord (16000Hz, MONO, 16BIT PCM)
                val sampleRate = 16000
                val channelConfig = AudioFormat.CHANNEL_IN_MONO
                val audioFormat = AudioFormat.ENCODING_PCM_16BIT
                val minBufSize = AudioRecord.getMinBufferSize(sampleRate, channelConfig, audioFormat)
                if (minBufSize <= 0) {
                    Log.e(TAG, "AudioRecord minBufferSize invalid: $minBufSize")
                    listener?.onStatusChanged("error_audio_record")
                    return@Thread
                }

                val bufferSize = (minBufSize * 2).coerceAtLeast(OpenWakeWordEngine.CHUNK_SAMPLES * 2 * 4)

                val record = AudioRecord(
                    MediaRecorder.AudioSource.VOICE_RECOGNITION,
                    sampleRate,
                    channelConfig,
                    audioFormat,
                    bufferSize
                )

                if (record.state != AudioRecord.STATE_INITIALIZED) {
                    Log.e(TAG, "AudioRecord initialization failed!")
                    try { record.release() } catch (_: Exception) {}
                    listener?.onStatusChanged("error_audio_record")
                    return@Thread
                }

                localRecord = record
                audioRecord = record

                record.startRecording()
                isListening = true
                listener?.onStatusChanged("listening")
                updateNotification("Listening for ‘${phrase.label}’")
                Log.i(TAG, "Microphone recording started. Listening for '${phrase.label}'.")

                val chunk = ShortArray(OpenWakeWordEngine.CHUNK_SAMPLES)

                // 3. Audio Inference Loop
                while (!shouldStop.get()) {
                    if (isSpeaking) {
                        try {
                            Thread.sleep(80)
                        } catch (_: InterruptedException) {
                            if (shouldStop.get()) break
                        }
                        continue
                    }

                    var read = 0
                    while (read < OpenWakeWordEngine.CHUNK_SAMPLES && !shouldStop.get() && !isSpeaking) {
                        val result = localRecord.read(chunk, read, OpenWakeWordEngine.CHUNK_SAMPLES - read)
                        if (result > 0) {
                            read += result
                        } else if (result < 0) {
                            if (!isSpeaking && !shouldStop.get()) {
                                Log.w(TAG, "AudioRecord read error: $result")
                            }
                            break
                        }
                    }

                    if (shouldStop.get()) break
                    if (isSpeaking || read < OpenWakeWordEngine.CHUNK_SAMPLES) continue

                    // Feed 1280 samples into openWakeWord engine
                    val detected = engine?.processChunk(chunk, threshold) ?: false

                    if (detected) {
                        Log.i(TAG, "Detected '${phrase.label}' locally")
                        handleWakeWordDetection()
                    }
                }

            } catch (e: Exception) {
                Log.e(TAG, "Exception in audio listening thread: ${e.message}", e)
                if (!shouldStop.get()) listener?.onStatusChanged("error_audio_record")
            } finally {
                if (!shouldStop.get()) stopSelf()
                try {
                    isListening = false
                    localRecord?.apply {
                        if (recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                            stop()
                        }
                        release()
                    }
                    if (audioRecord == localRecord) {
                        audioRecord = null
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Error cleaning up local AudioRecord: ${e.message}")
                }
            }
        }.apply {
            name = "JarvisAudioListenerThread"
            start()
        }
    }

    /**
     * Handles wake-word detection:
     * - Debounces against multiple repeated frames.
     * - Releases wake-word microphone so the microphone hardware is available.
     * - Informs Flutter so it displays the listening overlay and plays the greeting via just_audio.
     */
    @Synchronized
    private fun handleWakeWordDetection() {
        val now = System.currentTimeMillis()
        if (isSpeaking || (now - lastTriggerTime < COOLDOWN_DURATION_MS)) {
            Log.d(TAG, "Detection ignored due to active speaking or debouncing cooldown.")
            return
        }

        lastTriggerTime = now
        isSpeaking = true
        listener?.onStatusChanged("detected")
        updateNotification("Wake phrase detected")

        // The audio thread releases its own recorder in finally. Never join it here.
        shouldStop.set(true)

        // Pick exactly one random friendly greeting from predefined list
        val randomGreeting = GREETING_FILES[Random.nextInt(GREETING_FILES.size)]
        Log.i(TAG, "Wake word detected, notifying Flutter: $randomGreeting")

        listener?.onWakeWordDetected(randomGreeting)
    }

    fun stopGreetingAudio() {
        isSpeaking = false
        Log.i(TAG, "stopGreetingAudio called")
    }

    private fun loadAssetBytes(flutterAssetPath: String): ByteArray {
        val loader = FlutterInjector.instance().flutterLoader()
        try {
            if (!loader.initialized()) {
                loader.startInitialization(applicationContext)
                loader.ensureInitializationComplete(applicationContext, null)
            }
        } catch (e: Exception) {
            Log.w(TAG, "FlutterLoader init check: ${e.message}")
        }

        val assetKey = try {
            loader.getLookupKeyForAsset(flutterAssetPath)
        } catch (_: Exception) {
            "flutter_assets/$flutterAssetPath"
        }

        return try {
            assets.open(assetKey).use { it.readBytes() }
        } catch (_: Exception) {
            try {
                assets.open("flutter_assets/$flutterAssetPath").use { it.readBytes() }
            } catch (_: Exception) {
                assets.open(flutterAssetPath).use { it.readBytes() }
            }
        }
    }

    private fun cleanupAudio() {
        try {
            isListening = false
            audioRecord?.apply {
                if (state == AudioRecord.STATE_INITIALIZED) {
                    stop()
                }
                release()
            }
            audioRecord = null
            engine?.close()
            engine = null
        } catch (e: Exception) {
            Log.e(TAG, "Error cleaning up audio: ${e.message}")
        }
    }

    override fun onDestroy() {
        Log.i(TAG, "JarvisWakeWordService onDestroy")
        instance = null
        shouldStop.set(true)
        isServiceRunning = false
        isSpeaking = false
        try {
            audioThread?.interrupt()
            audioThread?.join(500)
            audioThread = null
        } catch (_: Exception) {}
        cleanupAudio()
        listener?.onStatusChanged("stopped")
        super.onDestroy()
    }
}
