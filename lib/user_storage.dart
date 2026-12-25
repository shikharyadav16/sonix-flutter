import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import 'constants.dart';

class UserProfile {
  const UserProfile({
    required this.name,
    this.age = 0,
    this.language = 'English',
    this.email = '',
    this.photoUrl = '',
    this.googleId = '',
  });

  final String name;
  final int age;
  final String language;
  final String email;
  final String photoUrl;
  final String googleId;

  bool get isGoogleAccount => email.isNotEmpty || googleId.isNotEmpty;

  UserProfile copyWith({
    String? name,
    int? age,
    String? language,
    String? email,
    String? photoUrl,
    String? googleId,
  }) => UserProfile(
    name: name ?? this.name,
    age: age ?? this.age,
    language: language ?? this.language,
    email: email ?? this.email,
    photoUrl: photoUrl ?? this.photoUrl,
    googleId: googleId ?? this.googleId,
  );
}

class UserStorage {
  static const _keyOnboardingDone = 'sonix_onboarding_done';
  static const _keyUserName = 'sonix_user_name';
  static const _keyUserAge = 'sonix_user_age';
  static const _keyUserLanguage = 'sonix_user_language';
  static const _keyUserEmail = 'sonix_user_email';
  static const _keyUserPhotoUrl = 'sonix_user_photo_url';
  static const _keyUserGoogleId = 'sonix_user_google_id';
  static const _keyAuthToken = 'sonix_auth_token';

  static Future<bool> isOnboardingComplete() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyOnboardingDone) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> saveProfile({
    required String name,
    int age = 0,
    String language = 'English',
    String? email,
    String? photoUrl,
    String? googleId,
    String? authToken,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    String cleanName = name.trim();
    if (cleanName.length > AppConstants.maxFullNameLength) {
      cleanName = cleanName.substring(0, AppConstants.maxFullNameLength);
    }
    await prefs.setString(_keyUserName, cleanName);
    await prefs.setInt(_keyUserAge, age);
    await prefs.setString(_keyUserLanguage, language);
    if (email != null) {
      await prefs.setString(_keyUserEmail, email.trim());
    }
    if (photoUrl != null) {
      await prefs.setString(_keyUserPhotoUrl, photoUrl.trim());
    }
    if (googleId != null) {
      await prefs.setString(_keyUserGoogleId, googleId.trim());
    }
    if (authToken != null) {
      await prefs.setString(_keyAuthToken, authToken.trim());
    }
    await prefs.setBool(_keyOnboardingDone, true);
  }

  static Future<String?> getAuthToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_keyAuthToken);
      return (token == null || token.isEmpty) ? null : token;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveAuthToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAuthToken, token.trim());
  }

  static Future<void> signOutAccount() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyOnboardingDone);
    await prefs.remove(_keyUserName);
    await prefs.remove(_keyUserAge);
    await prefs.remove(_keyUserEmail);
    await prefs.remove(_keyUserPhotoUrl);
    await prefs.remove(_keyUserGoogleId);
    await prefs.remove(_keyAuthToken);
  }

  static Future<String> getLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyUserLanguage) ?? 'English';
    } catch (_) {
      return 'English';
    }
  }

  static Future<void> saveLanguage(String language) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyUserLanguage, language);
    } catch (_) {}
  }

  static Future<UserProfile?> getProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_keyUserName);
      final age = prefs.getInt(_keyUserAge) ?? 0;
      final lang = prefs.getString(_keyUserLanguage) ?? 'English';
      final email = prefs.getString(_keyUserEmail) ?? '';
      final photoUrl = prefs.getString(_keyUserPhotoUrl) ?? '';
      final googleId = prefs.getString(_keyUserGoogleId) ?? '';
      if (name != null && name.isNotEmpty) {
        return UserProfile(
          name: name,
          age: age,
          language: lang,
          email: email,
          photoUrl: photoUrl,
          googleId: googleId,
        );
      }
    } catch (_) {}
    return null;
  }

  static const _keyJarvisEnabled = 'sonix_jarvis_wake_word_enabled';

  static const _wakeSettings = 'sonix_wake_settings';
  static const wakePhrases = {
    'alexa': 'Alexa',
    'hey_mycroft': 'Hey Mycroft',
    'jarvis': 'Hey Jarvis',
  };
  static const wakeSensitivity = {
    'high': 'High',
    'normal': 'Balanced',
    'low': 'Low',
  };

  static Future<(String, String)> getWakeSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_wakeSettings);
    if (saved == null || saved.length != 2) return ('alexa', 'normal');
    return (
      wakePhrases.containsKey(saved.first) ? saved.first : 'alexa',
      wakeSensitivity.containsKey(saved.last) ? saved.last : 'normal',
    );
  }

  static Future<bool> saveWakeSettings(
    String phrase,
    String sensitivity,
  ) async {
    if (!wakePhrases.containsKey(phrase) ||
        !wakeSensitivity.containsKey(sensitivity)) {
      return false;
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.setStringList(_wakeSettings, [phrase, sensitivity]);
  }

  static Future<bool> isJarvisEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyJarvisEnabled) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> saveJarvisEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyJarvisEnabled, enabled);
    } catch (_) {}
  }

  static const _keyLikedSongs = 'sonix_liked_songs';
  static const _keyHistorySongs = 'sonix_history_songs';

  static Future<List<Map<String, dynamic>>> getLikedSongsRaw() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_keyLikedSongs);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final decoded = jsonDecode(jsonStr);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList();
        }
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveLikedSongsRaw(
    List<Map<String, dynamic>> songs,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLikedSongs, jsonEncode(songs));
  }

  static Future<List<Map<String, dynamic>>> getHistorySongsRaw() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_keyHistorySongs);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final decoded = jsonDecode(jsonStr);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList();
        }
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveHistorySongsRaw(
    List<Map<String, dynamic>> songs,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyHistorySongs, jsonEncode(songs));
    } catch (_) {}
  }

  static const _keyDownloads = 'sonix_pending_downloads';
  static const _keyCachedUpdate = 'sonix_cached_update_required';

  static Future<Map<String, dynamic>?> getCachedUpdateRequired() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyCachedUpdate);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveCachedUpdateRequired({
    required String latestVersion,
    required String updateUrl,
    required String message,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _keyCachedUpdate,
        jsonEncode({
          'latestVersion': latestVersion,
          'updateUrl': updateUrl,
          'message': message,
        }),
      );
    } catch (_) {}
  }

  static Future<void> clearCachedUpdateRequired() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyCachedUpdate);
    } catch (_) {}
  }

  static Future<Map<String, dynamic>> pendingDownloads() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyDownloads);
    return raw == null ? {} : jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<void> saveDownloads(Map<String, dynamic> jobs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyDownloads, jsonEncode(jobs));
  }

  static const _keyPlaylists = 'sonix_custom_playlists';

  static Future<List<Map<String, dynamic>>> getPlaylists() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_keyPlaylists);
    if (data == null) return [];
    return (jsonDecode(data) as List).cast<Map<String, dynamic>>();
  }

  static Future<bool> savePlaylists(List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.setString(_keyPlaylists, jsonEncode(items));
  }

  static const _keyOfflineSongs = 'sonix_offline_songs';

  static Future<List<Map<String, dynamic>>> getOfflineSongsRaw() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_keyOfflineSongs);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final decoded = jsonDecode(jsonStr);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList();
        }
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveOfflineSongsRaw(
    List<Map<String, dynamic>> songs,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyOfflineSongs, jsonEncode(songs));
    } catch (_) {}
  }

  static const _keySongQuality = 'sonix_song_quality';
  static const _keyCrossfadeSeconds = 'sonix_crossfade_seconds';
  static const _keyPlayerStyle = 'sonix_player_style';

  static Future<String?> getPlayerStyle() async {
    try {
      return (await SharedPreferences.getInstance()).getString(_keyPlayerStyle);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> savePlayerStyle(String style) async {
    try {
      return await (await SharedPreferences.getInstance()).setString(
        _keyPlayerStyle,
        style,
      );
    } catch (_) {
      return false;
    }
  }

  static const _keyThemeMode = 'sonix_theme_mode';

  static String _modeKey(String style) => '${_keyThemeMode}_$style';

  static Future<String> getThemeMode({
    String style = 'mono',
    String fallback = AppConstants.defaultTheme,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final mode =
          prefs.getString(_modeKey(style)) ??
          (style == 'mono' &&
                  (prefs.getString(_keyPlayerStyle) == 'original' ||
                      !prefs.containsKey(_keyPlayerStyle))
              ? prefs.getString(_keyThemeMode)
              : null);
      return const ['light', 'dark', 'system'].contains(mode)
          ? mode!
          : fallback;
    } catch (_) {
      return fallback;
    }
  }

  static Future<void> saveThemeMode(
    String mode, {
    String style = 'mono',
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_modeKey(style), mode);
    } catch (_) {}
  }

  static Future<String> getSongQuality() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keySongQuality) ??
          AppConstants.defaultSongQuality;
    } catch (_) {
      return AppConstants.defaultSongQuality;
    }
  }

  static Future<void> saveSongQuality(String quality) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keySongQuality, quality);
    } catch (_) {}
  }

  static Future<int> getCrossfadeSeconds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_keyCrossfadeSeconds) ??
          AppConstants.crossfadeDurationSeconds;
    } catch (_) {
      return AppConstants.crossfadeDurationSeconds;
    }
  }

  static Future<void> saveCrossfadeSeconds(int seconds) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keyCrossfadeSeconds, seconds);
    } catch (_) {}
  }

  static const _keyEqEnabled = 'sonix_eq_enabled';
  static const _keyEqPreset = 'sonix_eq_preset';
  static const _keyEqBands = 'sonix_eq_bands';
  static const _keyEqBassBoost = 'sonix_eq_bass_boost';

  static Future<bool> getEqualizerEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyEqEnabled) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> saveEqualizerEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyEqEnabled, enabled);
    } catch (_) {}
  }

  static Future<String> getEqualizerPreset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyEqPreset) ?? 'Flat';
    } catch (_) {
      return 'Flat';
    }
  }

  static Future<void> saveEqualizerPreset(String preset) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyEqPreset, preset);
    } catch (_) {}
  }

  static Future<List<double>> getEqualizerBands() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString(_keyEqBands);
      if (str != null && str.isNotEmpty) {
        final decoded = jsonDecode(str);
        if (decoded is List) {
          return decoded.map((e) => (e as num).toDouble()).toList();
        }
      }
    } catch (_) {}
    return [0.0, 0.0, 0.0, 0.0, 0.0];
  }

  static Future<void> saveEqualizerBands(List<double> bands) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyEqBands, jsonEncode(bands));
    } catch (_) {}
  }

  static Future<double> getEqualizerBassBoost() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getDouble(_keyEqBassBoost) ?? 0.0;
    } catch (_) {
      return 0.0;
    }
  }

  static Future<void> saveEqualizerBassBoost(double value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_keyEqBassBoost, value);
    } catch (_) {}
  }

  static const _keyRecentSearches = 'sonix_recent_searches';

  static Future<List<String>> getRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_keyRecentSearches) ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveRecentSearch(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_keyRecentSearches) ?? [];
      list.removeWhere((item) => item.toLowerCase() == clean.toLowerCase());
      list.insert(0, clean);
      if (list.length > 15) {
        list.removeRange(15, list.length);
      }
      await prefs.setStringList(_keyRecentSearches, list);
    } catch (_) {}
  }

  static Future<void> removeRecentSearch(String query) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_keyRecentSearches) ?? [];
      list.removeWhere(
        (item) => item.toLowerCase() == query.trim().toLowerCase(),
      );
      await prefs.setStringList(_keyRecentSearches, list);
    } catch (_) {}
  }

  static Future<void> clearRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyRecentSearches);
    } catch (_) {}
  }

  static const _keyRepeatMode = 'sonix_repeat_mode';
  static const _keyShuffle = 'sonix_shuffle';

  static Future<String> getRepeatMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyRepeatMode) ?? 'off';
    } catch (_) {
      return 'off';
    }
  }

  static Future<void> saveRepeatMode(String mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyRepeatMode, mode);
    } catch (_) {}
  }

  static Future<bool> getShuffle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyShuffle) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> saveShuffle(bool shuffle) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyShuffle, shuffle);
    } catch (_) {}
  }

  static Future<void> clearProfile() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyOnboardingDone);
    await prefs.remove(_keyUserName);
    await prefs.remove(_keyUserAge);
    await prefs.remove(_keyUserLanguage);
    await prefs.remove(_keyUserEmail);
    await prefs.remove(_keyUserPhotoUrl);
    await prefs.remove(_keyUserGoogleId);
    await prefs.remove(_keyAuthToken);
    await prefs.remove(_keyLikedSongs);
    await prefs.remove(_keyHistorySongs);
    await prefs.remove(_keyOfflineSongs);
    await prefs.remove(_keyPlaylists);
    await prefs.remove(_keyDownloads);
    await prefs.remove(_keyRecentSearches);
    await prefs.remove(_keySongQuality);
    await prefs.remove(_keyCrossfadeSeconds);
    await prefs.remove(_keyThemeMode);
    for (final key in prefs.getKeys().where(
      (k) => k.startsWith('${_keyThemeMode}_'),
    )) {
      await prefs.remove(key);
    }
    await prefs.remove(_keyPlayerStyle);
    await prefs.remove(_keyJarvisEnabled);
    await prefs.remove(_wakeSettings);
    await prefs.remove(_keyEqEnabled);
    await prefs.remove(_keyEqPreset);
    await prefs.remove(_keyEqBands);
    await prefs.remove(_keyEqBassBoost);
    await prefs.remove(_keyRepeatMode);
    await prefs.remove(_keyShuffle);
  }
}
