import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Tracks real internet reachability (not just radio/Wi-Fi association).
/// Automatically detects when connectivity drops or returns and retries
/// briefly while an interface is active so no manual "Retry" button is needed.
class ConnectivityService {
  ConnectivityService._internal();
  static final ConnectivityService instance = ConnectivityService._internal();

  static final List<Uri> _probeUrls = [
    Uri.parse('https://www.google.com/generate_204'),
    Uri.parse('https://connectivitycheck.gstatic.com/generate_204'),
  ];

  static const List<Duration> _retryDelays = [
    Duration(milliseconds: 1500),
    Duration(seconds: 3),
    Duration(seconds: 5),
  ];
  static const Duration _steadyRetryDelay = Duration(seconds: 8);

  /// When non-null (used by widget tests), bypasses platform channels and HTTP
  /// probes and emits this fixed connectivity state instead.
  @visibleForTesting
  bool? overrideForTesting;

  /// Optional custom probe used by unit/widget tests.
  @visibleForTesting
  Future<bool> Function()? probeOverrideForTesting;

  final ValueNotifier<bool> hasInternetNotifier = ValueNotifier<bool>(true);

  bool get hasInternet => hasInternetNotifier.value;

  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _retryTimer;
  int _retryAttempt = 0;
  bool _initialized = false;
  bool _checking = false;
  bool _hasActiveInterface = true;
  bool _disposed = false;

  /// Starts listening to OS connectivity changes and performs an initial check.
  Future<bool> init() async {
    if (overrideForTesting != null) {
      hasInternetNotifier.value = overrideForTesting!;
      return overrideForTesting!;
    }
    if (!_initialized) {
      _initialized = true;
      _disposed = false;
      try {
        _sub = Connectivity().onConnectivityChanged.listen(
          _onConnectivityChanged,
          onError: (Object e) {
            debugPrint('[connectivity] Stream error: $e');
          },
        );
      } catch (e) {
        debugPrint('[connectivity] Listener unavailable: $e');
      }
    }
    return checkNow();
  }

  /// Helper for tests to simulate connectivity transitions immediately.
  @visibleForTesting
  void setStateForTesting(bool online) {
    overrideForTesting = online;
    _cancelRetry();
    hasInternetNotifier.value = online;
  }

  /// Resets test overrides and listeners between test cases.
  @visibleForTesting
  void resetForTesting() {
    overrideForTesting = null;
    probeOverrideForTesting = null;
    _cancelRetry();
    hasInternetNotifier.value = true;
  }

  /// Performs an immediate real internet check.
  Future<bool> checkNow() async {
    if (overrideForTesting != null) {
      hasInternetNotifier.value = overrideForTesting!;
      return overrideForTesting!;
    }
    if (_checking) return hasInternetNotifier.value;
    _checking = true;
    try {
      final hasInterface = await _checkActiveInterface();
      _hasActiveInterface = hasInterface;
      if (!hasInterface) {
        _cancelRetry();
        _setOnline(false);
        return false;
      }

      final reachable = await _probeRealInternet();
      _setOnline(reachable);
      if (reachable) {
        _cancelRetry();
      } else {
        _scheduleRetry();
      }
      return reachable;
    } finally {
      _checking = false;
    }
  }

  void _onConnectivityChanged(List<ConnectivityResult> results) {
    if (overrideForTesting != null || _disposed) return;
    final hasInterface =
        results.isNotEmpty &&
        results.any((r) => r != ConnectivityResult.none);
    _hasActiveInterface = hasInterface;
    if (!hasInterface) {
      _cancelRetry();
      _setOnline(false);
      return;
    }
    // Interface just came back up: reset backoff and verify immediately.
    _retryAttempt = 0;
    _cancelRetry();
    unawaited(checkNow());
  }

  void _setOnline(bool online) {
    if (_disposed) return;
    if (hasInternetNotifier.value != online) {
      hasInternetNotifier.value = online;
    }
  }

  void _scheduleRetry() {
    if (_disposed || !_hasActiveInterface || hasInternetNotifier.value) return;
    _retryTimer?.cancel();
    final delay = _retryAttempt < _retryDelays.length
        ? _retryDelays[_retryAttempt++]
        : _steadyRetryDelay;
    _retryTimer = Timer(delay, () {
      if (_disposed || !_hasActiveInterface || hasInternetNotifier.value) {
        return;
      }
      unawaited(checkNow());
    });
  }

  void _cancelRetry() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _retryAttempt = 0;
  }

  Future<bool> _checkActiveInterface() async {
    if (probeOverrideForTesting != null) return true;
    try {
      final results = await Connectivity().checkConnectivity();
      return results.isNotEmpty &&
          results.any((r) => r != ConnectivityResult.none);
    } catch (e) {
      debugPrint('[connectivity] checkConnectivity fallback: $e');
      return true;
    }
  }

  Future<bool> _probeRealInternet() async {
    if (probeOverrideForTesting != null) {
      try {
        return await probeOverrideForTesting!();
      } catch (_) {
        return false;
      }
    }

    final completer = Completer<bool>();
    var remaining = _probeUrls.length;
    final client = http.Client();

    for (final url in _probeUrls) {
      unawaited(
        client
            .get(url)
            .timeout(const Duration(seconds: 3))
            .then((response) {
              final ok =
                  response.statusCode == 204 ||
                  (response.statusCode >= 200 && response.statusCode < 300);
              if (ok && !completer.isCompleted) {
                completer.complete(true);
              }
            })
            .catchError((_) {})
            .whenComplete(() {
              remaining--;
              if (remaining == 0 && !completer.isCompleted) {
                completer.complete(false);
              }
            }),
      );
    }

    final result = await completer.future;
    client.close();
    return result;
  }

  void dispose() {
    _disposed = true;
    _cancelRetry();
    _sub?.cancel();
    _sub = null;
    _initialized = false;
  }
}
