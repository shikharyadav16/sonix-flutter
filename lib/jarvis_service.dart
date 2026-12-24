import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'user_storage.dart';

/// Service managing the local, offline wake-word detection,
/// native speech recognition, and voice prompts.
class JarvisService {
  JarvisService._internal();
  static final JarvisService instance = JarvisService._internal();

  static const MethodChannel _channel = MethodChannel(
    'com.example.song_player_mobile/jarvis',
  );

  final ValueNotifier<bool> isRunningNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<String> statusNotifier = ValueNotifier<String>('idle');
  final ValueNotifier<bool> isSpeakingNotifier = ValueNotifier<bool>(false);

  final StreamController<String> _wakeWordDetectedController =
      StreamController<String>.broadcast();
  Stream<String> get onWakeWordDetected => _wakeWordDetectedController.stream;

  final StreamController<String> _greetingCompleteController =
      StreamController<String>.broadcast();
  Stream<String> get onGreetingComplete => _greetingCompleteController.stream;

  // Speech Recognition streams
  final StreamController<void> _speechReadyController =
      StreamController<void>.broadcast();
  Stream<void> get onSpeechReady => _speechReadyController.stream;

  final StreamController<double> _speechRmsController =
      StreamController<double>.broadcast();
  Stream<double> get onSpeechRms => _speechRmsController.stream;

  final StreamController<String> _speechPartialController =
      StreamController<String>.broadcast();
  Stream<String> get onSpeechPartial => _speechPartialController.stream;

  final StreamController<String> _speechResultController =
      StreamController<String>.broadcast();
  Stream<String> get onSpeechResult => _speechResultController.stream;

  final StreamController<String> _speechErrorController =
      StreamController<String>.broadcast();
  Stream<String> get onSpeechError => _speechErrorController.stream;

  /// External callback triggered immediately when wake word is detected
  /// to open the voice search page.
  VoidCallback? onShowListeningOverlay;

  /// External callback triggered after the greeting finishes playing,
  /// transitioning into the voice command / speech recognition flow.
  VoidCallback? onVoiceCommandTrigger;

  AudioPlayer? _greetingPlayer;
  AudioPlayer? _soundPlayer;

  static const List<String> _greetingSounds = [
    'lib/greetings/greeting_1.mp3',
    'lib/greetings/greeting_2.mp3',
    'lib/greetings/greeting_3.mp3',
    'lib/greetings/greeting_4.mp3',
    'lib/greetings/greeting_5.mp3',
    'lib/greetings/greeting_6.mp3',
  ];

  static const List<String> _requestSounds = [
    'lib/request/fetch1.mp3',
    'lib/request/fetch2.mp3',
    'lib/request/fetch3.mp3',
    'lib/request/fetch4.mp3',
  ];

  static const List<String> _incorrectSounds = [
    'lib/incorrect_response/incorrect_1.mp3',
    'lib/incorrect_response/incorrect_2.mp3',
    'lib/incorrect_response/incorrect_3.mp3',
  ];

  bool _initialized = false;
  bool _foreground = true;
  bool _commandOpen = false;

  static String songQuery(String transcript) {
    var text = transcript.trim().replaceAll(RegExp(r'[\s.!?,]+$'), '');
    text = text.replaceFirst(
      RegExp(
        r'^(?:(?:(?:hey|ok)\s+)?(?:jarvis|mycroft)|alexa)[ ,]+',
        caseSensitive: false,
      ),
      '',
    );
    text = text.replaceFirst(
      RegExp(
        r'^(?:(?:can you|could you|please)\s+)*(?:play|search(?: for)?|find|listen to|put on)\s+(?:(?:me |the )?song\s+)?',
        caseSensitive: false,
      ),
      '',
    );
    text = text.replaceFirst(
      RegExp(
        r'\s+(?:please|on sonix|bajao|चला दो|बजाओ)$',
        caseSensitive: false,
      ),
      '',
    );
    return text
        .replaceFirst(RegExp(r'\s+by\s+', caseSensitive: false), ' ')
        .trim();
  }

  /// Initializes the Jarvis service, listens to native wake-word callbacks,
  /// and automatically resumes listening if enabled by user preferences.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _channel.setMethodCallHandler(_handleNativeCall);

      final isEnabled = await UserStorage.isJarvisEnabled();
      if (isEnabled) {
        final hasMic = await hasMicrophonePermission();
        if (hasMic && _foreground && !_commandOpen) {
          await start(savePreference: false);
        }
      }
    }
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    switch (call.method) {
      case 'onWakeWordDetected':
        final greeting = call.arguments?['greeting'] as String? ?? '';
        _handleWakeWordDetected(greeting);
        break;
      case 'onGreetingComplete':
        final greeting = call.arguments?['greeting'] as String? ?? '';
        _handleGreetingComplete(greeting);
        break;
      case 'onSpeechReady':
        _speechReadyController.add(null);
        break;
      case 'onSpeechBeginning':
        break;
      case 'onSpeechRmsChanged':
        final rms = (call.arguments?['rms'] as num?)?.toDouble() ?? 0.0;
        _speechRmsController.add(rms);
        break;
      case 'onSpeechPartial':
        final text = call.arguments?['text'] as String? ?? '';
        _speechPartialController.add(text);
        break;
      case 'onSpeechResult':
        final text = call.arguments?['text'] as String? ?? '';
        _speechResultController.add(text);
        break;
      case 'onSpeechError':
        final message =
            call.arguments?['message'] as String? ?? 'Speech recognition error';
        _speechErrorController.add(message);
        break;
      case 'onStatusChanged':
        final status = call.arguments?['status'] as String? ?? 'idle';
        statusNotifier.value = status;
        if (status == 'listening') {
          isRunningNotifier.value = true;
          isSpeakingNotifier.value = false;
        } else if (status == 'stopped' || status.startsWith('error')) {
          isRunningNotifier.value = false;
          isSpeakingNotifier.value = false;
        }
        break;
    }
  }

  void _handleWakeWordDetected(String greeting) {
    // Android debounces before releasing the recorder. Dropping a second
    // accepted event here can leave the native listener stopped indefinitely.
    if (!_foreground || _commandOpen) return;
    isSpeakingNotifier.value = true;
    statusNotifier.value = 'detected';

    _wakeWordDetectedController.add(greeting);

    if (onShowListeningOverlay != null) {
      try {
        onShowListeningOverlay!();
      } catch (e) {
        debugPrint('[JarvisService] Error calling onShowListeningOverlay: $e');
      }
    }
  }

  void _handleGreetingComplete(String greeting) {
    isSpeakingNotifier.value = false;
    statusNotifier.value = 'listening';
    _greetingCompleteController.add(greeting);
  }

  /// Checks if microphone recording permission is granted.
  Future<bool> hasMicrophonePermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final res = await _channel.invokeMethod<bool>('hasMicrophonePermission');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Request the microphone only after the user starts voice search or enables wake-up.
  Future<bool> requestMicrophonePermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final res = await _channel.invokeMethod<bool>(
        'requestMicrophonePermission',
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Starts the Jarvis wake-word foreground service on Android.
  Future<bool> start({bool savePreference = true}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final (phrase, sensitivity) = await UserStorage.getWakeSettings();
      if (!_foreground || _commandOpen) return false;
      final res = await _channel.invokeMethod<bool>('startJarvis', {
        'phrase': phrase,
        'sensitivity': sensitivity,
      });
      final success = res ?? false;
      if (success) {
        isRunningNotifier.value = true;
        statusNotifier.value = 'listening';
        if (savePreference) {
          await UserStorage.saveJarvisEnabled(true);
        }
      }
      return success;
    } catch (e) {
      debugPrint('[JarvisService] Failed to start Jarvis: $e');
      return false;
    }
  }

  /// Stops the Jarvis wake-word service.
  Future<bool> stop({bool savePreference = true}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final res = await _channel.invokeMethod<bool>('stopJarvis');
      final success = res ?? false;
      if (success) {
        isRunningNotifier.value = false;
        statusNotifier.value = 'stopped';
        if (savePreference) {
          await UserStorage.saveJarvisEnabled(false);
        }
      }
      return success;
    } catch (e) {
      debugPrint('[JarvisService] Failed to stop Jarvis: $e');
      return false;
    }
  }

  /// Called when user leaves the app or app is paused/backgrounded.
  /// Stops wake-word listening and native service immediately without changing user settings.
  Future<void> onAppBackground() async {
    _foreground = false;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await stopAllJarvisAudio();
      await cancelSpeechRecognition();

      await stop(savePreference: false);
    } catch (e) {
      debugPrint('[JarvisService] onAppBackground error: $e');
    }
  }

  /// Called when user opens or resumes the app in the foreground.
  /// Restores wake-word listening if user previously enabled Jarvis.
  Future<void> onAppForeground() async {
    _foreground = true;
    if (_commandOpen) return;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final isEnabled = await UserStorage.isJarvisEnabled();
      if (isEnabled) {
        final hasMic = await hasMicrophonePermission();
        if (hasMic && _foreground && !_commandOpen) {
          await start(savePreference: false);
        }
      }
    } catch (e) {
      debugPrint('[JarvisService] onAppForeground error: $e');
    }
  }

  /// Toggles Jarvis wake-word listening on or off.
  Future<bool> toggle() async {
    if (isRunningNotifier.value) {
      return await stop();
    } else {
      return await start();
    }
  }

  /// Checks if the native service is actively running.
  Future<bool> isServiceRunning() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final res = await _channel.invokeMethod<bool>('isJarvisRunning');
      final running = res ?? false;
      isRunningNotifier.value = running;
      return running;
    } catch (_) {
      return false;
    }
  }

  /// Starts native speech recognition on Android.
  Future<bool> startSpeechRecognition() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final res = await _channel.invokeMethod<bool>('startSpeechRecognition');
      return res ?? false;
    } catch (e) {
      debugPrint('[JarvisService] startSpeechRecognition error: $e');
      return false;
    }
  }

  /// Stops speech recognition and processes recognized speech.
  Future<void> stopSpeechRecognition() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('stopSpeechRecognition');
    } catch (e) {
      debugPrint('[JarvisService] stopSpeechRecognition error: $e');
    }
  }

  /// Cancels speech recognition and restores wake-word mic listening.
  Future<void> cancelSpeechRecognition() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('cancelSpeechRecognition');
    } catch (e) {
      debugPrint('[JarvisService] cancelSpeechRecognition error: $e');
    }
  }

  /// Stops and completely releases the wake-word microphone listener.
  Future<void> stopWakeWordListening() async {
    _commandOpen = true;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('stopWakeWordListening');
    } catch (e) {
      debugPrint('[JarvisService] stopWakeWordListening error: $e');
    }
  }

  /// Restarts the wake-word microphone listener after the overlay is closed.
  Future<void> resumeWakeWordListening() async {
    _commandOpen = false;
    if (!_foreground || !await UserStorage.isJarvisEnabled()) return;
    if (_commandOpen || !_foreground) return;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      if (await isServiceRunning()) {
        if (!_commandOpen && _foreground) {
          await _channel.invokeMethod('resumeWakeWordListening');
        }
      } else if (_foreground &&
          !_commandOpen &&
          await hasMicrophonePermission()) {
        await start(savePreference: false);
      }
    } catch (e) {
      debugPrint('[JarvisService] resumeWakeWordListening error: $e');
    }
  }

  bool _isStoppingGreeting = false;

  /// Plays a random friendly greeting sound via just_audio from lib/greetings/
  Future<void> playRandomGreetingSound() async {
    _isStoppingGreeting = false;
    try {
      await stopGreetingAudio();
      _isStoppingGreeting = false;
      isSpeakingNotifier.value = true;
      statusNotifier.value = 'speaking';

      final player = AudioPlayer();
      _greetingPlayer = player;

      final random = math.Random();
      final sound = _greetingSounds[random.nextInt(_greetingSounds.length)];
      debugPrint('[JarvisService] Playing greeting sound: $sound');

      await player.setAsset(sound);
      await player.setLoopMode(LoopMode.off);
      await player.setVolume(1.0);

      // Listen for when playback finishes
      StreamSubscription? sub;
      sub = player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          sub?.cancel();
          if (_greetingPlayer == player && !_isStoppingGreeting) {
            isSpeakingNotifier.value = false;
            statusNotifier.value = 'listening';
            _greetingCompleteController.add(sound);
            player.dispose().catchError((_) {});
            _greetingPlayer = null;
          }
        }
      });

      await player.play();
    } catch (e) {
      debugPrint('[JarvisService] playRandomGreetingSound error: $e');
      isSpeakingNotifier.value = false;
      if (!_isStoppingGreeting) {
        _greetingCompleteController.add('');
      }
    }
  }

  /// Stops any actively playing greeting audio immediately.
  Future<void> stopGreetingAudio() async {
    _isStoppingGreeting = true;
    try {
      if (_greetingPlayer != null) {
        final p = _greetingPlayer;
        _greetingPlayer = null;
        await p?.stop();
        await p?.dispose();
      }
      isSpeakingNotifier.value = false;
    } catch (e) {
      debugPrint('[JarvisService] stopGreetingAudio error: $e');
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod('stopGreetingAudio');
      } catch (_) {}
    }
  }

  /// Stops all Jarvis audio immediately (greetings, request sound, and error responses).
  Future<void> stopAllJarvisAudio() async {
    await stopGreetingAudio();
    await stopRequestSound();
  }

  /// Requirement 3: Play a random request sound once (not looped)
  Future<void> playRandomRequestSound() async {
    try {
      await stopRequestSound();
      _soundPlayer = AudioPlayer();
      final random = math.Random();
      final sound = _requestSounds[random.nextInt(_requestSounds.length)];
      await _soundPlayer!.setAsset(sound);
      await _soundPlayer!.setLoopMode(LoopMode.off);
      // Keep the request prompt independent of search latency.
      _soundPlayer!.play();
    } catch (e) {
      debugPrint('[JarvisService] playRandomRequestSound error: $e');
    }
  }

  Completer<void>? _errorCompleter;

  /// Requirement 8: Randomly select and play one sound from lib/incorrect_response/
  /// and wait until playback completes before returning.
  Future<void> playRandomErrorSound() async {
    try {
      await stopRequestSound();
      final player = AudioPlayer();
      _soundPlayer = player;
      final random = math.Random();
      final sound = _incorrectSounds[random.nextInt(_incorrectSounds.length)];
      debugPrint('[JarvisService] Playing incorrect response sound: $sound');

      await player.setAsset(sound);
      await player.setLoopMode(LoopMode.off);
      await player.setVolume(1.0);

      final completer = Completer<void>();
      _errorCompleter = completer;

      StreamSubscription? sub;
      sub = player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          sub?.cancel();
          if (!completer.isCompleted) {
            completer.complete();
          }
        }
      });

      await player.play();

      // Wait until playback completes, with a fallback timeout of 6 seconds
      await completer.future.timeout(
        const Duration(seconds: 6),
        onTimeout: () {
          sub?.cancel();
        },
      );
    } catch (e) {
      debugPrint('[JarvisService] playRandomErrorSound error: $e');
    } finally {
      _errorCompleter = null;
      await stopRequestSound();
    }
  }

  /// Stops any actively playing request or error sound
  Future<void> stopRequestSound() async {
    try {
      if (_errorCompleter != null && !_errorCompleter!.isCompleted) {
        _errorCompleter!.complete();
        _errorCompleter = null;
      }
      if (_soundPlayer != null) {
        final p = _soundPlayer;
        _soundPlayer = null;
        await p?.stop();
        await p?.dispose();
      }
    } catch (e) {
      debugPrint('[JarvisService] stopRequestSound error: $e');
    }
  }

  /// Triggers a random greeting playback via just_audio for testing or demo.
  Future<void> playRandomGreeting([String? greeting]) async {
    await playRandomGreetingSound();
  }
}
