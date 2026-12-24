package com.example.song_player_mobile

import android.Manifest
import android.app.Activity
import android.app.DownloadManager
import android.app.RecoverableSecurityException
import android.content.ContentUris
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import java.util.Locale
import java.io.File

class MainActivity : AudioServiceActivity() {
    private val CHANNEL = "com.example.song_player_mobile/offline_audio"
    private val JARVIS_CHANNEL = "com.example.song_player_mobile/jarvis"
    private val PERMISSION_REQUEST_CODE = 1001
    private val DELETE_REQUEST_CODE = 1002
    private val MIC_PERMISSION_REQUEST_CODE = 1003
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingDeleteResult: MethodChannel.Result? = null
    private var pendingMicPermissionResult: MethodChannel.Result? = null
    private var pendingWakeIntent: Intent? = null
    private var jarvisChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        jarvisChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, JARVIS_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasMicrophonePermission" -> {
                        val granted = ContextCompat.checkSelfPermission(this@MainActivity, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
                        result.success(granted)
                    }
                    "requestMicrophonePermission" -> {
                        val hasMic = ContextCompat.checkSelfPermission(this@MainActivity, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
                        if (hasMic) {
                            result.success(true)
                        } else {
                            pendingMicPermissionResult = result
                            ActivityCompat.requestPermissions(this@MainActivity, arrayOf(Manifest.permission.RECORD_AUDIO), MIC_PERMISSION_REQUEST_CODE)
                        }
                    }
                    "startJarvis" -> {
                        val serviceIntent = Intent(this@MainActivity, JarvisWakeWordService::class.java)
                            .putExtra("phrase", call.argument<String>("phrase"))
                            .putExtra("sensitivity", call.argument<String>("sensitivity"))
                        val hasMic = ContextCompat.checkSelfPermission(this@MainActivity, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
                        if (hasMic) {
                            try {
                                ContextCompat.startForegroundService(this@MainActivity, serviceIntent)
                                result.success(true)
                            } catch (e: Exception) {
                                android.util.Log.e("MainActivity", "Failed to start Jarvis service: ${e.message}", e)
                                result.success(false)
                            }
                        } else {
                            pendingWakeIntent = serviceIntent
                            pendingMicPermissionResult = result
                            val perms = mutableListOf(Manifest.permission.RECORD_AUDIO)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                perms.add(Manifest.permission.POST_NOTIFICATIONS)
                            }
                            ActivityCompat.requestPermissions(this@MainActivity, perms.toTypedArray(), MIC_PERMISSION_REQUEST_CODE)
                        }
                    }
                    "stopJarvis" -> {
                        try {
                            val serviceIntent = Intent(this@MainActivity, JarvisWakeWordService::class.java)
                            stopService(serviceIntent)
                        } catch (e: Exception) {
                            android.util.Log.w("MainActivity", "Error stopping service: ${e.message}")
                        }
                        result.success(true)
                    }
                    "isJarvisRunning" -> {
                        result.success(JarvisWakeWordService.isServiceRunning)
                    }
                    "playGreeting" -> {
                        result.success(true)
                    }
                    "startSpeechRecognition" -> {
                        startCommandRecognition(result)
                    }
                    "stopSpeechRecognition" -> {
                        stopCommandRecognition(result)
                    }
                    "cancelSpeechRecognition" -> {
                        destroyCommandRecognizer()
                        result.success(true)
                    }
                    "stopWakeWordListening" -> {
                        pendingResumeWakeWordRunnable?.let {
                            mainHandler.removeCallbacks(it)
                            pendingResumeWakeWordRunnable = null
                        }
                        JarvisWakeWordService.instance?.stopListeningAndReleaseMic()
                        result.success(true)
                    }
                    "resumeWakeWordListening" -> {
                        scheduleResumeWakeWordListening()
                        result.success(true)
                    }
                    "stopGreetingAudio" -> {
                        JarvisWakeWordService.instance?.stopGreetingAudio()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        JarvisWakeWordService.listener = object : JarvisWakeWordService.Companion.Listener {
            override fun onWakeWordDetected(greeting: String) {
                runOnUiThread {
                    jarvisChannel?.invokeMethod("onWakeWordDetected", mapOf("greeting" to greeting))
                }
            }
            override fun onGreetingComplete(greeting: String) {
                runOnUiThread {
                    jarvisChannel?.invokeMethod("onGreetingComplete", mapOf("greeting" to greeting))
                }
            }
            override fun onStatusChanged(status: String) {
                runOnUiThread {
                    jarvisChannel?.invokeMethod("onStatusChanged", mapOf("status" to status))
                }
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "enqueueAudio" -> {
                    val url = call.argument<String>("url").orEmpty()
                    val name = call.argument<String>("name").orEmpty()
                    val title = call.argument<String>("title").orEmpty()
                    val mime = call.argument<String>("mime").orEmpty()
                    runDownloadTask(result) { manager ->
                        val uri = Uri.parse(url)
                        require(uri.scheme == "https" && !uri.host.isNullOrBlank())
                        require(name.isNotBlank() && File(name).name == name && name != ".." && name != ".")
                        val request = DownloadManager.Request(uri)
                            .setTitle(title)
                            .setDescription("Sonix Music")
                            .setMimeType(mime)
                            .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            request.setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, "Sonix/$name")
                        } else {
                            request.setDestinationInExternalFilesDir(this, Environment.DIRECTORY_MUSIC, name)
                        }
                        manager.enqueue(request)
                    }
                }
                "audioDownloadStatus" -> {
                    val ids = call.argument<List<Number>>("ids").orEmpty().map { it.toLong() }.toLongArray()
                    runDownloadTask(result) { manager ->
                        val status = mutableMapOf<String, String>()
                        manager.query(DownloadManager.Query().setFilterById(*ids)).use { cursor ->
                            val idColumn = cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_ID)
                            val statusColumn = cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS)
                            val uriColumn = cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_LOCAL_URI)
                            while (cursor.moveToNext()) {
                                val id = cursor.getLong(idColumn).toString()
                                status[id] = when (cursor.getInt(statusColumn)) {
                                    DownloadManager.STATUS_SUCCESSFUL -> Uri.parse(cursor.getString(uriColumn)).path.orEmpty()
                                    DownloadManager.STATUS_FAILED -> ""
                                    else -> "pending"
                                }
                            }
                        }
                        status
                    }
                }
                "requestStoragePermission" -> {
                    val permission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        Manifest.permission.READ_MEDIA_AUDIO
                    } else {
                        Manifest.permission.READ_EXTERNAL_STORAGE
                    }

                    if (ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED) {
                        result.success(true)
                    } else {
                        pendingPermissionResult = result
                        ActivityCompat.requestPermissions(this, arrayOf(permission), PERMISSION_REQUEST_CODE)
                    }
                }
                "hasAllFilesAccess" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        result.success(Environment.isExternalStorageManager())
                    } else {
                        result.success(true)
                    }
                }
                "requestAllFilesAccess" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        try {
                            val intent = Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                val intent = Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION)
                                startActivity(intent)
                                result.success(true)
                            } catch (e2: Exception) {
                                result.error("ERROR", e2.message, null)
                            }
                        }
                    } else {
                        result.success(true)
                    }
                }
                "getAudioFiles" -> {
                    Thread {
                        try {
                            val songs = fetchAllAudioFiles()
                            runOnUiThread {
                                result.success(songs)
                            }
                        } catch (e: Exception) {
                            runOnUiThread {
                                result.success(emptyList<Map<String, Any?>>())
                            }
                        }
                    }.start()
                }
                "deleteAudioFile" -> {
                    val path = call.argument<String>("path")
                    if (path != null) {
                        val file = File(path)
                        // 1. Try direct file deletion if file exists and can be deleted
                        var deleted = false
                        try {
                            if (file.exists()) {
                                deleted = file.delete()
                            }
                        } catch (_: Exception) {}

                        if (deleted || !file.exists()) {
                            try {
                                contentResolver.delete(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, "${MediaStore.Audio.Media.DATA} = ?", arrayOf(path))
                                MediaScannerConnection.scanFile(this, arrayOf(path), null, null)
                            } catch (_: Exception) {}
                            result.success(true)
                            return@setMethodCallHandler
                        }

                        // 2. Scoped Storage: Try MediaStore delete request
                        val contentUri = getAudioContentUri(path)
                        if (contentUri != null) {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                                try {
                                    val pendingIntent = MediaStore.createDeleteRequest(contentResolver, listOf(contentUri))
                                    pendingDeleteResult = result
                                    startIntentSenderForResult(pendingIntent.intentSender, DELETE_REQUEST_CODE, null, 0, 0, 0)
                                    return@setMethodCallHandler
                                } catch (_: Exception) {}
                            } else if (Build.VERSION.SDK_INT == Build.VERSION_CODES.Q) {
                                try {
                                    contentResolver.delete(contentUri, null, null)
                                    result.success(true)
                                    return@setMethodCallHandler
                                } catch (e: RecoverableSecurityException) {
                                    pendingDeleteResult = result
                                    startIntentSenderForResult(e.userAction.actionIntent.intentSender, DELETE_REQUEST_CODE, null, 0, 0, 0)
                                    return@setMethodCallHandler
                                } catch (_: Exception) {}
                            }
                        }

                        // 3. If still not deleted and Android 11+, check if All Files Access is needed
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && !Environment.isExternalStorageManager()) {
                            result.error("ALL_FILES_ACCESS_REQUIRED", "All files access permission required to delete this file", null)
                            return@setMethodCallHandler
                        }

                        result.success(false)
                    } else {
                        result.error("INVALID_PATH", "Path is null", null)
                    }
                }
                "renameAudioFile" -> {
                    val path = call.argument<String>("path")
                    val newName = call.argument<String>("newName")
                    if (path != null && newName != null) {
                        try {
                            val file = File(path)
                            if (file.exists()) {
                                val parent = file.parentFile
                                val ext = file.extension
                                val newFile = if (ext.isNotEmpty()) File(parent, "$newName.$ext") else File(parent, newName)
                                val success = file.renameTo(newFile)
                                if (success) {
                                    try {
                                        val values = ContentValues().apply {
                                            put(MediaStore.Audio.Media.DATA, newFile.absolutePath)
                                            put(MediaStore.Audio.Media.TITLE, newName)
                                            put(MediaStore.Audio.Media.DISPLAY_NAME, newFile.name)
                                        }
                                        contentResolver.update(
                                            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                                            values,
                                            "${MediaStore.Audio.Media.DATA} = ?",
                                            arrayOf(path)
                                        )
                                        MediaScannerConnection.scanFile(this, arrayOf(path, newFile.absolutePath), null, null)
                                    } catch (_: Exception) {}
                                    result.success(newFile.absolutePath)
                                } else {
                                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && !Environment.isExternalStorageManager()) {
                                        result.error("ALL_FILES_ACCESS_REQUIRED", "All files access permission required to rename this file", null)
                                    } else {
                                        result.success(null)
                                    }
                                }
                            } else {
                                result.error("NOT_FOUND", "File does not exist", null)
                            }
                        } catch (e: Exception) {
                            result.error("ERROR", e.message, null)
                        }
                    } else {
                        result.error("INVALID_ARGS", "Missing arguments", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun runDownloadTask(result: MethodChannel.Result, task: (DownloadManager) -> Any) {
        Thread {
            try {
                val value = task(getSystemService(DOWNLOAD_SERVICE) as DownloadManager)
                runOnUiThread { result.success(value) }
            } catch (error: Exception) {
                runOnUiThread { result.error("DOWNLOAD", error.message, null) }
            }
        }.start()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == DELETE_REQUEST_CODE) {
            val success = (resultCode == Activity.RESULT_OK)
            pendingDeleteResult?.success(success)
            pendingDeleteResult = null
        }
    }

    private fun getAudioContentUri(path: String): Uri? {
        val uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val projection = arrayOf(MediaStore.Audio.Media._ID)
        val selection = "${MediaStore.Audio.Media.DATA} = ?"
        val selectionArgs = arrayOf(path)
        try {
            contentResolver.query(uri, projection, selection, selectionArgs, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val id = cursor.getLong(cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID))
                    return ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id)
                }
            }
        } catch (_: Exception) {}
        return null
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == PERMISSION_REQUEST_CODE) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        } else if (requestCode == MIC_PERMISSION_REQUEST_CODE) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            val wakeIntent = pendingWakeIntent
            pendingWakeIntent = null
            var success = granted
            if (granted && wakeIntent != null) {
                try {
                    ContextCompat.startForegroundService(this, wakeIntent)
                } catch (e: Exception) {
                    android.util.Log.e("MainActivity", "Failed to start wake service", e)
                    success = false
                }
            }
            pendingMicPermissionResult?.success(success)
            pendingMicPermissionResult = null
        }
    }

    override fun onDestroy() {
        pendingResumeWakeWordRunnable?.let {
            mainHandler.removeCallbacks(it)
            pendingResumeWakeWordRunnable = null
        }
        destroyCommandRecognizer()
        try {
            val serviceIntent = Intent(this, JarvisWakeWordService::class.java)
            stopService(serviceIntent)
        } catch (e: Exception) {
            android.util.Log.w("MainActivity", "Error stopping service in onDestroy: ${e.message}")
        }
        JarvisWakeWordService.listener = null
        super.onDestroy()
    }


    private fun fetchAllAudioFiles(): List<Map<String, Any?>> {
        val songList = mutableListOf<Map<String, Any?>>()
        val uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATA,
            MediaStore.Audio.Media.DISPLAY_NAME,
            MediaStore.Audio.Media.SIZE
        )
        val selection = "${MediaStore.Audio.Media.DURATION} >= 10000 AND " +
            "${MediaStore.Audio.Media.SIZE} > 0 AND " +
            "${MediaStore.Audio.Media.DATA} NOT LIKE '%WhatsApp%' AND " +
            "${MediaStore.Audio.Media.DATA} NOT LIKE '%whatsapp%' AND " +
            "${MediaStore.Audio.Media.DATA} NOT LIKE '%com.whatsapp%' AND " +
            "${MediaStore.Audio.Media.DATA} NOT LIKE '%.opus'"
        val sortOrder = "${MediaStore.Audio.Media.TITLE} ASC"

        try {
            val cursor = contentResolver.query(uri, projection, selection, null, sortOrder)
            cursor?.use { c ->
                val idCol = c.getColumnIndex(MediaStore.Audio.Media._ID)
                val titleCol = c.getColumnIndex(MediaStore.Audio.Media.TITLE)
                val artistCol = c.getColumnIndex(MediaStore.Audio.Media.ARTIST)
                val albumCol = c.getColumnIndex(MediaStore.Audio.Media.ALBUM)
                val durationCol = c.getColumnIndex(MediaStore.Audio.Media.DURATION)
                val dataCol = c.getColumnIndex(MediaStore.Audio.Media.DATA)
                val nameCol = c.getColumnIndex(MediaStore.Audio.Media.DISPLAY_NAME)

                while (c.moveToNext()) {
                    val id = if (idCol != -1) c.getLong(idCol) else 0L
                    val title = if (titleCol != -1) c.getString(titleCol) ?: "" else ""
                    val artist = if (artistCol != -1) c.getString(artistCol) ?: "" else ""
                    val album = if (albumCol != -1) c.getString(albumCol) ?: "" else ""
                    val durationMs = if (durationCol != -1) c.getLong(durationCol) else 0L
                    val path = if (dataCol != -1) c.getString(dataCol) ?: "" else ""
                    val name = if (nameCol != -1) c.getString(nameCol) ?: "" else ""

                    if (path.isEmpty()) continue

                    val lowerPath = path.lowercase()
                    if (lowerPath.contains("whatsapp") || lowerPath.contains("com.whatsapp") || lowerPath.endsWith(".opus")) {
                        continue
                    }

                    val file = File(path)
                    if (file.exists() && file.length() > 0) {
                        val displayName = if (title.isNotBlank()) {
                            title
                        } else if (name.isNotBlank()) {
                            name
                        } else {
                            file.nameWithoutExtension
                        }

                        songList.add(
                            mapOf(
                                "id" to id.toString(),
                                "title" to displayName,
                                "artist" to if (artist.isNotBlank() && artist != "<unknown>") artist else "Device Audio",
                                "album" to if (album.isNotBlank() && album != "<unknown>") album else "Device Storage",
                                "duration" to (durationMs / 1000).toInt(),
                                "path" to path
                            )
                        )
                    }
                }
            }
        } catch (_: Exception) {}
        return songList
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var commandRecognizer: SpeechRecognizer? = null
    private var isListeningCommand: Boolean = false
    private var pendingStartRunnable: Runnable? = null
    private var pendingResumeWakeWordRunnable: Runnable? = null
    @Volatile
    private var commandRecognitionActive: Boolean = false

    private fun destroyCommandRecognizer() {
        commandRecognitionActive = false
        isListeningCommand = false
        pendingStartRunnable?.let {
            mainHandler.removeCallbacks(it)
            pendingStartRunnable = null
        }
        val recognizer = commandRecognizer
        commandRecognizer = null

        if (recognizer != null) {
            val destroyAction = Runnable {
                try {
                    recognizer.setRecognitionListener(null)
                    recognizer.stopListening()
                    recognizer.cancel()
                    recognizer.destroy()
                } catch (e: Exception) {
                    android.util.Log.w("MainActivity", "Error destroying commandRecognizer: ${e.message}")
                }
            }
            if (Looper.myLooper() == Looper.getMainLooper()) {
                destroyAction.run()
            } else {
                mainHandler.post(destroyAction)
            }
        }
    }

    private fun scheduleResumeWakeWordListening() {
        destroyCommandRecognizer()
        pendingResumeWakeWordRunnable?.let {
            mainHandler.removeCallbacks(it)
            pendingResumeWakeWordRunnable = null
        }

        val runnable = Runnable {
            pendingResumeWakeWordRunnable = null
            if (!commandRecognitionActive && !isFinishing && !isDestroyed) {
                JarvisWakeWordService.instance?.restartListening()
            }
        }
        pendingResumeWakeWordRunnable = runnable
        mainHandler.postDelayed(runnable, 350L)
    }

    private fun startCommandRecognition(result: MethodChannel.Result) {
        runOnUiThread {
            try {
                if (!SpeechRecognizer.isRecognitionAvailable(this)) {
                    result.error("UNAVAILABLE", "Speech recognition is not available on this device", null)
                    return@runOnUiThread
                }

                val hasMic = ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
                if (!hasMic) {
                    result.error("PERMISSION_DENIED", "Microphone permission not granted", null)
                    return@runOnUiThread
                }

                // Step 2 & 4: Stop any pending wake-word resume runnable and destroy recognizer
                pendingResumeWakeWordRunnable?.let {
                    mainHandler.removeCallbacks(it)
                    pendingResumeWakeWordRunnable = null
                }
                JarvisWakeWordService.instance?.stopListeningAndReleaseMic()
                destroyCommandRecognizer()

                commandRecognitionActive = true

                val runnable = Runnable {
                    pendingStartRunnable = null
                    if (!commandRecognitionActive || isDestroyed || isFinishing) {
                        return@Runnable
                    }

                    try {
                        val recognizer = SpeechRecognizer.createSpeechRecognizer(this@MainActivity)
                        commandRecognizer = recognizer

                        recognizer.setRecognitionListener(object : RecognitionListener {
                            override fun onReadyForSpeech(params: Bundle?) {
                                if (!commandRecognitionActive || commandRecognizer !== recognizer) return
                                jarvisChannel?.invokeMethod("onSpeechReady", null)
                            }

                            override fun onBeginningOfSpeech() {
                                if (!commandRecognitionActive || commandRecognizer !== recognizer) return
                                jarvisChannel?.invokeMethod("onSpeechBeginning", null)
                            }

                            override fun onRmsChanged(rmsdB: Float) {
                                if (!commandRecognitionActive || commandRecognizer !== recognizer) return
                                jarvisChannel?.invokeMethod("onSpeechRmsChanged", mapOf("rms" to rmsdB))
                            }

                            override fun onBufferReceived(buffer: ByteArray?) {}

                            override fun onEndOfSpeech() {
                                if (!commandRecognitionActive || commandRecognizer !== recognizer) return
                                jarvisChannel?.invokeMethod("onSpeechEndOfSpeech", null)
                            }

                            override fun onError(error: Int) {
                                if (!commandRecognitionActive || commandRecognizer !== recognizer) return
                                val errorMsg = when (error) {
                                    SpeechRecognizer.ERROR_AUDIO -> "Audio recording error"
                                    SpeechRecognizer.ERROR_CLIENT -> "Client side error"
                                    SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Insufficient permissions"
                                    SpeechRecognizer.ERROR_NETWORK -> "Network error"
                                    SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "Network timeout"
                                    SpeechRecognizer.ERROR_NO_MATCH -> "No speech match"
                                    SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "RecognitionService busy"
                                    SpeechRecognizer.ERROR_SERVER -> "Server error"
                                    SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "No speech input"
                                    else -> "Speech error ($error)"
                                }
                                destroyCommandRecognizer()
                                jarvisChannel?.invokeMethod("onSpeechError", mapOf("error" to error, "message" to errorMsg))
                            }

                            override fun onResults(results: Bundle?) {
                                if (!commandRecognitionActive || commandRecognizer !== recognizer) return
                                val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                                val recognizedText = matches?.firstOrNull() ?: ""
                                destroyCommandRecognizer()
                                jarvisChannel?.invokeMethod("onSpeechResult", mapOf("text" to recognizedText))
                            }

                            override fun onPartialResults(partialResults: Bundle?) {
                                if (!commandRecognitionActive || commandRecognizer !== recognizer) return
                                val matches = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                                val partialText = matches?.firstOrNull() ?: ""
                                if (partialText.isNotEmpty()) {
                                    jarvisChannel?.invokeMethod("onSpeechPartial", mapOf("text" to partialText))
                                }
                            }

                            override fun onEvent(eventType: Int, params: Bundle?) {}
                        })

                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, packageName)
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault().toLanguageTag())
                            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
                        }

                        recognizer.startListening(intent)
                        isListeningCommand = true
                    } catch (e: Exception) {
                        destroyCommandRecognizer()
                        jarvisChannel?.invokeMethod("onSpeechError", mapOf("error" to -1, "message" to (e.message ?: "Failed starting SpeechRecognizer")))
                    }
                }

                pendingStartRunnable = runnable
                mainHandler.postDelayed(runnable, 120L)
                result.success(true)
            } catch (e: Exception) {
                destroyCommandRecognizer()
                result.error("EXCEPTION", e.message, null)
            }
        }
    }

    private fun stopCommandRecognition(result: MethodChannel.Result) {
        runOnUiThread {
            try {
                commandRecognizer?.stopListening()
                result.success(true)
            } catch (e: Exception) {
                result.error("EXCEPTION", e.message, null)
            }
        }
    }

    override fun onStop() {
        super.onStop()
        pendingResumeWakeWordRunnable?.let {
            mainHandler.removeCallbacks(it)
            pendingResumeWakeWordRunnable = null
        }
        destroyCommandRecognizer()
        try {
            val serviceIntent = Intent(this, JarvisWakeWordService::class.java)
            stopService(serviceIntent)
        } catch (e: Exception) {
            android.util.Log.w("MainActivity", "Error stopping service in onStop: ${e.message}")
        }
    }
}
