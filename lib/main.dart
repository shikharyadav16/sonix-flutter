import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:dart_des/dart_des.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'themes/player_style.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:audio_service/audio_service.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

import 'app_update_service.dart';
import 'audio_handler.dart';
import 'auth_service.dart';
import 'connectivity_service.dart';
import 'constants.dart';
import 'crossfade_player.dart';
import 'no_internet_screen.dart';
import 'onboarding_screen.dart';
import 'update_required_screen.dart';
import 'user_storage.dart';
import 'jarvis_service.dart';



part 'themes/library.dart';
part 'themes/now_playing.dart';
part 'themes/player_transition.dart';
part 'themes/editions.dart';
part 'settings.dart';
part 'jarvis_listening_overlay.dart';
part 'playlists.dart';
part 'downloads.dart';
part 'audio_quality.dart';
part 'search.dart';
part 'song_options.dart';

/// Two distinct playback modes.
enum PlaybackMode { suggestions, playlist }

/// Repeat playback modes for track queues.
enum PlaybackRepeatMode { off, all, one }

const _fallbackArt = AppConstants.fallbackArtworkUrl;
const _ink = AppConstants.colorInk;
const _muted = AppConstants.colorMuted;

/* -------------------------------------------------------------------------- */
/*                           CRYPTO & PARSING HELPERS                         */
/* -------------------------------------------------------------------------- */

/// Client-side Triple-DES / DES-ECB decryption of JioSaavn's encrypted_media_url.
/// Key is "38346591" with PKCS7 padding.
String? decryptMediaUrl(String? encryptedB64) {
  if (encryptedB64 == null || encryptedB64.trim().isEmpty) return null;
  try {
    final key = utf8.encode('38346591');
    final encryptedBytes = base64Decode(encryptedB64.trim());
    final des = DES(key: key, mode: DESMode.ECB, paddingType: DESPaddingType.PKCS7);
    final decryptedBytes = des.decrypt(encryptedBytes);
    final url = utf8.decode(decryptedBytes).trim();
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url.replaceFirst('http://', 'https://');
    }
  } catch (_) {}
  return null;
}

/// Generates stream URLs for all available bitrates from the decrypted base URL.
List<Map<String, dynamic>> buildQualityUrls(String? url) {
  if (url == null || url.isEmpty) return const [];
  final clean = url.replaceFirst('http://', 'https://');
  final base = clean.replaceAll(RegExp(r'_(96|160|320|48|12)\.mp4.*$'), '');
  return [
    {'quality': '320kbps', 'url': '${base}_320.mp4'},
    {'quality': '160kbps', 'url': '${base}_160.mp4'},
    {'quality': '96kbps', 'url': '${base}_96.mp4'},
    {'quality': '48kbps', 'url': '${base}_48.mp4'},
  ];
}

/// Decodes common HTML entities returned in JioSaavn text fields.
String decodeHtmlEntities(String? input) {
  if (input == null || input.isEmpty) return '';
  return input
      .replaceAll('&quot;', '"')
      .replaceAll('&amp;', '&')
      .replaceAll('&#039;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&copy;', '©')
      .trim();
}

/// Upgrades low-resolution JioSaavn artwork URLs to 500x500.
String upgradeArtwork(String? url) {
  if (url == null || url.isEmpty) return '';
  return url.replaceAll(RegExp(r'\d+x\d+'), '500x500');
}

/// Runs on a dedicated background isolate — zero impact on the Flutter UI thread!
List<String> _scanMusicDirectoriesInBackground(List<String> knownPaths) {
  final knownSet = knownPaths.toSet();
  final allowedExts = {
    '.mp3',
    '.m4a',
    '.aac',
    '.flac',
    '.wav',
    '.ogg',
    '.wma',
  };
  final found = <String>[];

  final targetDirNames = ['Music', 'Downloads', 'Download', 'Podcasts', 'Audiobooks', 'Recordings'];
  final candidateRoots = <String>[];
  if (!kIsWeb && Platform.isWindows) {
    final userProfile = Platform.environment['USERPROFILE'];
    if (userProfile != null && userProfile.isNotEmpty) {
      candidateRoots.add(userProfile);
    }
  } else {
    candidateRoots.addAll([
      '/storage/emulated/0',
      '/sdcard',
    ]);
  }

  final dirsToScan = <Directory>[];
  for (final root in candidateRoots) {
    for (final name in targetDirNames) {
      final d = Directory('$root/$name');
      try {
        if (d.existsSync()) {
          dirsToScan.add(d);
        }
      } catch (_) {}
    }
  }

  int dirsProcessed = 0;
  const maxDirs = 60;

  while (dirsToScan.isNotEmpty && dirsProcessed < maxDirs) {
    final dir = dirsToScan.removeAt(0);
    dirsProcessed++;

    try {
      final entities = dir.listSync(followLinks: false);
      for (final entity in entities) {
        final path = entity.path;
        final lower = path.toLowerCase();
        if (lower.contains('whatsapp') ||
            lower.contains('com.whatsapp') ||
            lower.endsWith('.opus')) {
          continue;
        }

        if (entity is File) {
          if (allowedExts.any((ext) => lower.endsWith(ext))) {
            if (!knownSet.contains(path)) {
              knownSet.add(path);
              found.add(path);
            }
          }
        } else if (entity is Directory) {
          final dirName = path.split(Platform.pathSeparator).last;
          if (!dirName.startsWith('.') && dirName.toLowerCase() != 'android') {
            dirsToScan.add(entity);
          }
        }
      }
    } catch (_) {}
  }

  return found;
}

/* -------------------------------------------------------------------------- */
/*                                   MODELS                                   */
/* -------------------------------------------------------------------------- */

class Song {
  Song({
    required this.id,
    required this.title,
    required this.artist,
    this.album = '',
    this.artwork = '',
    this.duration = 0,
    this.streamUrl,
    this.downloadUrls = const [],
  });

  final String id, title, artist, album, artwork;
  final int duration;
  final String? streamUrl;
  final List<Map<String, dynamic>> downloadUrls;

  factory Song.fromJson(Map<String, dynamic> json) {
    final moreInfo = json['more_info'] is Map ? json['more_info'] as Map : null;

    // 1. Artwork URL
    String artworkUrl = '';
    final rawImage = json['image'] ?? json['artwork'];
    if (rawImage is String) {
      artworkUrl = upgradeArtwork(rawImage);
    } else if (rawImage is List) {
      final images = rawImage.whereType<Map>().toList();
      final image = images.firstWhere(
        (item) => item['quality'] == '500x500',
        orElse: () => images.isEmpty ? const {} : images.last,
      );
      artworkUrl = upgradeArtwork('${image['url'] ?? ''}');
    }

    // 2. Title
    final rawTitle = json['title'] ?? json['song'] ?? json['name'] ?? 'Unknown title';
    final title = decodeHtmlEntities('$rawTitle');

    // 3. Artist name extraction
    String artist = '';
    if (moreInfo != null && moreInfo['artistMap'] is Map) {
      final am = moreInfo['artistMap'] as Map;
      final primary = am['primary_artists'] as List? ?? const [];
      final primaryNames = primary
          .whereType<Map>()
          .map((a) => decodeHtmlEntities(a['name']?.toString()))
          .where((n) => n.isNotEmpty)
          .join(', ');
      if (primaryNames.isNotEmpty) artist = primaryNames;
    }
    if (artist.isEmpty && json['artists'] is Map) {
      final primary = json['artists']['primary'] as List? ?? const [];
      final names = primary
          .whereType<Map>()
          .map((a) => decodeHtmlEntities(a['name']?.toString()))
          .where((n) => n.isNotEmpty)
          .join(', ');
      if (names.isNotEmpty) artist = names;
    }
    if (artist.isEmpty) {
      final rawArtist = json['primaryArtists'] ??
          json['singers'] ??
          json['artist'] ??
          json['subtitle'] ??
          'Unknown artist';
      artist = decodeHtmlEntities('$rawArtist');
    }

    // 4. Album name
    String albumName = '';
    if (moreInfo != null && moreInfo['album'] != null) {
      albumName = decodeHtmlEntities('${moreInfo['album']}');
    } else if (json['album'] is Map) {
      albumName = decodeHtmlEntities('${json['album']['name'] ?? ''}');
    } else if (json['album'] != null) {
      albumName = decodeHtmlEntities('${json['album']}');
    }

    // 5. Duration in seconds
    int duration = 0;
    if (moreInfo != null && moreInfo['duration'] != null) {
      duration = int.tryParse('${moreInfo['duration']}') ?? 0;
    } else if (json['duration'] != null) {
      duration = int.tryParse('${json['duration']}') ?? 0;
    }

    // 6. Audio stream and download URLs (decrypt on-the-fly if needed)
    List<Map<String, dynamic>> urls = [];
    final existingUrls = json['downloadUrl'] ?? json['downloadUrls'];
    if (existingUrls is List && existingUrls.isNotEmpty) {
      urls = existingUrls
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    if (urls.isEmpty) {
      final encryptedUrl = (moreInfo?['encrypted_media_url'] ??
              moreInfo?['encrypted_media_path'] ??
              json['encrypted_media_url']) as String?;
      if (encryptedUrl != null && encryptedUrl.isNotEmpty) {
        final decrypted = decryptMediaUrl(encryptedUrl);
        if (decrypted != null) {
          urls = buildQualityUrls(decrypted);
          final best = moreInfo?['320kbps'] ?? json['320kbps'];
          if (best == false || best == 'false' || best == '0' || best == 0) {
            urls = urls.where((u) => u['quality'] != '320kbps').toList();
          }
        }
      }
    }

    final rawStream = json['streamUrl'] ?? json['audioUrl'];
    final streamUrl = urls.isEmpty || '${json['id']}'.startsWith('offline_')
        ? rawStream as String?
        : _selectAudio(urls, rawStream);

    return Song(
      id: '${json['id'] ?? title}',
      title: title.isEmpty ? 'Unknown title' : title,
      artist: artist.isEmpty ? 'Unknown artist' : artist,
      album: albumName,
      artwork: artworkUrl,
      duration: duration,
      streamUrl: streamUrl,
      downloadUrls: urls,
    );
  }

  Song copyWith({
    String? streamUrl,
    List<Map<String, dynamic>>? downloadUrls,
  }) => Song(
    id: id,
    title: title,
    artist: artist,
    album: album,
    artwork: artwork,
    duration: duration,
    streamUrl: streamUrl ?? this.streamUrl,
    downloadUrls: downloadUrls ?? this.downloadUrls,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'artist': artist,
    'album': album,
    'artwork': artwork,
    'image': [
      {'quality': '500x500', 'url': artwork},
    ],
    'duration': duration,
    'streamUrl': streamUrl,
    'audioUrl': streamUrl,
    'downloadUrl': downloadUrls,
  };
}

class LyricLine {
  const LyricLine(this.time, this.text);
  final double time;
  final String text;
}

class Playlist {
  Playlist({
    required this.id,
    required this.title,
    this.description = '',
    this.artwork = '',
    this.url = '',
    this.language = '',
    this.songCount = 0,
    this.songs = const [],
    this.type = 'PLAYLIST',
  });

  final String id;
  final String title;
  final String description;
  final String artwork;
  final String url;
  final String language;
  final int songCount;
  final List<Song> songs;
  final String type;

  Playlist copyWith({
    String? id,
    String? title,
    String? description,
    String? artwork,
    String? url,
    String? language,
    int? songCount,
    List<Song>? songs,
    String? type,
  }) => Playlist(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    artwork: artwork ?? this.artwork,
    url: url ?? this.url,
    language: language ?? this.language,
    songCount: songCount ?? this.songCount,
    songs: songs ?? this.songs,
    type: type ?? this.type,
  );

  factory Playlist.fromJson(Map<String, dynamic> json) {
    String artworkUrl = '';
    final rawImage = json['image'] ?? json['artwork'];
    if (rawImage is String) {
      artworkUrl = upgradeArtwork(rawImage);
    } else if (rawImage is List) {
      final images = rawImage.whereType<Map>().toList();
      final image = images.firstWhere(
        (item) => item['quality'] == '500x500',
        orElse: () => images.isEmpty ? const {} : images.last,
      );
      artworkUrl = upgradeArtwork('${image['url'] ?? ''}');
    }

    final songsRaw = json['songs'] ?? json['list'];
    final songsList = (songsRaw is List ? songsRaw : const [])
        .whereType<Map>()
        .map((item) => Song.fromJson(Map<String, dynamic>.from(item)))
        .toList();

    final count = int.tryParse(
          '${json['songCount'] ?? json['list_count'] ?? json['more_info']?['song_count'] ?? songsList.length}',
        ) ??
        songsList.length;

    return Playlist(
      id: '${json['id'] ?? json['listid'] ?? ''}',
      title: decodeHtmlEntities(
        '${json['title'] ?? json['name'] ?? json['listname'] ?? 'Playlist'}',
      ),
      description: decodeHtmlEntities(
        '${json['description'] ?? json['subtitle'] ?? json['header_desc'] ?? ''}',
      ),
      artwork: artworkUrl,
      url: '${json['url'] ?? json['permaUrl'] ?? json['perma_url'] ?? ''}',
      language: '${json['language'] ?? ''}',
      songCount: count,
      songs: songsList,
      type: json['type']?.toString().toUpperCase() ?? 'PLAYLIST',
    );
  }
}

class Artist {
  Artist({
    required this.id,
    required this.name,
    this.image = '',
    this.role = 'Artist',
  });

  final String id;
  final String name;
  final String image;
  final String role;

  factory Artist.fromJson(Map<String, dynamic> json) {
    final rawImage = json['image']?.toString() ?? '';
    final name = decodeHtmlEntities(
      json['name']?.toString() ?? json['title']?.toString() ?? 'Artist',
    );
    return Artist(
      id: '${json['id'] ?? ''}',
      name: name.isEmpty ? 'Artist' : name,
      image: upgradeArtwork(rawImage),
      role: decodeHtmlEntities(json['role']?.toString() ?? 'Artist'),
    );
  }

  Playlist toPlaylist() => Playlist(
    id: id,
    title: name,
    description: role.isNotEmpty ? role : 'Artist',
    artwork: image,
    songCount: 0,
    songs: const [],
    type: 'ARTIST',
  );
}

class Album {
  Album({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.artwork = '',
    this.year = '',
    this.songCount = 0,
    this.songs = const [],
  });

  final String id;
  final String title;
  final String subtitle;
  final String artwork;
  final String year;
  final int songCount;
  final List<Song> songs;

  factory Album.fromJson(Map<String, dynamic> json) {
    final rawImage = json['image']?.toString() ?? json['artwork']?.toString() ?? '';
    final title = decodeHtmlEntities(
      json['title']?.toString() ?? json['name']?.toString() ?? 'Album',
    );
    final subtitle = decodeHtmlEntities(
      json['subtitle']?.toString() ?? json['header_desc']?.toString() ?? '',
    );
    final count = int.tryParse(
          '${json['songCount'] ?? json['more_info']?['song_count'] ?? json['list_count'] ?? 0}',
        ) ??
        0;
    final year = json['year']?.toString() ?? '';

    final songsRaw = json['songs'] ?? json['list'];
    final songsList = (songsRaw is List ? songsRaw : const [])
        .whereType<Map>()
        .map((item) => Song.fromJson(Map<String, dynamic>.from(item)))
        .toList();

    return Album(
      id: '${json['id'] ?? ''}',
      title: title.isEmpty ? 'Album' : title,
      subtitle: subtitle,
      artwork: upgradeArtwork(rawImage),
      year: year,
      songCount: count > 0 ? count : songsList.length,
      songs: songsList,
    );
  }

  Playlist toPlaylist() => Playlist(
    id: id,
    title: title,
    description: subtitle.isNotEmpty ? subtitle : (year.isNotEmpty ? 'Album • $year' : 'Album'),
    artwork: artwork,
    songCount: songCount,
    songs: songs,
    type: 'ALBUM',
  );
}

class SearchSuggestion {
  const SearchSuggestion({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.image,
    this.permaUrl = '',
  });

  final String id;
  final String type; // 'song', 'artist', 'album', 'playlist'
  final String title;
  final String subtitle;
  final String image;
  final String permaUrl;

  bool get isSong => type == 'song';
  bool get isArtist => type == 'artist';
  bool get isAlbum => type == 'album';
  bool get isPlaylist => type == 'playlist';
}

/* -------------------------------------------------------------------------- */
/*                                    API                                     */
/* -------------------------------------------------------------------------- */

class Api {
  /// Search artists directly from JioSaavn public API.
  static Future<List<Artist>> searchArtists(String query, {int n = 10, int page = 1}) async {
    final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
      '__call': 'search.getArtistResults',
      'q': query,
      'p': '$page',
      'n': '$n',
      '_format': 'json',
      '_marker': '0',
      'api_version': '4',
      'ctx': 'web6dot0',
    });
    final response = await http.get(uri, headers: AppConstants.saavnHeaders);
    if (response.statusCode >= 400) throw Exception('Search artists failed');
    final data = jsonDecode(response.body);
    final results = (data['results'] ?? data['artists']) as List? ?? const [];
    return results
        .whereType<Map>()
        .map((item) => Artist.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Search albums directly from JioSaavn public API.
  static Future<List<Album>> searchAlbums(String query, {int n = 10, int page = 1}) async {
    final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
      '__call': 'search.getAlbumResults',
      'q': query,
      'p': '$page',
      'n': '$n',
      '_format': 'json',
      '_marker': '0',
      'api_version': '4',
      'ctx': 'web6dot0',
    });
    final response = await http.get(uri, headers: AppConstants.saavnHeaders);
    if (response.statusCode >= 400) throw Exception('Search albums failed');
    final data = jsonDecode(response.body);
    final results = (data['results'] ?? data['albums']) as List? ?? const [];
    return results
        .whereType<Map>()
        .map((item) => Album.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Search songs directly from JioSaavn public API.
  static Future<List<Song>> searchSongs(String query, {int n = 20, int page = 1}) async {
    final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
      '__call': 'search.getResults',
      'q': query,
      'p': '$page',
      'n': '$n',
      '_format': 'json',
      '_marker': '0',
      'api_version': '4',
      'ctx': 'web6dot0',
    });
    final response = await http.get(uri, headers: AppConstants.saavnHeaders);
    if (response.statusCode >= 400) throw Exception('Search songs failed');
    final data = jsonDecode(response.body);
    final results = (data['results'] ?? data['songs']) as List? ?? const [];
    return results
        .whereType<Map>()
        .map((item) => Song.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Search playlists directly from JioSaavn public API.
  static Future<List<Playlist>> searchPlaylists(String query, {int n = 20, int page = 1}) async {
    final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
      '__call': 'search.getPlaylistResults',
      'q': query,
      'p': '$page',
      'n': '$n',
      '_format': 'json',
      '_marker': '0',
      'api_version': '4',
      'ctx': 'web6dot0',
    });
    final response = await http.get(uri, headers: AppConstants.saavnHeaders);
    if (response.statusCode >= 400) throw Exception('Search playlists failed');
    final data = jsonDecode(response.body);
    final results = data['results'] as List? ?? const [];
    return results
        .whereType<Map>()
        .map((item) => Playlist.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Autocomplete live search suggestions across songs, artists, albums, and playlists.
  static Future<List<SearchSuggestion>> getSuggestions(String query, {int limit = 16}) async {
    final q = query.trim();
    if (q.isEmpty) return [];

    try {
      final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
        '__call': 'autocomplete.get',
        'query': q,
        '_format': 'json',
        '_marker': '0',
        'api_version': '4',
        'ctx': 'web6dot0',
      });
      final response = await http.get(uri, headers: AppConstants.saavnHeaders);
      if (response.statusCode >= 400) return [];

      final dynamic decoded = jsonDecode(response.body);
      if (decoded is! Map) return [];

      const buckets = ['topquery', 'songs', 'artists', 'albums', 'playlists'];
      final out = <SearchSuggestion>[];
      final seen = <String>{};

      String normaliseSuggestType(dynamic t, String fallback) {
        final s = (t?.toString() ?? fallback).toLowerCase();
        if (s.startsWith('song') || s.startsWith('track')) return 'song';
        if (s.startsWith('album')) return 'album';
        if (s.startsWith('artist') || s.startsWith('singer')) return 'artist';
        if (s.startsWith('playlist')) return 'playlist';
        return fallback.endsWith('s') ? fallback.substring(0, fallback.length - 1) : fallback;
      }

      for (final bucket in buckets) {
        final bData = decoded[bucket];
        if (bData is! Map) continue;
        final rows = bData['data'];
        if (rows is! List) continue;

        for (final item in rows) {
          if (item is! Map) continue;
          final id = item['id']?.toString() ?? '';
          if (id.isEmpty) continue;

          final type = normaliseSuggestType(item['type'], bucket);
          final key = '$type:$id';
          if (seen.contains(key)) continue;
          seen.add(key);

          final rawTitle = item['title']?.toString() ?? item['name']?.toString() ?? '';
          final rawSubtitle = item['subtitle']?.toString() ??
              item['description']?.toString() ??
              item['extra']?.toString() ??
              '';
          final rawImage = item['image']?.toString() ?? item['artwork']?.toString() ?? '';

          out.add(
            SearchSuggestion(
              id: id,
              type: type,
              title: decodeHtmlEntities(rawTitle),
              subtitle: decodeHtmlEntities(rawSubtitle),
              image: upgradeArtwork(rawImage),
              permaUrl: item['perma_url']?.toString() ?? item['url']?.toString() ?? '',
            ),
          );
          if (out.length >= limit) break;
        }
        if (out.length >= limit) break;
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  /// Fetch full song details and decrypted streams directly from JioSaavn.
  static Future<Map<String, dynamic>?> details(String id) async {
    final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
      '__call': 'song.getDetails',
      'pids': id,
      '_format': 'json',
      '_marker': '0',
      'api_version': '4',
      'ctx': 'web6dot0',
    });
    final response = await http.get(uri, headers: AppConstants.saavnHeaders);
    if (response.statusCode >= 400) return null;
    final data = jsonDecode(response.body);
    List? songs = data['songs'] as List?;
    if (songs == null || songs.isEmpty) {
      final fallbackUri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
        '__call': 'webapi.get',
        'token': id,
        'type': 'song',
        '_format': 'json',
        '_marker': '0',
        'api_version': '4',
        'ctx': 'web6dot0',
      });
      final fbRes = await http.get(fallbackUri, headers: AppConstants.saavnHeaders);
      if (fbRes.statusCode < 400) {
        final fbData = jsonDecode(fbRes.body);
        if (fbData is Map && fbData['songs'] is List) {
          songs = fbData['songs'] as List;
        } else if (fbData is Map && fbData.containsKey('id')) {
          songs = [fbData];
        }
      }
    }
    if (songs != null && songs.isNotEmpty) {
      final rawSong = Map<String, dynamic>.from(songs.first as Map);
      final parsedSong = Song.fromJson(rawSong);
      return parsedSong.toJson();
    }
    return null;
  }

  static final Map<String, String> _stationCache = {};

  /// Create radio station for song using webradio.createStation (or webradio.createEntityStation fallback).
  static Future<String?> createStation(String songId) async {
    if (_stationCache.containsKey(songId)) {
      return _stationCache[songId];
    }
    // 1. Try webradio.createStation with pid
    try {
      final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
        '__call': 'webradio.createStation',
        'pid': songId,
        '_format': 'json',
        '_marker': '0',
        'ctx': 'android',
        'api_version': '4',
      });
      final res = await http.get(uri, headers: AppConstants.saavnHeaders);
      if (res.statusCode < 400) {
        final data = jsonDecode(res.body);
        if (data is Map && data['stationid'] != null) {
          final sid = data['stationid'].toString().trim();
          if (sid.isNotEmpty) {
            _stationCache[songId] = sid;
            return sid;
          }
        }
      }
    } catch (_) {}

    // 2. Fallback: webradio.createEntityStation with entity_id: ["<songId>"], entity_type: "queue"
    try {
      final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
        '__call': 'webradio.createEntityStation',
        'entity_id': jsonEncode([songId]),
        'entity_type': 'queue',
        '_format': 'json',
        '_marker': '0',
        'ctx': 'android',
        'api_version': '4',
      });
      final res = await http.get(uri, headers: AppConstants.saavnHeaders);
      if (res.statusCode < 400) {
        final data = jsonDecode(res.body);
        if (data is Map && data['stationid'] != null) {
          final sid = data['stationid'].toString().trim();
          if (sid.isNotEmpty) {
            _stationCache[songId] = sid;
            return sid;
          }
        }
      }
    } catch (_) {}

    return null;
  }

  /// Fetch next suggested songs via webradio.getSong
  static Future<List<Song>> suggestions(String songId,
      {int limit = AppConstants.suggestionsBatchSize}) async {
    try {
      final stationId = await createStation(songId);
      if (stationId != null && stationId.isNotEmpty) {
        final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
          '__call': 'webradio.getSong',
          'stationid': stationId,
          'k': '$limit',
          'next': '1',
          'type': 'freemium',
          '_format': 'json',
          '_marker': '0',
          'ctx': 'android',
          'api_version': '4',
        });
        final response = await http.get(uri, headers: AppConstants.saavnHeaders);
        if (response.statusCode < 400) {
          final data = jsonDecode(response.body);
          if (data is Map) {
            if (data['error'] != null) {
              _stationCache.remove(songId);
            }
            if (data['stationid'] != null) {
              _stationCache[songId] = data['stationid'].toString().trim();
            }
            final List<Song> results = [];
            final seenIds = <String>{songId};
            for (int i = 0; i < limit + 10; i++) {
              final key = '$i';
              if (data.containsKey(key)) {
                final entry = data[key];
                if (entry is Map && entry['song'] is Map) {
                  final songMap = Map<String, dynamic>.from(entry['song'] as Map);
                  final s = Song.fromJson(songMap);
                  if (s.id.isNotEmpty && !seenIds.contains(s.id)) {
                    seenIds.add(s.id);
                    results.add(s);
                  }
                }
              }
            }
            if (results.isNotEmpty) {
              return results.take(limit).toList();
            }
          }
        }
      }
    } catch (_) {}
    return [];
  }

  /// Playlist details directly from JioSaavn.
  static Future<Playlist?> playlist(String id,
      {int limit = AppConstants.playlistFetchLimit}) async {
    try {
      // 1. Try playlist.getDetails with listid
      final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
        '__call': 'playlist.getDetails',
        'listid': id,
        '_format': 'json',
        '_marker': '0',
        'api_version': '4',
        'ctx': 'web6dot0',
      });
      final response = await http.get(uri, headers: AppConstants.saavnHeaders);
      if (response.statusCode < 400) {
        final data = jsonDecode(response.body);
        if (data is Map && (data.containsKey('id') || data.containsKey('listid') || data.containsKey('songs') || data.containsKey('list'))) {
          return Playlist.fromJson(Map<String, dynamic>.from(data));
        }
      }

      // 2. Fallback: webapi.get with token
      final tokenUri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
        '__call': 'webapi.get',
        'token': id,
        'type': 'playlist',
        '_format': 'json',
        '_marker': '0',
        'api_version': '4',
        'ctx': 'web6dot0',
      });
      final tokenRes = await http.get(tokenUri, headers: AppConstants.saavnHeaders);
      if (tokenRes.statusCode < 400) {
        final data = jsonDecode(tokenRes.body);
        if (data is Map && (data.containsKey('id') || data.containsKey('songs') || data.containsKey('list'))) {
          return Playlist.fromJson(Map<String, dynamic>.from(data));
        }
      }
    } catch (_) {}
    return null;
  }

  /// Album details directly from JioSaavn.
  static Future<Playlist?> album(String id) async {
    try {
      final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
        '__call': 'content.getAlbumDetails',
        'albumid': id,
        '_format': 'json',
        '_marker': '0',
        'api_version': '4',
        'ctx': 'web6dot0',
      });
      final res = await http.get(uri, headers: AppConstants.saavnHeaders);
      if (res.statusCode < 400) {
        final data = jsonDecode(res.body);
        if (data is Map && (data.containsKey('id') || data.containsKey('list') || data.containsKey('songs'))) {
          return Album.fromJson(Map<String, dynamic>.from(data)).toPlaylist();
        }
      }
      final fbUri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
        '__call': 'webapi.get',
        'token': id,
        'type': 'album',
        '_format': 'json',
        '_marker': '0',
        'api_version': '4',
        'ctx': 'web6dot0',
      });
      final fbRes = await http.get(fbUri, headers: AppConstants.saavnHeaders);
      if (fbRes.statusCode < 400) {
        final data = jsonDecode(fbRes.body);
        if (data is Map && (data.containsKey('id') || data.containsKey('list') || data.containsKey('songs'))) {
          return Album.fromJson(Map<String, dynamic>.from(data)).toPlaylist();
        }
      }
    } catch (_) {}
    return null;
  }

  /// Artist details and top songs directly from JioSaavn.
  static Future<Playlist?> artist(String id) async {
    try {
      final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
        '__call': 'artist.getArtistPageDetails',
        'artistId': id,
        'n_song': '50',
        'n_album': '10',
        '_format': 'json',
        '_marker': '0',
        'api_version': '4',
        'ctx': 'web6dot0',
      });
      final res = await http.get(uri, headers: AppConstants.saavnHeaders);
      if (res.statusCode < 400) {
        final data = jsonDecode(res.body);
        if (data is Map) {
          final top = (data['topSongs'] ?? data['songs']) as List? ?? const [];
          final songs = top
              .whereType<Map>()
              .map((item) => Song.fromJson(Map<String, dynamic>.from(item)))
              .toList();
          final name = decodeHtmlEntities(data['name']?.toString() ?? 'Artist');
          final rawImage = data['image']?.toString() ?? '';
          return Playlist(
            id: id,
            title: name,
            description: 'Top Songs by $name',
            artwork: upgradeArtwork(rawImage),
            songCount: songs.length,
            songs: songs,
            type: 'ARTIST',
          );
        }
      }
    } catch (_) {}
    return null;
  }

  /// Synced or plain lyrics (LRCLIB prioritized for sync timestamps, JioSaavn fallback).
  static Future<Map<String, dynamic>?> lyrics(Song song) async {
    // 1. LRCLIB for timestamped synced lyrics
    try {
      final lrclibData = await _lrclibFallback(song);
      if (lrclibData != null &&
          ((lrclibData['syncedLyrics'] != null && '${lrclibData['syncedLyrics']}'.trim().isNotEmpty) ||
           (lrclibData['plainLyrics'] != null && '${lrclibData['plainLyrics']}'.trim().isNotEmpty))) {
        return lrclibData;
      }
    } catch (_) {}

    // 2. JioSaavn lyrics fallback
    try {
      final uri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
        '__call': 'song.getDetails',
        'pids': song.id,
        '_format': 'json',
        '_marker': '0',
        'api_version': '4',
        'ctx': 'web6dot0',
      });
      final res = await http
          .get(uri, headers: AppConstants.saavnHeaders)
          .timeout(const Duration(seconds: 5));
      if (res.statusCode < 400) {
        final data = jsonDecode(res.body);
        final songs = data['songs'] as List?;
        if (songs != null && songs.isNotEmpty) {
          final s = songs.first;
          final lyricsId = s['more_info']?['lyrics_id'];
          if (lyricsId != null && '$lyricsId'.isNotEmpty) {
            final lyrUri = Uri.parse(AppConstants.saavnApiBaseUrl).replace(queryParameters: {
              '__call': 'lyrics.getLyrics',
              'lyrics_id': '$lyricsId',
              '_format': 'json',
              '_marker': '0',
              'api_version': '4',
              'ctx': 'web6dot0',
            });
            final lyrRes = await http
                .get(lyrUri, headers: AppConstants.saavnHeaders)
                .timeout(const Duration(seconds: 5));
            if (lyrRes.statusCode < 400) {
              final lyrData = jsonDecode(lyrRes.body);
              final rawLyrics = lyrData['lyrics'] ?? lyrData['lyrics_text'] ?? lyrData['data']?['lyrics'];
              if (rawLyrics != null && '$rawLyrics'.isNotEmpty) {
                final cleaned = decodeHtmlEntities('$rawLyrics')
                    .replaceAll('<br>', '\n')
                    .replaceAll('<br/>', '\n');
                return {
                  'syncedLyrics': null,
                  'plainLyrics': cleaned,
                };
              }
            }
          }
        }
      }
    } catch (_) {}

    return null;
  }

  /// LRCLIB lookup helper for lyrics.
  static Future<Map<String, dynamic>?> _lrclibFallback(Song song) async {
    final artist = song.artist
        .split(RegExp(r',|&|feat\.|ft\.', caseSensitive: false))
        .first
        .trim();
    final uri = Uri.parse('https://lrclib.net/api/get').replace(
      queryParameters: {
        'track_name': song.title,
        'artist_name': artist,
        if (song.album.isNotEmpty) 'album_name': song.album,
        if (song.duration > 0) 'duration': '${song.duration}',
      },
    );
    final response = await http
        .get(uri)
        .timeout(const Duration(seconds: 5));
    return response.statusCode == 200
        ? jsonDecode(response.body) as Map<String, dynamic>
        : null;
  }
}

List<LyricLine> parseLyrics(String? source) {
  if (source == null) return [];
  final result = <LyricLine>[];
  final pattern = RegExp(r'\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]');
  for (final raw in source.split('\n')) {
    final match = pattern.firstMatch(raw.trim());
    if (match == null) continue;
    final fraction = match.group(3) == null
        ? 0.0
        : double.parse('0.${match.group(3)}');
    final text = raw.replaceAll(pattern, '').trim();
    result.add(
      LyricLine(
        int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!) + fraction,
        text.isEmpty ? '♪' : text,
      ),
    );
  }
  result.sort((a, b) => a.time.compareTo(b.time));
  return result;
}

/* -------------------------------------------------------------------------- */
/*                                 STATIC DATA                                */
/* -------------------------------------------------------------------------- */

final _speedDialSongs = <Song>[
  // Page 1
  Song(
    id: '3IoDK8qI',
    title: 'Levitating',
    artist: 'Dua Lipa',
    album: 'Future Nostalgia',
    artwork:
        'https://c.saavncdn.com/665/Future-Nostalgia-English-2020-20260306223201-500x500.jpg',
  ),
  Song(
    id: 'v4xkJtw9',
    title: 'Take Me Out',
    artist: 'Franz Ferdinand',
    album: 'Franz Ferdinand',
    artwork:
        'https://c.saavncdn.com/074/Fita-Perdida-Soul-Blues-Vol-1-Portuguese-2026-20251223100039-500x500.jpg',
  ),
  Song(
    id: '8Ti1DvzG',
    title: 'Sweater Weather',
    artist: 'The Neighbourhood',
    album: 'I Love You.',
    artwork:
        'https://c.saavncdn.com/834/I-Love-You--English-2013-20220323205211-500x500.jpg',
  ),
  Song(
    id: 'Rf0Y2Hfl',
    title: 'The Hills',
    artist: 'The Weeknd',
    album: 'Beauty Behind the Madness',
    artwork:
        'https://c.saavncdn.com/464/The-Hills-English-2015-500x500.jpg',
  ),
  Song(
    id: 'CG4tAd4L',
    title: 'Lose Yourself',
    artist: 'Eminem',
    album: 'Curtain Call: The Hits',
    artwork:
        'https://c.saavncdn.com/810/Just-Lose-It-English-2004-20190314081750-500x500.jpg',
  ),
  Song(
    id: 'o008byuo',
    title: 'Animals',
    artist: 'Martin Garrix',
    album: 'Gold Skies',
    artwork:
        'https://c.saavncdn.com/732/Now-That-s-What-I-Call-EDM-2014-2014-500x500.jpg',
  ),
  Song(
    id: 'L3Sv41-x',
    title: 'Do I Wanna Know?',
    artist: 'Arctic Monkeys',
    album: 'AM',
    artwork:
        'https://c.saavncdn.com/267/Do-I-Wanna-Know-Unknown-2013-20221004085010-500x500.jpg',
  ),
  Song(
    id: '-Q6Q6kd-',
    title: "Ain't No Sunshine",
    artist: 'Bill Withers',
    album: 'Just as I Am',
    artwork:
        'https://c.saavncdn.com/894/Love-Ballads-Vol-2-English-2015-500x500.jpg',
  ),
  Song(
    id: '3-YCxCgm',
    title: 'Uptown Funk',
    artist: 'Mark Ronson ft. Bruno Mars',
    album: 'Uptown Special',
    artwork:
        'https://c.saavncdn.com/797/Uptown-Special-English-2015-20200916193614-500x500.jpg',
  ),

  // Page 2
  Song(
    id: 'vFL4IlAt',
    title: 'Teenage Dream',
    artist: 'Katy Perry',
    album: 'Teenage Dream',
    artwork:
        'https://c.saavncdn.com/349/Love-Songs-2010s-English-2026-20260923163739-500x500.jpg',
  ),
  Song(
    id: 'hY3DnlHM',
    title: 'Boulevard of Broken Dreams',
    artist: 'Green Day',
    album: 'American Idiot',
    artwork:
        'https://c.saavncdn.com/891/Boulevard-of-Broken-Dreams-English-2009-20190607050628-500x500.jpg',
  ),
  Song(
    id: 'aNiYDMgM',
    title: 'Rather Be',
    artist: 'Clean Bandit',
    album: 'New Eyes',
    artwork:
        'https://c.saavncdn.com/636/Rather-Be-feat-Jess-Glynne--English-2014-20190607044522-500x500.jpg',
  ),
  Song(
    id: 'V25xkriv',
    title: 'Earned It',
    artist: 'The Weeknd',
    album: 'Fifty Shades of Grey',
    artwork:
        'https://c.saavncdn.com/396/The-Highlights-English-2021-20240207045714-500x500.jpg',
  ),
  Song(
    id: 'ddiNyJMU',
    title: 'Counting Stars',
    artist: 'OneRepublic',
    album: 'Native',
    artwork:
        'https://c.saavncdn.com/574/Native-English-2014-20250626055252-500x500.jpg',
  ),
  Song(
    id: 'd0gj_v_e',
    title: 'Riptide',
    artist: 'Vance Joy',
    album: 'Dream Your Life Away',
    artwork:
        'https://c.saavncdn.com/653/Dream-Your-Life-Away-English-2014-20190607044515-500x500.jpg',
  ),
  Song(
    id: 'qlZqBC5n',
    title: 'The Nights',
    artist: 'Avicii',
    album: 'The Days / Nights',
    artwork:
        'https://c.saavncdn.com/148/2014-Vibes-English-2026-20260605203017-500x500.jpg',
  ),
  Song(
    id: 'cst2LxFR',
    title: 'Without Me',
    artist: 'Eminem',
    album: 'The Eminem Show',
    artwork:
        'https://c.saavncdn.com/020/The-Eminem-Show-Unknown-2007-20250826100622-500x500.jpg',
  ),
  Song(
    id: 'XJ2N9gez',
    title: 'Payphone',
    artist: 'Maroon 5',
    album: 'Overexposed',
    artwork:
        'https://c.saavncdn.com/057/Payphone-2012-500x500.jpg',
  ),

  // Page 3
  Song(
    id: '3g5G9QTu',
    title: 'Demons',
    artist: 'Imagine Dragons',
    album: 'Night Visions',
    artwork:
        'https://c.saavncdn.com/210/Night-Visions-2013-500x500.jpg',
  ),
  Song(
    id: 'sG5akHmg',
    title: 'Stolen Dance',
    artist: 'Milky Chance',
    album: 'Sadnecessary',
    artwork:
        'https://c.saavncdn.com/160/Sadnecessary-English-2013-20220204225002-500x500.jpg',
  ),
  Song(
    id: 'AbFGQGPX',
    title: 'Stay With Me',
    artist: 'Sam Smith',
    album: 'In the Lonely Hour',
    artwork:
        'https://c.saavncdn.com/722/In-The-Lonely-Hour-English-2014-500x500.jpg',
  ),
  Song(
    id: 'Ppq9UTh8',
    title: 'Radioactive',
    artist: 'Imagine Dragons',
    album: 'Night Visions',
    artwork:
        'https://c.saavncdn.com/039/Radioactive-2014-500x500.jpg',
  ),
  Song(
    id: '7Q9IVoty',
    title: 'Pompeii',
    artist: 'Bastille',
    album: 'Bad Blood',
    artwork:
        'https://c.saavncdn.com/077/Best-Safe-for-Work-Songs-English-2026-20260914164525-500x500.jpg',
  ),
  Song(
    id: 'jgURVd6V',
    title: 'Wake Me Up',
    artist: 'Avicii',
    album: 'True',
    artwork:
        'https://c.saavncdn.com/466/Sport-Motivation-Booster-High-Energy-English-2026-20260605184016-500x500.jpg',
  ),
  Song(
    id: 'u3b2we7c',
    title: 'Somebody That I Used to Know',
    artist: 'Gotye ft. Kimbra',
    album: 'Making Mirrors',
    artwork:
        'https://c.saavncdn.com/856/Somebody-That-I-Used-To-Know-Remixes-2012-500x500.jpg',
  ),
  Song(
    id: 'Vfs5WLX-',
    title: 'Locked Out of Heaven',
    artist: 'Bruno Mars',
    album: 'Unorthodox Jukebox',
    artwork:
        'https://c.saavncdn.com/856/Locked-Out-Of-Heaven-English-2012-500x500.jpg',
  ),
  Song(
    id: 'eCaKjCac',
    title: 'Midnight City',
    artist: 'M83',
    album: "Hurry Up, We're Dreaming",
    artwork:
        'https://c.saavncdn.com/647/Hurry-up-We-re-Dreaming-English-2011-500x500.jpg',
  ),
];

final _trendingSongs = <Song>[
  Song(
    id: 'kd8JSDbB',
    title: 'STAY',
    artist: 'The Kid LAROI, Justin Bieber',
    album: 'STAY',
    artwork:
        'https://c.saavncdn.com/895/Stay-English-2021-20210706223809-500x500.jpg',
  ),
  Song(
    id: 'W8wYUcCq',
    title: 'Bad Habits',
    artist: 'Ed Sheeran',
    album: 'Bad Habits',
    artwork:
        'https://c.saavncdn.com/316/Bad-Habits-English-2021-20211022044755-500x500.jpg',
  ),
  Song(
    id: 'BhKP6P-H',
    title: 'Espresso',
    artist: 'Sabrina Carpenter',
    album: 'Espresso',
    artwork:
        'https://c.saavncdn.com/111/Espresso-English-2024-20240412064803-500x500.jpg',
  ),
  Song(
    id: 'ID-tpbGP',
    title: 'People',
    artist: 'Libianca',
    album: 'People',
    artwork:
        'https://c.saavncdn.com/607/People-English-2022-20221207081653-500x500.jpg',
  ),
  Song(
    id: 'Plabk03R',
    title: 'Unholy',
    artist: 'Sam Smith, Kim Petras',
    album: 'Gloria',
    artwork:
        'https://c.saavncdn.com/041/Gloria-English-2023-20231116192310-500x500.jpg',
  ),
  Song(
    id: 'pDKPIf7z',
    title: 'Loser',
    artist: 'Charlie Puth',
    album: 'CHARLIE',
    artwork:
        'https://c.saavncdn.com/589/CHARLIE-English-2022-20221005173517-500x500.jpg',
  ),
];

final _suggestedSongs = <Song>[
  Song(
    id: '1xqHQw3J',
    title: 'Faded',
    artist: 'Alan Walker',
    album: 'Faded',
    artwork:
        'https://c.saavncdn.com/981/Faded-English-2015-20260508161540-500x500.jpg',
  ),
  Song(
    id: '2YCl6FD8',
    title: 'On The Floor',
    artist: 'Jennifer Lopez, Pitbull',
    album: 'LOVE?',
    artwork:
        'https://c.saavncdn.com/343/LOVE-English-2011-20260522055435-500x500.jpg',
  ),
  Song(
    id: 'OPIPEsPe',
    title: 'Bad Boy',
    artist: 'Tungevaag, Raaban',
    album: 'Bad Boy',
    artwork:
        'https://c.saavncdn.com/509/Bad-Boy-feat-Luana-Kiara--English-2018-20190607042030-500x500.jpg',
  ),
  Song(
    id: '9LuvX9pB',
    title: 'Love Me Like You Do',
    artist: 'Ellie Goulding',
    album: 'Fifty Shades Freed',
    artwork:
        'https://c.saavncdn.com/756/Fifty-Shades-Freed-English-2018-20180208000209-500x500.jpg',
  ),
  Song(
    id: 'o1qyko3N',
    title: 'Peaches',
    artist: 'Justin Bieber',
    album: 'Justice',
    artwork:
        'https://c.saavncdn.com/983/Justice-English-2021-20210325102906-500x500.jpg',
  ),
  Song(
    id: 'Oc72uyuq',
    title: 'Yummy',
    artist: 'Justin Bieber',
    album: 'Yummy',
    artwork:
        'https://c.saavncdn.com/522/Yummy-English-2020-20200103035142-500x500.jpg',
  ),
  Song(
    id: 'p5TDxRD9',
    title: 'Gangnam Style',
    artist: 'PSY',
    album: 'Gangnam Style (강남스타일)',
    artwork:
        'https://c.saavncdn.com/032/Gangnam-Style--English-2012-20200421073139-500x500.jpg',
  ),
];

final _mostPlayedSongs = <Song>[
  Song(
    id: 'j8hvJDPs',
    title: 'Let Me Love You',
    artist: 'DJ Snake, Justin Bieber',
    album: 'Encore',
    artwork:
        'https://c.saavncdn.com/273/Encore-English-2016-20190419221937-500x500.jpg',
  ),
  Song(
    id: 'pizXlfUB',
    title: 'Blinding Lights',
    artist: 'The Weeknd',
    album: 'The Highlights',
    artwork:
        'https://c.saavncdn.com/396/The-Highlights-English-2021-20240207045714-500x500.jpg',
  ),
  Song(
    id: '1xqHQw3J',
    title: 'Faded',
    artist: 'Alan Walker',
    album: 'Faded',
    artwork:
        'https://c.saavncdn.com/981/Faded-English-2015-20260508161540-500x500.jpg',
  ),
  Song(
    id: 'xKlnh38y',
    title: 'One Dance',
    artist: 'Drake',
    album: 'Views',
    artwork:
        'https://c.saavncdn.com/521/Views-English-2016-20240201113111-500x500.jpg',
  ),
  Song(
    id: 'Hvma-gqd',
    title: 'Safari',
    artist: 'Serena',
    album: 'Safari',
    artwork:
        'https://c.saavncdn.com/292/Safari-English-2017-20240919033905-500x500.jpg',
  ),
  Song(
    id: 'NJ_W1AG6',
    title: 'On My Way',
    artist: 'Alan Walker, Sabrina Carpenter, Farruko',
    album: 'On My Way',
    artwork:
        'https://c.saavncdn.com/866/On-My-Way-English-2019-20190308195918-500x500.jpg',
  ),
];

final _topHitsSongs = <Song>[
  Song(
    id: 'vQ8QjgoY',
    title: 'Intentions',
    artist: 'Justin Bieber, Quavo',
    album: 'Intentions',
    artwork:
        'https://c.saavncdn.com/294/Intentions-English-2020-20200207033302-500x500.jpg',
  ),
  Song(
    id: 'Oc72uyuq',
    title: 'Yummy',
    artist: 'Justin Bieber',
    album: 'Yummy',
    artwork:
        'https://c.saavncdn.com/522/Yummy-English-2020-20200103035142-500x500.jpg',
  ),
  Song(
    id: 'Rl5YltJX',
    title: 'Headlights',
    artist: 'Alok, Alan Walker, KIDDO',
    album: 'Headlights',
    artwork:
        'https://c.saavncdn.com/723/Headlights-feat-KIDDO--English-2022-20220215120150-500x500.jpg',
  ),
  Song(
    id: 'C9_s3NUf',
    title: 'Stuck with U',
    artist: 'Ariana Grande, Justin Bieber',
    album: 'Stuck with U',
    artwork:
        'https://c.saavncdn.com/307/Stuck-with-U-English-2020-20200508041707-500x500.jpg',
  ),
  Song(
    id: 'DOldeDpy',
    title: 'Dai Dai',
    artist: 'Shakira, Burna Boy',
    album: 'Dai Dai',
    artwork:
        'https://c.saavncdn.com/037/Dai-Dai-English-2026-20260807003044-500x500.jpg',
  ),
  Song(
    id: 'iWt8op78',
    title: 'Cheap Thrills',
    artist: 'Sia',
    album: 'This Is Acting',
    artwork:
        'https://c.saavncdn.com/203/This-Is-Acting-English-2016-500x500.jpg',
  ),
];


final _featuredPlaylists = <Playlist>[
  Playlist(
    id: '90522027',
    title: 'Alan Walker',
    description: 'Electronic anthems and chart-topping hits.',
    artwork:
        'https://c.saavncdn.com/editorial/Let_sPlayAlanWalker_20241122142442_500x500.jpg',
    songCount: 30,
  ),
  Playlist(
    id: '84989841',
    title: 'Ariana Grande',
    description: 'Essential pop and R&B hits by Ariana Grande.',
    artwork:
        'https://c.saavncdn.com/editorial/Let_sPlayArianaGrande_20250312064753_500x500.jpg',
    songCount: 30,
  ),
  Playlist(
    id: '791714467',
    title: 'Sabrina Carpenter',
    description: 'Top tracks and viral pop sensations.',
    artwork:
        'https://c.saavncdn.com/editorial/Let_sPlaySabrinaCarpenter_20250312064201_500x500.jpg',
    songCount: 25,
  ),
  Playlist(
    id: '81580124',
    title: 'Ed Sheeran',
    description: 'Acoustic favorites and global records.',
    artwork:
        'https://c.saavncdn.com/editorial/Let_sPlayEdSheeran_20250513105854_500x500.jpg',
    songCount: 30,
  ),
  Playlist(
    id: '81134817',
    title: 'Shakira',
    description: 'Latin pop powerhouses and global anthems.',
    artwork:
        'https://c.saavncdn.com/editorial/Let_sPlayShakira_20260203052437_500x500.jpg',
    songCount: 30,
  ),
  Playlist(
    id: '52312344',
    title: 'Justin Bieber',
    description: 'Unforgettable pop and R&B classics.',
    artwork:
        'https://c.saavncdn.com/editorial/Let_sPlayJustinBieber_20241122142527_500x500.jpg',
    songCount: 30,
  ),
];

final _hindiSpeedDialSongs = <Song>[
  // Page 1
  Song(
    id: 'rjkrTnma',
    title: 'Kesariya',
    artist: 'Pritam',
    album: 'Brahmastra',
    artwork:
        'https://c.saavncdn.com/871/Brahmastra-Original-Motion-Picture-Soundtrack-Hindi-2022-20221006155213-500x500.jpg',
  ),
  Song(
    id: 'aRZbUYD7',
    title: 'Tum Hi Ho',
    artist: 'Mithoon',
    album: 'Aashiqui 2',
    artwork: 'https://c.saavncdn.com/430/Aashiqui-2-Hindi-2013-500x500.jpg',
  ),
  Song(
    id: 'mPTrDSun',
    title: 'Raataan Lambiyan',
    artist: 'Tanishk Bagchi',
    album: 'Shershaah',
    artwork:
        'https://c.saavncdn.com/238/Shershaah-Original-Motion-Picture-Soundtrack--Hindi-2021-20210815181610-500x500.jpg',
  ),
  Song(
    id: 'koWi7GRH',
    title: 'Apna Bana Le',
    artist: 'Amitabh Bhattacharya',
    album: 'Bhediya',
    artwork:
        'https://c.saavncdn.com/228/Sachin-Jigar-Bollywood-Hits-Hindi-2026-20260630213800-500x500.jpg',
  ),
  Song(
    id: 'yDnFw7my',
    title: 'Chaleya',
    artist: 'Anirudh Ravichander',
    album: 'Jawan',
    artwork:
        'https://c.saavncdn.com/179/World-Music-Day-Best-Of-Bollywood-Hits-Hindi-2026-20260622111029-500x500.jpg',
  ),
  Song(
    id: 'rBltEr7X',
    title: 'Tere Vaaste',
    artist: 'Amitabh Bhattacharya',
    album: 'Zara Hatke Zara Bachke',
    artwork:
        'https://c.saavncdn.com/336/Zara-Hatke-Zara-Bachke-Hindi-2023-20250129153124-500x500.jpg',
  ),
  Song(
    id: '_rJmbKSP',
    title: 'Shayad',
    artist: 'Pritam',
    album: 'Love Aaj Kal',
    artwork:
        'https://c.saavncdn.com/862/Love-Aaj-Kal-Hindi-2020-20200214140423-500x500.jpg',
  ),
  Song(
    id: 'RgLLRnht',
    title: 'Dil Diyan Gallan',
    artist: 'Atif Aslam',
    album: 'Tiger Zinda Hai',
    artwork:
        'https://c.saavncdn.com/893/Dil-Diyan-Gallan-From-Carry-On-Jatta-4-Punjabi-2026-20260520103640-500x500.jpg',
  ),
  Song(
    id: 'TfJX33Qk',
    title: 'Kal Ho Naa Ho',
    artist: 'Shankar-Ehsaan-Loy',
    album: 'Kal Ho Naa Ho',
    artwork:
        'https://c.saavncdn.com/587/Kal-Ho-Naa-Ho-Hindi-2003-20190516130956-500x500.jpg',
  ),

  // Page 2
  Song(
    id: 'AYHP28Sh',
    title: 'Phir Aur Kya Chahiye',
    artist: 'Amitabh Bhattacharya',
    album: 'Zara Hatke Zara Bachke',
    artwork:
        'https://c.saavncdn.com/336/Zara-Hatke-Zara-Bachke-Hindi-2023-20250129153124-500x500.jpg',
  ),
  Song(
    id: 'wcsDiSsA',
    title: 'O Maahi',
    artist: 'Pritam',
    album: 'Dunki',
    artwork:
        'https://c.saavncdn.com/139/Dunki-Hindi-2023-20231220211003-500x500.jpg',
  ),
  Song(
    id: 'Ni6noMmw',
    title: 'Agar Tum Saath Ho',
    artist: 'Alka Yagnik',
    album: 'Tamasha',
    artwork:
        'https://c.saavncdn.com/994/Tamasha-Hindi-2015-500x500.jpg',
  ),
  Song(
    id: 'uiEWT3kP',
    title: 'Channa Mereya',
    artist: 'Pritam',
    album: 'Ae Dil Hai Mushkil',
    artwork:
        'https://c.saavncdn.com/257/Ae-Dil-Hai-Mushkil-Hindi-2016-500x500.jpg',
  ),
  Song(
    id: 'NIidiD9g',
    title: 'Heeriye',
    artist: 'Jasleen Royal, Arijit Singh',
    album: 'Heeriye',
    artwork:
        'https://c.saavncdn.com/022/Heeriye-feat-Arijit-Singh-Hindi-2023-20230928050405-500x500.jpg',
  ),
  Song(
    id: 'OtKh5C06',
    title: 'Bekhayali',
    artist: 'Sachet Tandon',
    album: 'Kabir Singh',
    artwork:
        'https://c.saavncdn.com/807/Kabir-Singh-Hindi-2019-20240131131003-500x500.jpg',
  ),
  Song(
    id: '4NRpZd1v',
    title: 'Hawayein',
    artist: 'Pritam',
    album: 'Jab Harry Met Sejal',
    artwork:
        'https://c.saavncdn.com/584/Jab-Harry-Met-Sejal-Hindi-2017-20170803161007-500x500.jpg',
  ),
  Song(
    id: '05BTlVwi',
    title: 'Tere Hawaale',
    artist: 'Amitabh Bhattacharya',
    album: 'Laal Singh Chaddha',
    artwork:
        'https://c.saavncdn.com/179/World-Music-Day-Best-Of-Bollywood-Hits-Hindi-2026-20260622111029-500x500.jpg',
  ),
  Song(
    id: '4CI_0bzt',
    title: 'Ilahi',
    artist: 'Pritam',
    album: 'Yeh Jawaani Hai Deewani',
    artwork:
        'https://c.saavncdn.com/440/Yeh-Jawaani-Hai-Deewani-2013-500x500.jpg',
  ),

  // Page 3
  Song(
    id: 'LXTWWvvX',
    title: 'Subhanallah',
    artist: 'Pritam',
    album: 'Yeh Jawaani Hai Deewani',
    artwork:
        'https://c.saavncdn.com/440/Yeh-Jawaani-Hai-Deewani-2013-500x500.jpg',
  ),
  Song(
    id: 'oqSP8nSu',
    title: 'Zaalima',
    artist: 'Arijit Singh',
    album: 'Raees',
    artwork:
        'https://c.saavncdn.com/238/Romantic-Classics-Hits-Hindi-2026-20260529163838-500x500.jpg',
  ),
  Song(
    id: 'Nu9ulzC7',
    title: 'Kun Faya Kun',
    artist: 'A.R. Rahman',
    album: 'Rockstar',
    artwork:
        'https://c.saavncdn.com/333/A-R-Rahman-Special-Hindi-2025-20250429141118-500x500.jpg',
  ),
  Song(
    id: '1e0En7YX',
    title: 'Pehle Bhi Main',
    artist: 'Vishal Mishra',
    album: 'ANIMAL',
    artwork:
        'https://c.saavncdn.com/092/ANIMAL-Hindi-2023-20260724191152-500x500.jpg',
  ),
  Song(
    id: 'LU5-HHC1',
    title: 'Satranga',
    artist: 'Arijit Singh',
    album: 'ANIMAL',
    artwork:
        'https://c.saavncdn.com/179/World-Music-Day-Best-Of-Bollywood-Hits-Hindi-2026-20260622111029-500x500.jpg',
  ),
  Song(
    id: 'Ke9TPSUf',
    title: 'Tujhe Kitna Chahne Lage',
    artist: 'Arijit Singh',
    album: 'Kabir Singh',
    artwork:
        'https://c.saavncdn.com/807/Kabir-Singh-Hindi-2019-20240131131003-500x500.jpg',
  ),
  Song(
    id: 'xJZBjDck',
    title: 'Raabta',
    artist: 'Arijit Singh',
    album: 'Agent Vinod',
    artwork:
        'https://c.saavncdn.com/840/Best-Of-Arijit-Singh-Collection-Of-Romantic-Songs-Hindi-2025-20251203161112-500x500.jpg',
  ),
  Song(
    id: 'uf2JX_12',
    title: 'Tera Ban Jaunga',
    artist: 'Akhil Sachdeva',
    album: 'Kabir Singh',
    artwork:
        'https://c.saavncdn.com/807/Kabir-Singh-Hindi-2019-20240131131003-500x500.jpg',
  ),
  Song(
    id: 'st2Dycrf',
    title: 'Gerua',
    artist: 'Pritam',
    album: 'Dilwale',
    artwork:
        'https://c.saavncdn.com/297/Dilwale-Hindi-2015-20260120201359-500x500.jpg',
  ),
];

final _hindiTrendingSongs = <Song>[
  Song(
    id: 'faloMmjX',
    title: 'Chaleya',
    artist: 'Anirudh Ravichander',
    album: 'Jawan',
    artwork:
        'https://c.saavncdn.com/047/Jawan-Hindi-2023-20230921190854-500x500.jpg',
  ),
  Song(
    id: 'koWi7GRH',
    title: 'Apna Bana Le',
    artist: 'Amitabh Bhattacharya',
    album: 'Bhediya',
    artwork:
        'https://c.saavncdn.com/228/Sachin-Jigar-Bollywood-Hits-Hindi-2026-20260630213800-500x500.jpg',
  ),
  Song(
    id: 'rBltEr7X',
    title: 'Tere Vaaste',
    artist: 'Amitabh Bhattacharya',
    album: 'Zara Hatke Zara Bachke',
    artwork:
        'https://c.saavncdn.com/336/Zara-Hatke-Zara-Bachke-Hindi-2023-20250129153124-500x500.jpg',
  ),
  Song(
    id: '4mHUvJ4u',
    title: 'Satranga',
    artist: 'Arijit Singh',
    album: 'ANIMAL',
    artwork:
        'https://c.saavncdn.com/092/ANIMAL-Hindi-2023-20260724191152-500x500.jpg',
  ),
  Song(
    id: 'wcsDiSsA',
    title: 'O Maahi',
    artist: 'Pritam',
    album: 'Dunki',
    artwork:
        'https://c.saavncdn.com/139/Dunki-Hindi-2023-20231220211003-500x500.jpg',
  ),
  Song(
    id: 'NIidiD9g',
    title: 'Heeriye',
    artist: 'Jasleen Royal, Arijit Singh',
    album: 'Heeriye',
    artwork:
        'https://c.saavncdn.com/022/Heeriye-feat-Arijit-Singh-Hindi-2023-20230928050405-500x500.jpg',
  ),
];

final _hindiSuggestedSongs = <Song>[
  Song(
    id: 'rjkrTnma',
    title: 'Kesariya',
    artist: 'Pritam',
    album: 'Brahmastra',
    artwork:
        'https://c.saavncdn.com/871/Brahmastra-Original-Motion-Picture-Soundtrack-Hindi-2022-20221006155213-500x500.jpg',
  ),
  Song(
    id: 'aRZbUYD7',
    title: 'Tum Hi Ho',
    artist: 'Mithoon',
    album: 'Aashiqui 2',
    artwork: 'https://c.saavncdn.com/430/Aashiqui-2-Hindi-2013-500x500.jpg',
  ),
  Song(
    id: 'mPTrDSun',
    title: 'Raataan Lambiyan',
    artist: 'Tanishk Bagchi',
    album: 'Shershaah',
    artwork:
        'https://c.saavncdn.com/238/Shershaah-Original-Motion-Picture-Soundtrack--Hindi-2021-20210815181610-500x500.jpg',
  ),
  Song(
    id: '_rJmbKSP',
    title: 'Shayad',
    artist: 'Pritam',
    album: 'Love Aaj Kal',
    artwork:
        'https://c.saavncdn.com/862/Love-Aaj-Kal-Hindi-2020-20200214140423-500x500.jpg',
  ),
  Song(
    id: 'Ni6noMmw',
    title: 'Agar Tum Saath Ho',
    artist: 'Alka Yagnik',
    album: 'Tamasha',
    artwork:
        'https://c.saavncdn.com/994/Tamasha-Hindi-2015-500x500.jpg',
  ),
  Song(
    id: 'TfJX33Qk',
    title: 'Kal Ho Naa Ho',
    artist: 'Shankar-Ehsaan-Loy',
    album: 'Kal Ho Naa Ho',
    artwork:
        'https://c.saavncdn.com/587/Kal-Ho-Naa-Ho-Hindi-2003-20190516130956-500x500.jpg',
  ),
  Song(
    id: '4NRpZd1v',
    title: 'Hawayein',
    artist: 'Pritam',
    album: 'Jab Harry Met Sejal',
    artwork:
        'https://c.saavncdn.com/584/Jab-Harry-Met-Sejal-Hindi-2017-20170803161007-500x500.jpg',
  ),
];

final _hindiMostPlayedSongs = <Song>[
  Song(
    id: 'uiEWT3kP',
    title: 'Channa Mereya',
    artist: 'Pritam',
    album: 'Ae Dil Hai Mushkil',
    artwork:
        'https://c.saavncdn.com/257/Ae-Dil-Hai-Mushkil-Hindi-2016-500x500.jpg',
  ),
  Song(
    id: 'OtKh5C06',
    title: 'Bekhayali',
    artist: 'Sachet Tandon',
    album: 'Kabir Singh',
    artwork:
        'https://c.saavncdn.com/807/Kabir-Singh-Hindi-2019-20240131131003-500x500.jpg',
  ),
  Song(
    id: '1e0En7YX',
    title: 'Pehle Bhi Main',
    artist: 'Vishal Mishra',
    album: 'ANIMAL',
    artwork:
        'https://c.saavncdn.com/092/ANIMAL-Hindi-2023-20260724191152-500x500.jpg',
  ),
  Song(
    id: 'Ke9TPSUf',
    title: 'Tujhe Kitna Chahne Lage',
    artist: 'Arijit Singh',
    album: 'Kabir Singh',
    artwork:
        'https://c.saavncdn.com/807/Kabir-Singh-Hindi-2019-20240131131003-500x500.jpg',
  ),
  Song(
    id: '4CI_0bzt',
    title: 'Ilahi',
    artist: 'Pritam',
    album: 'Yeh Jawaani Hai Deewani',
    artwork:
        'https://c.saavncdn.com/440/Yeh-Jawaani-Hai-Deewani-2013-500x500.jpg',
  ),
  Song(
    id: 'RgLLRnht',
    title: 'Dil Diyan Gallan',
    artist: 'Atif Aslam',
    album: 'Tiger Zinda Hai',
    artwork:
        'https://c.saavncdn.com/893/Dil-Diyan-Gallan-From-Carry-On-Jatta-4-Punjabi-2026-20260520103640-500x500.jpg',
  ),
];

final _hindiTopHitsSongs = <Song>[
  Song(
    id: 'LXTWWvvX',
    title: 'Subhanallah',
    artist: 'Pritam',
    album: 'Yeh Jawaani Hai Deewani',
    artwork:
        'https://c.saavncdn.com/440/Yeh-Jawaani-Hai-Deewani-2013-500x500.jpg',
  ),
  Song(
    id: 'Ra9F5rTD',
    title: 'Zaalima',
    artist: 'Arijit Singh',
    album: 'Raees',
    artwork:
        'https://c.saavncdn.com/334/Raees-Hindi-2016-20200430093124-500x500.jpg',
  ),
  Song(
    id: 'csaEsVWV',
    title: 'Kun Faaya Kun',
    artist: 'A.R. Rahman',
    album: 'Rockstar',
    artwork:
        'https://c.saavncdn.com/408/Rockstar-Hindi-2011-20221212023139-500x500.jpg',
  ),
  Song(
    id: 'Wn_eONzu',
    title: 'Raabta',
    artist: 'Pritam',
    album: 'Agent Vinod',
    artwork:
        'https://c.saavncdn.com/603/Agent-Vinod-2012-500x500.jpg',
  ),
  Song(
    id: 'uf2JX_12',
    title: 'Tera Ban Jaunga',
    artist: 'Akhil Sachdeva',
    album: 'Kabir Singh',
    artwork:
        'https://c.saavncdn.com/807/Kabir-Singh-Hindi-2019-20240131131003-500x500.jpg',
  ),
  Song(
    id: 'st2Dycrf',
    title: 'Gerua',
    artist: 'Pritam',
    album: 'Dilwale',
    artwork:
        'https://c.saavncdn.com/297/Dilwale-Hindi-2015-20260120201359-500x500.jpg',
  ),
];

final _hindiFeaturedPlaylists = <Playlist>[
  Playlist(
    id: '1191141029',
    title: 'Arijit Singh',
    description: 'King of modern Bollywood romance and melodies.',
    artwork:
        'https://c.saavncdn.com/editorial/BestofRomanceArijitSingh_20231005095622_500x500.jpg',
    songCount: 56,
  ),
  Playlist(
    id: '5519117',
    title: 'A.R. Rahman',
    description: 'Masterpieces by the Mozart of Madras.',
    artwork:
        'https://c.saavncdn.com/editorial/Let_sPlayA-R-RahmanHindi_20240531054747_500x500.jpg',
    songCount: 50,
  ),
  Playlist(
    id: '902531265',
    title: 'Shreya Ghoshal',
    description: 'Soulful melodies and timeless classics.',
    artwork:
        'https://c.saavncdn.com/editorial/ShreyaGhoshalLoveSongsHindi_20240730105308_500x500.jpg',
    songCount: 33,
  ),
  Playlist(
    id: '109717418',
    title: 'Pritam',
    description: 'Chart-topping Bollywood anthems.',
    artwork:
        'https://c.saavncdn.com/editorial/LetsPlayPritamArijit_20250109115337_500x500.jpg',
    songCount: 29,
  ),
  Playlist(
    id: '905269229',
    title: 'Sonu Nigam',
    description: 'Golden voice of iconic Bollywood hits.',
    artwork:
        'https://c.saavncdn.com/editorial/SonuNigamLoveSongsHindi_20240318054814_500x500.jpg',
    songCount: 32,
  ),
  Playlist(
    id: '154546814',
    title: '90s Romance',
    description: 'Timeless love anthems and nostalgic 90s magic.',
    artwork:
        'https://c.saavncdn.com/editorial/90sRomanceHindi_20260302042658_500x500.jpg',
    songCount: 40,
  ),
];


late final SonixAudioHandler audioHandler;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    audioHandler = await AudioService.init(
      builder: () => SonixAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId:
            'com.example.song_player_mobile.channel.audio',
        androidNotificationChannelName: 'Sonix Music Playback',
        androidNotificationIcon: 'mipmap/ic_launcher',
        androidShowNotificationBadge: true,
        androidStopForegroundOnPause: true,
      ),
    );
  } catch (e) {
    debugPrint('AudioService.init fallback to local SonixAudioHandler: $e');
    audioHandler = SonixAudioHandler();
  }
  runApp(const SonixApp());
}

class SonixApp extends StatefulWidget {
  const SonixApp({super.key});

  @override
  State<SonixApp> createState() => _SonixAppState();
}

class _SonixAppState extends State<SonixApp> with WidgetsBindingObserver {
  PlayerStyle _style = PlayerStyle.mono;
  bool _checkedOnboarding = false;
  bool _checkedStartup = false;
  bool _isOnboarded = false;
  bool _hasInternet = true;
  AppUpdateInfo? _updateInfo;
  bool _checkingUpdate = false;
  Timer? _updateRetryTimer;
  int _updateRetryAttempt = 0;
  UserProfile? _userProfile;
  Map<PlayerStyle,String> _modes = {};
  String get _themeMode => _modes[_style] ?? _style.defaultMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ConnectivityService.instance.hasInternetNotifier.addListener(
      _onConnectivityChanged,
    );
    unawaited(_bootstrapApp());
  }

  @override
  void dispose() {
    _updateRetryTimer?.cancel();
    ConnectivityService.instance.hasInternetNotifier.removeListener(
      _onConnectivityChanged,
    );
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshStatusOnResume());
    }
  }

  void _cancelUpdateRetry() {
    _updateRetryTimer?.cancel();
    _updateRetryTimer = null;
    _updateRetryAttempt = 0;
  }

  void _scheduleUpdateRetry() {
    if (!mounted || !ConnectivityService.instance.hasInternet) return;
    _updateRetryTimer?.cancel();
    const delays = [
      Duration(seconds: 2),
      Duration(seconds: 4),
      Duration(seconds: 8),
    ];
    final delay = _updateRetryAttempt < delays.length
        ? delays[_updateRetryAttempt++]
        : const Duration(seconds: 15);
    _updateRetryTimer = Timer(delay, () {
      if (!mounted || !ConnectivityService.instance.hasInternet) return;
      unawaited(_verifyVersionAndApply());
    });
  }

  void _onConnectivityChanged() {
    if (!mounted || !_checkedStartup) return;
    final online = ConnectivityService.instance.hasInternet;
    if (!online) {
      _cancelUpdateRetry();
      if (_hasInternet) {
        setState(() => _hasInternet = false);
      }
      return;
    }
    if (!_hasInternet) {
      _cancelUpdateRetry();
      unawaited(_verifyVersionAndApply(fromReconnect: true));
    }
  }

  /// Single serialized version check path for startup, reconnect, and resume.
  /// - `updateRequired`: locks into [UpdateRequiredScreen] and caches it.
  /// - `upToDate`: clears any cached mismatch and opens the normal layout.
  /// - `unreachable`: NEVER clears a known forced update, and retries
  ///   automatically while online so transient drops cannot bypass it.
  Future<void> _verifyVersionAndApply({bool fromReconnect = false}) async {
    if (_checkingUpdate) return;
    _checkingUpdate = true;
    try {
      final result = await AppUpdateService.instance.checkForUpdateResult();
      if (!mounted) return;
      if (!ConnectivityService.instance.hasInternet) {
        _cancelUpdateRetry();
        if (_hasInternet) setState(() => _hasInternet = false);
        return;
      }

      switch (result.status) {
        case UpdateCheckStatus.updateRequired:
          _cancelUpdateRetry();
          setState(() {
            _updateInfo = result.info;
            _hasInternet = true;
          });
          break;
        case UpdateCheckStatus.upToDate:
          _cancelUpdateRetry();
          setState(() {
            _updateInfo = null;
            _hasInternet = true;
          });
          break;
        case UpdateCheckStatus.unreachable:
          // Never clear a known forced update on a transient/refused check;
          // move online and retry automatically in the background until the
          // server confirms either `updateRequired` or `upToDate`.
          if (!_hasInternet && ConnectivityService.instance.hasInternet) {
            setState(() => _hasInternet = true);
          }
          _scheduleUpdateRetry();
          break;
      }
    } finally {
      _checkingUpdate = false;
    }
  }

  Future<void> _refreshStatusOnResume() async {
    final online = await ConnectivityService.instance.checkNow();
    if (!mounted) return;
    if (!online) {
      _cancelUpdateRetry();
      if (_hasInternet) setState(() => _hasInternet = false);
      return;
    }
    await _verifyVersionAndApply(fromReconnect: !_hasInternet);
  }

  Future<void> _bootstrapApp() async {
    final modes = {
      for (final design in PlayerStyle.values)
        design: await UserStorage.getThemeMode(
          style: design.name, fallback: design.defaultMode,
        ),
    };
    final style = PlayerStyle.fromName(await UserStorage.getPlayerStyle());
    final done = await UserStorage.isOnboardingComplete();
    UserProfile? profile;
    if (done) {
      profile = await UserStorage.getProfile();
    }
    final cachedUpdate = await AppUpdateService.instance.loadCachedUpdate();
    final online = await ConnectivityService.instance.init();
    AppUpdateInfo? updateInfo = cachedUpdate;
    var needsRetry = false;
    if (online) {
      final result = await AppUpdateService.instance.checkForUpdateResult();
      switch (result.status) {
        case UpdateCheckStatus.updateRequired:
          updateInfo = result.info;
          break;
        case UpdateCheckStatus.upToDate:
          updateInfo = null;
          break;
        case UpdateCheckStatus.unreachable:
          // Keep cached forced update if present and retry in background.
          needsRetry = true;
          break;
      }
    }
    if (mounted) {
      final stillOnline = ConnectivityService.instance.hasInternet;
      setState(() {
        _modes = modes;
        _style = style;
        _isOnboarded = done;
        _userProfile = profile;
        _hasInternet = stillOnline;
        _updateInfo = updateInfo;
        _checkedOnboarding = true;
        _checkedStartup = true;
      });
      if (stillOnline && needsRetry) {
        _scheduleUpdateRetry();
      }
    }
  }

  void _onComplete(UserProfile profile) {
    setState(() {
      _userProfile = profile;
      _isOnboarded = true;
    });
  }

  Future<void> _onSignOut() async {
    await AuthService.instance.signOut();
    if (!mounted) return;
    setState(() {
      _userProfile = null;
      _isOnboarded = false;
    });
  }

  void _onThemeChanged(String mode) {
    setState(() => _modes = {..._modes, _style: mode});
    unawaited(UserStorage.saveThemeMode(mode, style: _style.name));
  }

  Future<void> _selectStyle(PlayerStyle style) async {
    setState(() => _style = style);
    final saved = await UserStorage.savePlayerStyle(style.name);
    if (!saved && mounted && _style == style) {
      _messenger.currentState?.showSnackBar(
        const SnackBar(content: Text('Could not save theme on this device')),
      );
    }
  }

  final _messenger = GlobalKey<ScaffoldMessengerState>();

  ThemeMode get _effectiveThemeMode {
    if (_themeMode == 'light') return ThemeMode.light;
    if (_themeMode == 'dark') return ThemeMode.dark;
    return ThemeMode.system;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sonix Music',
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {
          ui.PointerDeviceKind.touch,
          ui.PointerDeviceKind.mouse,
          ui.PointerDeviceKind.trackpad,
          ui.PointerDeviceKind.stylus,
        },
      ),
      scaffoldMessengerKey: _messenger,
      builder: (context, child) =>
          Appearance(
            style: _style,
            select: _selectStyle,
            modes: _modes,
            selectMode: _onThemeChanged,
            child: child!,
          ),
      themeMode: _effectiveThemeMode,
      theme: _style.theme(true),
      darkTheme: _style.theme(false),
      home: !_checkedOnboarding || !_checkedStartup
          ? Scaffold(
              backgroundColor: _effectiveThemeMode == ThemeMode.light
                  ? AppConstants.colorLightBackground
                  : _ink,
              body: Center(
                child: CircularProgressIndicator(
                  color: _effectiveThemeMode == ThemeMode.light
                      ? const Color(0xff0f172a)
                      : Colors.white,
                ),
              ),
            )
          : (_hasInternet && _updateInfo != null)
          ? UpdateRequiredScreen(
              info: _updateInfo!,
              onRecheck: _refreshStatusOnResume,
            )
          : (!_hasInternet && (!_isOnboarded || _updateInfo != null))
          ? const NoInternetScreen()
          : (_isOnboarded
                ? SonixHome(
                    userProfile: _userProfile,
                    onSignOut: _onSignOut,
                    hasInternet: _hasInternet,
                  )
                : OnboardingScreen(onComplete: _onComplete)),
    );
  }
}

/* -------------------------------------------------------------------------- */
/*                                    HOME                                    */
/* -------------------------------------------------------------------------- */

class SonixHome extends StatefulWidget {
  const SonixHome({
    super.key,
    this.userProfile,
    this.onSignOut,
    this.hasInternet = true,
  });

  final UserProfile? userProfile;
  final Future<void> Function()? onSignOut;
  final bool hasInternet;

  @override
  State<SonixHome> createState() => _SonixHomeState();
}

class _SonixHomeState extends State<SonixHome>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  UserProfile? _userProfile;
  final _search = TextEditingController();
  final _searchFocusNode = FocusNode();
  List<SearchSuggestion> _searchSuggestions = [];
  bool _loadingSuggestions = false;
  Timer? _searchDebounceTimer;
  bool _fullSearchSubmitted = false;
  List<String> _recentSearches = [];
  late final CrossfadePlayer _audio;
  late final AnimationController _queueAnim;

  List<Artist> _artistResults = [];
  List<Song> _results = [];
  List<Album> _albumResults = [];
  List<Playlist> _playlistResults = [];
  List<Song> _history = [];
  final List<Song> _playbackHistory = [];
  int _playbackHistoryIndex = -1;
  bool _isNavigatingHistory = false;

  // ---- Queue / playback mode state ----
  PlaybackMode _playbackMode = PlaybackMode.suggestions;
  PlaybackRepeatMode _repeatMode = PlaybackRepeatMode.off;
  bool _isShuffle = false;
  List<Song> _unshuffledPlaylist = [];
  List<Song> _suggestionQueue = [];   // holds 15 suggestions at a time
  List<Song> _playlistQueue = [];     // all songs for playlist repeat
  int _playlistQueueIndex = -1;       // current index inside _playlistQueue
  bool _isFetchingSuggestions = false; // guard concurrent fetches
  Song? _preparedSong;
  String? _preparedStreamUrl;

  Map<String, Song> _likedSongs = {};
  bool _viewingLikedSongs = false;
  List<Song> _offlineSongs = [];
  final _downloads = <int, Song>{};
  final _preparingDownloads = <String>{};
  Timer? _downloadTimer;
  bool _checkingDownloads = false;
  bool _watchDownloads = true;

  void _addDownloadedSong(Song song, String path) {
    if (_offlineSongs.any((s) => s.streamUrl == path)) return;
    setState(() {
      _offlineSongs.insert(0, Song(
        id: 'offline_$path',
        title: song.title,
        artist: song.artist,
        album: song.album,
        artwork: song.artwork,
        duration: song.duration,
        streamUrl: path,
      ));
    });
    _saveOfflineSongs();
  }

  bool _viewingOfflineSongs = false;
  bool _isScanningOffline = false;
  String _songQuality = AppConstants.defaultSongQuality;
  String _musicLanguage = 'English';
  Timer? _sleepTimer;
  DateTime? _sleepTimerEndTime;
  bool _eqEnabled = false;
  String _eqPreset = 'Flat';
  List<double> _eqBands = [0.0, 0.0, 0.0, 0.0, 0.0];
  double _eqBassBoost = 0.0;
  _Shelf _shelf = _Shelf.all;
  late final PageController _fullScreenPageCtrl;
  late final AnimationController _playerProgress;
  final _playerStageKey = GlobalKey();
  final _miniBoundsKey = GlobalKey();
  final _miniArtKey = GlobalKey();
  final _playerBoundsKey = GlobalKey();
  final _playerArtKey = GlobalKey();
  double _playerDragDistance = 0;
  bool _draggingPlayer = false;
  bool _dragFromPlayer = false;
  bool _dragFromScroll = false;

  bool get _isHindi => _musicLanguage.toLowerCase() == 'hindi';
  List<Song> get _effectiveSpeedDialSongs =>
      _isHindi ? _hindiSpeedDialSongs : _speedDialSongs;
  List<Song> get _effectiveTrendingSongs =>
      _isHindi ? _hindiTrendingSongs : _trendingSongs;
  List<Song> get _effectiveSuggestedSongs =>
      _isHindi ? _hindiSuggestedSongs : _suggestedSongs;
  List<Song> get _effectiveMostPlayedSongs =>
      _isHindi ? _hindiMostPlayedSongs : _mostPlayedSongs;
  List<Song> get _effectiveTopHitsSongs =>
      _isHindi ? _hindiTopHitsSongs : _topHitsSongs;
  List<Playlist> get _effectiveFeaturedPlaylists =>
      _isHindi ? _hindiFeaturedPlaylists : _featuredPlaylists;

  PlayerStyle get _style => Appearance.styleOf(context);
  PlayerPalette get _palette => _style.palette(_isLight);
  bool get _isLight => Theme.of(context).brightness == Brightness.light;
  Color get _bg => _palette.background;
  Color get _cardBg => _palette.surface;
  Color get _sheetBg => _palette.surface;
  Color get _textColor => _palette.ink;
  Color get _subtextColor => _palette.secondary;
  Color get _borderColor => _palette.edge;

  Playlist? _openedPlaylist;
  List<Playlist> _personalPlaylists = [];

  void _replacePersonalPlaylists(List<Playlist> items) {
    setState(() {
      _personalPlaylists = items;
      if (_openedPlaylist?.isPersonal == true) {
        _openedPlaylist = items.where((p) => p.id == _openedPlaylist!.id).firstOrNull;
      }
    });
  }
  bool _loadingPlaylist = false;

  Song? _current;
  int _searchRequest = 0;
  bool _searching = false;
  bool _searchError = false;
  _SearchFilter _filter = _SearchFilter.all;
  bool _homeMode = true;
  bool _noticeVisible = true;
  bool _fullScreen = false;
  bool _fullScreenLyrics = false;
  bool _isLoadingTrack = false;
  bool _isLoadingLyrics = false;
  int _playRequest = 0;

  Map<String, dynamic>? _lyrics;
  List<LyricLine> _parsedLyrics = [];

  StreamSubscription<bool>? _playingSub;
  StreamSubscription<ProcessingState>? _processingStateSub;
  StreamSubscription<Duration>? _historyPositionSub;
  final Stopwatch _songPlayStopwatch = Stopwatch();
  bool _historyAddedForCurrent = false;
  final Map<String, Future<List<Color>>> _paletteFutures = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _audio = audioHandler.player;
    audioHandler.onSkipNext = _next;
    audioHandler.onSkipPrevious = _previous;
    _audio.onPrepareNextTrack = _onPrepareNextTrack;
    _audio.onAutoCrossfadeTriggered = _onCrossfadeTriggered;

    _userProfile = widget.userProfile;
    if (_userProfile != null && _userProfile!.language.isNotEmpty) {
      _musicLanguage = _userProfile!.language;
    }
    UserStorage.getLanguage().then((l) {
      if (mounted) setState(() => _musicLanguage = l);
    });
    if (_userProfile == null) {
      UserStorage.getProfile().then((p) {
        if (mounted && p != null) {
          setState(() {
            _userProfile = p;
            if (p.language.isNotEmpty) {
              _musicLanguage = p.language;
            }
          });
        }
      });
    }
    _loadLikedSongs();
    _loadPersonalPlaylists();
    _loadOfflineSongs().then((_) => _restoreDownloads());
    _loadRecentSearches();
    _loadHistory();
    _loadEqualizer();
    UserStorage.getSongQuality().then((q) {
      if (mounted) setState(() => _songQuality = q);
    });

    UserStorage.getRepeatMode().then((modeStr) {
      if (!mounted) return;
      setState(() {
        switch (modeStr) {
          case 'all':
            _repeatMode = PlaybackRepeatMode.all;
            break;
          case 'one':
            _repeatMode = PlaybackRepeatMode.one;
            break;
          default:
            _repeatMode = PlaybackRepeatMode.off;
            break;
        }
      });
    });
    UserStorage.getShuffle().then((shuffled) {
      if (mounted) setState(() => _isShuffle = shuffled);
    });
    _queueAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _playerProgress = AnimationController(vsync: this);
    _fullScreenPageCtrl = PageController(keepPage: false);
    _playingSub = _audio.playingStream.listen((isPlaying) {
      if (isPlaying) {
        if (!_historyAddedForCurrent && _current != null) {
          _songPlayStopwatch.start();
        }
      } else {
        _songPlayStopwatch.stop();
      }
      if (mounted) setState(() {});
    });
    _historyPositionSub = _audio.positionStream.listen((pos) {
      if (!_historyAddedForCurrent && _current != null) {
        final elapsedMs = _songPlayStopwatch.elapsedMilliseconds;
        final dur = _audio.duration;
        final thresholdMs =
            AppConstants.minPlayDurationForHistorySeconds * 1000;
        final isShortTrack = dur != null &&
            dur.inSeconds > 0 &&
            dur.inSeconds < AppConstants.minPlayDurationForHistorySeconds;
        final thresholdMet = elapsedMs >= thresholdMs ||
            (isShortTrack && pos >= dur * 0.5);

        if (thresholdMet) {
          _historyAddedForCurrent = true;
          _onSongMeaningfullyPlayed(_current!);
          if (mounted) setState(() {});
        }
      }
    });
    // Detect song completion to auto-advance and update UI on state changes.
    _processingStateSub = _audio.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        _onSongCompleted();
      }
      if (mounted) setState(() {});
    });

    JarvisService.instance.onShowListeningOverlay = () => _listen(wakeWord: true);
    JarvisService.instance.init();
  }

  Future<void> _loadRecentSearches() async {
    final list = await UserStorage.getRecentSearches();
    if (mounted) setState(() => _recentSearches = list);
  }

  void _onSearchChanged(String value) {
    final query = value.trim();
    final request = ++_searchRequest;
    _searchDebounceTimer?.cancel();
    if (!widget.hasInternet) {
      setState(() {
        _fullSearchSubmitted = false;
        _searchSuggestions = [];
        _loadingSuggestions = false;
      });
      return;
    }
    setState(() {
      _fullSearchSubmitted = false;
      _searchSuggestions = [];
      _loadingSuggestions = query.isNotEmpty;
    });
    if (query.isEmpty) return;
    _searchDebounceTimer = Timer(const Duration(milliseconds: 250), () async {
      final suggestions = await Api.getSuggestions(query).timeout(
        const Duration(seconds: 6), onTimeout: () => <SearchSuggestion>[],
      );
      if (!mounted || request != _searchRequest) return;
      setState(() {
        _searchSuggestions = suggestions;
        _loadingSuggestions = false;
      });
    });
  }

  void _editQuery(String text) {
    _search.value = TextEditingValue(
      text: text, selection: TextSelection.collapsed(offset: text.length),
    );
    _onSearchChanged(text);
    _searchFocusNode.requestFocus();
  }

  void _selectFilter(_SearchFilter filter) => setState(() => _filter = filter);

  void _exitSearch() {
    _searchRequest++;
    _search.clear();
    _searchFocusNode.unfocus();
    _searchDebounceTimer?.cancel();
    setState(() {
      _homeMode = true;
      _fullSearchSubmitted = false;
      _searchSuggestions = [];
      _loadingSuggestions = false;
      _artistResults = [];
      _results = [];
      _albumResults = [];
      _playlistResults = [];
    });
  }

  @override
  void didUpdateWidget(covariant SonixHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hasInternet && !widget.hasInternet) {
      _searchDebounceTimer?.cancel();
      _searchFocusNode.unfocus();
      final route = _voiceRoute;
      if (route != null && route.isActive) {
        route.navigator?.removeRoute(route);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    JarvisService.instance.onShowListeningOverlay = null;
    _downloadTimer?.cancel();
    _sleepTimer?.cancel();
    _playerProgress.dispose();
    _queueAnim.dispose();
    _fullScreenPageCtrl.dispose();
    _searchDebounceTimer?.cancel();
    _searchFocusNode.dispose();
    _playingSub?.cancel();
    _processingStateSub?.cancel();
    _historyPositionSub?.cancel();
    _songPlayStopwatch.stop();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _watchDownloads = true;
      _checkDownloads();
      JarvisService.instance.onAppForeground();
    } else if (state == AppLifecycleState.paused ||
               state == AppLifecycleState.detached ||
               state == AppLifecycleState.hidden) {
      final route = _voiceRoute;
      if (route != null && route.isActive) route.navigator?.removeRoute(route);
      _watchDownloads = false;
      _downloadTimer?.cancel();
      JarvisService.instance.onAppBackground();
    }
  }

  /* ------------------------------- SEARCH -------------------------------- */

  Future<void> _rememberSearch(String query) async {
    await UserStorage.saveRecentSearch(query);
    await _loadRecentSearches();
  }

  Future<void> _runSearch(String value, {bool retry = false}) async {
    final query = value.trim();
    if (query.isEmpty) return;
    if (!widget.hasInternet) {
      _message('Connect to the internet to search.');
      return;
    }
    final request = ++_searchRequest;
    _searchFocusNode.unfocus();
    _searchDebounceTimer?.cancel();
    _search.value = TextEditingValue(
      text: query, selection: TextSelection.collapsed(offset: query.length),
    );
    if (!retry) unawaited(_rememberSearch(query));
    setState(() {
      if (!retry) _filter = _SearchFilter.all;
      _searchError = false;
      _searching = true;
      _homeMode = false;
      _fullSearchSubmitted = true;
      _loadingSuggestions = false;
      _searchSuggestions = [];
      _artistResults = [];
      _results = [];
      _albumResults = [];
      _playlistResults = [];
    });

    // Each category can arrive independently. Editing, resubmitting or leaving
    // invalidates all outstanding responses, even if the next query is identical.
    Future<void> fetch<T>(Future<List<T>> call, ValueChanged<List<T>> apply) async {
      try {
        final rows = await call.timeout(const Duration(seconds: 10));
        if (mounted && request == _searchRequest) setState(() => apply(rows));
      } catch (_) {
        if (mounted && request == _searchRequest) setState(() => _searchError = true);
      }
    }

    await Future.wait([
      fetch(Api.searchSongs(query), (rows) => _results = rows),
      fetch(Api.searchArtists(query), (rows) => _artistResults = rows),
      fetch(Api.searchAlbums(query), (rows) => _albumResults = rows),
      fetch(Api.searchPlaylists(query, n: 10), (rows) => _playlistResults = rows),
    ]);
    if (mounted && request == _searchRequest) setState(() => _searching = false);
  }

  Future<void> _openPlaylist(Playlist playlist) async {
    if (!widget.hasInternet) {
      _message('Connect to the internet to open playlists.');
      return;
    }
    setState(() {
      _openedPlaylist = playlist;
      _viewingLikedSongs = false;
      _viewingOfflineSongs = false;
      _loadingPlaylist = playlist.songs.isEmpty && !playlist.isPersonal;
    });

    if (playlist.songs.isEmpty && !playlist.isPersonal) {
      try {
        final Playlist? full;
        if (playlist.type == 'ALBUM') {
          full = await Api.album(playlist.id);
        } else if (playlist.type == 'ARTIST') {
          full = await Api.artist(playlist.id);
        } else {
          full = await Api.playlist(playlist.id);
        }
        if (mounted && _openedPlaylist == playlist) {
          setState(() {
            _openedPlaylist = full ?? playlist;
            _loadingPlaylist = false;
          });
        }
      } catch (_) {
        if (mounted && _openedPlaylist == playlist) {
          setState(() => _loadingPlaylist = false);
        }
      }
    }
  }

  /* ------------------------------ PLAYBACK ------------------------------- */

  Future<void> _changeQuality(String quality) async {
    if (!mounted || quality == _songQuality) return;
    setState(() => _songQuality = quality);
    final saved = UserStorage.saveSongQuality(quality);
    if (_preparedSong != null && !_preparedSong!.isLocalAudio) {
      _preparedSong = null;
      _preparedStreamUrl = null;
      _audio.clearPrepared();
    }
    await saved;
    if (!mounted || quality != _songQuality) return;
    final song = _current;
    if (song == null ||
        song.isLocalAudio ||
        _isLoadingTrack ||
        _audio.isCrossfading) {
      return;
    }
    final next = song.playbackUrl(quality);
    final previous = song.streamUrl;
    if (next == null || previous == null || next == previous) return;
    final request = _playRequest;
    final position = _audio.position;
    bool stillCurrent() =>
        mounted &&
        _playRequest == request &&
        _songQuality == quality &&
        _current?.id == song.id;
    try {
      await _audio.switchStream(_sourceForSong(song, next), position);
      if (stillCurrent()) {
        setState(() => _current = song.copyWith(streamUrl: next));
      }
    } catch (_) {
      if (!stillCurrent()) return;
      try {
        await _audio.switchStream(_sourceForSong(song, previous), position);
        if (stillCurrent()) {
          _message('This track is using its previous quality.');
        }
      } catch (_) {
        if (stillCurrent()) _message('Could not reload this track.');
      }
    }
  }

  AudioSource _sourceForSong(Song song, String stream) {
    if (song.isLocalAudio || stream.startsWith('/') ||
        stream.startsWith('file:') ||
        (stream.length > 2 && stream[1] == ':')) {
      final cleanPath = stream.startsWith('file://')
          ? Uri.parse(stream).toFilePath()
          : stream;
      return AudioSource.file(cleanPath, tag: song.id);
    }
    return AudioSource.uri(Uri.parse(stream), tag: song.id);
  }

  /// Resolve a song's stream URL and full metadata via the API.
  Future<(Song, String?)?> _resolveSong(Song song) async {
    if (song.isLocalAudio) return (song, song.streamUrl);
    Map<String, dynamic>? details;
    try {
      details = await Api.details(song.id);
    } catch (_) {}
    Song resolved = details == null ? song : Song.fromJson(details);
    if (resolved.downloadUrls.isEmpty && song.downloadUrls.isNotEmpty) {
      resolved = resolved.copyWith(downloadUrls: song.downloadUrls);
    }
    if (resolved.downloadUrls.isEmpty && resolved.streamUrl == null) {
      try {
        final query = '${song.title} ${song.artist}';
        final results = await Api.searchSongs(query, n: 5);
        if (results.isNotEmpty) {
          final first = results.first;
          final moreDetails = await Api.details(first.id);
          if (moreDetails != null) {
            resolved = Song.fromJson(moreDetails);
          } else {
            resolved = first;
          }
        }
      } catch (_) {}
    }
    return (resolved, resolved.playbackUrl(_songQuality));
  }

  /// Low-level: play a single song directly on the CrossfadePlayer.
  /// Does NOT touch queues or modes — callers manage that.
  Future<void> _play(Song song, {bool isHistoryNavigation = false}) async {
    final request = ++_playRequest;
    _preparedSong = null;
    _preparedStreamUrl = null;
    _isNavigatingHistory = isHistoryNavigation;

    // Same track -> just toggle play/pause.
    if (_current?.id == song.id && !_isLoadingTrack) {
      if (_audio.playing) {
        await _audio.pause();
      } else {
        unawaited(_audio.play());
      }
      if (mounted) setState(() {});
      return;
    }

    if (!widget.hasInternet && !song.isLocalAudio) {
      _message('Connect to the internet to play online songs.');
      return;
    }

    // If starting a new track outside of history navigation, truncate any forward history branch
    if (!isHistoryNavigation) {
      if (_playbackHistoryIndex >= 0 &&
          _playbackHistoryIndex < _playbackHistory.length - 1) {
        _playbackHistory.removeRange(
          _playbackHistoryIndex + 1,
          _playbackHistory.length,
        );
      }
    }

    // 1. Immediately update notification metadata with the incoming song so it never disappears
    audioHandler.setSongItem(
      id: song.id,
      title: song.title,
      artist: song.artist,
      album: song.album,
      artwork: song.artwork,
      duration: song.duration > 0 ? Duration(seconds: song.duration) : null,
    );
    // 2. Keep the notification persistent in buffering state so Android OS does not dismiss it
    audioHandler.setLoading(true);

    // Stop previous track immediately so old audio doesn't play while new song is being fetched
    unawaited(_audio.stop());

    setState(() {
      _current = song;
      _isLoadingTrack = true;
      _isLoadingLyrics = true;
      _lyrics = null;
      _parsedLyrics = [];
      _songPlayStopwatch.reset();
      _historyAddedForCurrent = false;
    });

    try {
      if (!mounted || request != _playRequest) {
        audioHandler.setLoading(false);
        return;
      }

      final result = await _resolveSong(song);
      if (!mounted || request != _playRequest) {
        audioHandler.setLoading(false);
        return;
      }

      if (result == null) {
        audioHandler.setLoading(false);
        setState(() {
          _isLoadingTrack = false;
          _isLoadingLyrics = false;
        });
        return;
      }

      final (resolved, stream) = result;

      setState(() => _current = resolved.copyWith(streamUrl: stream));

      if (stream != null) {
        final source = _sourceForSong(resolved, stream);
        audioHandler.setSongItem(
          id: resolved.id,
          title: resolved.title,
          artist: resolved.artist,
          album: resolved.album,
          artwork: resolved.artwork,
          duration: resolved.duration > 0
              ? Duration(seconds: resolved.duration)
              : null,
        );
        audioHandler.setLoading(false);
        await _audio.playDirect(source, fadeCurrentOut: false);
        if (!mounted || request != _playRequest) return;
        if (_audio.playing) {
          _songPlayStopwatch.start();
        }
        setState(() => _isLoadingTrack = false);
      } else if (mounted && request == _playRequest) {
        audioHandler.setLoading(false);
        setState(() {
          _isLoadingTrack = false;
          _isLoadingLyrics = false;
        });
      }

      // Fetch lyrics in background (online tracks only, while connected).
      if (widget.hasInternet && !resolved.id.startsWith('offline_')) {
        final lyricData = await Api.lyrics(resolved);
        if (!mounted || request != _playRequest) return;
        setState(() {
          _lyrics = lyricData;
          _parsedLyrics = parseLyrics(lyricData?['syncedLyrics'] as String?);
          _isLoadingLyrics = false;
        });
      } else {
        setState(() {
          _lyrics = null;
          _parsedLyrics = [];
          _isLoadingLyrics = false;
        });
      }
    } catch (_) {
      audioHandler.setLoading(false);
      if (mounted && request == _playRequest) {
        setState(() {
          _isLoadingTrack = false;
          _isLoadingLyrics = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This track could not be loaded.')),
        );
      }
    }
  }

  /* ------------- MODE 1: Individual song + suggestions queue ------------- */

  /// Called when user selects an individual song (from Home, Search, etc.).
  /// Clears existing queue, plays the song, fetches 15 suggestions.
  Future<void> _playSongForSuggestionMode(Song song) async {
    if (!widget.hasInternet && !song.isLocalAudio) {
      _message('Connect to the internet to play online songs.');
      return;
    }
    // Switch to suggestion mode and clear everything.
    setState(() {
      _playbackMode = PlaybackMode.suggestions;
      _suggestionQueue = [];
      _playlistQueue = [];
      _playlistQueueIndex = -1;
    });

    // Play the selected song.
    await _play(song);
    if (!mounted || _current?.id != song.id) return;

    // Fetch 15 suggestions.
    unawaited(_fetchSuggestions(song.id));
  }

  /// Called when a song is played by Jarvis voice assistant.
  /// Empties the current playing queue, plays the Jarvis song (making it current),
  /// and fetches the next 15 suggested songs to populate the queue.
  Future<void> _playSongFromJarvis(Song song) async {
    if (!widget.hasInternet && !song.isLocalAudio) {
      _message('Connect to the internet to play online songs.');
      return;
    }
    // 1. Empty the current playing queue and set mode to suggestions
    setState(() {
      _playbackMode = PlaybackMode.suggestions;
      _suggestionQueue = [];
      _playlistQueue = [];
      _playlistQueueIndex = -1;
      _isFetchingSuggestions = false;
      // Truncate any forward history branch so the queue reflects only the new track & its suggestions
      if (_playbackHistoryIndex >= 0 &&
          _playbackHistoryIndex < _playbackHistory.length - 1) {
        _playbackHistory.removeRange(
          _playbackHistoryIndex + 1,
          _playbackHistory.length,
        );
      }
    });

    // 2. Play the selected song requested by Jarvis
    await _play(song);
    if (!mounted) return;

    // 3. Fetch the next 15 suggested songs and put them on the queue
    final activeSongId = _current?.id ?? song.id;
    if (activeSongId.isNotEmpty && !activeSongId.startsWith('offline_')) {
      await _fetchSuggestionsForJarvis(activeSongId, song);
    }
  }

  /// Fetches next 15 suggested songs for a track played by Jarvis and sets _suggestionQueue.
  Future<void> _fetchSuggestionsForJarvis(String songId, Song fallbackSong) async {
    if (!widget.hasInternet) return;
    _isFetchingSuggestions = true;
    try {
      List<Song> suggestions = await Api.suggestions(songId, limit: 15);
      // Fallback if webradio.getSong returned empty
      if (suggestions.isEmpty) {
        final query = fallbackSong.artist.isNotEmpty ? fallbackSong.artist : fallbackSong.title;
        if (query.isNotEmpty) {
          try {
            suggestions = await Api.searchSongs(query, n: 16);
          } catch (_) {}
        }
      }
      if (!mounted) return;
      final currentId = _current?.id ?? songId;
      final unique = suggestions
          .where((s) => s.id != currentId && !_suggestionQueue.any((q) => q.id == s.id))
          .take(15)
          .toList();
      setState(() {
        _suggestionQueue = unique;
      });
    } catch (e) {
      debugPrint('[Jarvis] Error fetching suggestions for queue: $e');
    } finally {
      _isFetchingSuggestions = false;
    }
  }

  /// Fetch exactly 15 suggestions. Replaces the suggestion queue entirely.
  Future<void> _fetchSuggestions(String songId) async {
    if (!widget.hasInternet ||
        _playbackMode == PlaybackMode.playlist ||
        songId.startsWith('offline_')) {
      return;
    }
    if (_isFetchingSuggestions) return;
    _isFetchingSuggestions = true;
    try {
      final suggestions = await Api.suggestions(songId, limit: 15);
      if (!mounted) return;
      // Filter out the currently playing song to avoid duplication.
      final currentId = _current?.id;
      final unique = suggestions
          .where((s) => s.id != currentId && !_suggestionQueue.any((q) => q.id == s.id))
          .toList();
      if (_suggestionQueue.isNotEmpty) {
        setState(() => _suggestionQueue.addAll(unique));
      } else {
        setState(() => _suggestionQueue = unique);
      }
    } catch (_) {
      // Silently ignore fetch errors.
    } finally {
      _isFetchingSuggestions = false;
    }
  }

  /* -------------------- MODE 2: Playlist repeat queue -------------------- */

  /// Called when user presses Play All / Shuffle on a playlist or liked songs.
  /// Clears suggestion queue, loads all playlist songs, plays first, repeats.
  Future<void> _playPlaylist(List<Song> songs) => _playPlaylistSong(songs, 0);

  /// Plays a playlist starting at a specific song index in playlist repeat mode.
  Future<void> _playPlaylistSong(List<Song> songs, int startIndex) async {
    if (songs.isEmpty || startIndex < 0 || startIndex >= songs.length) return;
    if (!widget.hasInternet && !songs[startIndex].isLocalAudio) {
      _message('Connect to the internet to play online songs.');
      return;
    }

    setState(() {
      _playbackMode = PlaybackMode.playlist;
      _suggestionQueue = [];
      _unshuffledPlaylist = List<Song>.from(songs);
      if (_isShuffle && songs.length > 2) {
        final startSong = songs[startIndex];
        final remaining = <Song>[];
        for (int i = 0; i < songs.length; i++) {
          if (i != startIndex) remaining.add(songs[i]);
        }
        remaining.shuffle();
        _playlistQueue = [startSong, ...remaining];
        _playlistQueueIndex = 0;
      } else {
        _playlistQueue = [...songs];
        _playlistQueueIndex = startIndex;
      }
    });

    await _play(songs[startIndex]);
  }

  /* -------------------- Song completion / auto-advance ------------------- */

  /// Called when the active player reaches ProcessingState.completed.
  void _onSongCompleted() {
    if (_isLoadingTrack || _current == null) return;
    // If an active crossfade is currently transitioning, skip auto-advance.
    if (_audio.isCrossfading) return;
    if (_repeatMode == PlaybackRepeatMode.one) {
      _audio.seek(Duration.zero);
      _audio.play();
      _songPlayStopwatch.reset();
      _historyAddedForCurrent = false;
      if (mounted) setState(() {});
      return;
    }
    _next();
  }

  /// Advance to the next song based on current playback mode.
  void _advanceToNextSong() {
    if (_playbackMode == PlaybackMode.playlist) {
      _advancePlaylist();
    } else {
      _advanceSuggestionQueue();
    }
  }

  void _advancePlaylist() {
    if (_playlistQueue.isEmpty) return;
    final nextIdx = _playlistQueueIndex + 1;
    if (nextIdx < _playlistQueue.length) {
      _playlistQueueIndex = nextIdx;
      _play(_playlistQueue[_playlistQueueIndex]);
    } else if (_repeatMode == PlaybackRepeatMode.all) {
      _playlistQueueIndex = 0;
      _play(_playlistQueue[_playlistQueueIndex]);
    } else {
      _audio.pause();
      _audio.seek(Duration.zero);
      if (mounted) setState(() {});
    }
  }

  void _advanceSuggestionQueue() {
    if (_suggestionQueue.isEmpty) {
      // Queue exhausted — fetch more based on current song.
      if (_current != null) {
        _fetchSuggestions(_current!.id).then((_) {
          if (_suggestionQueue.isNotEmpty && mounted) {
            final next = _suggestionQueue.removeAt(0);
            setState(() {});
            _play(next);
          }
        });
      }
      return;
    }

    final next = _suggestionQueue.removeAt(0);
    setState(() {});
    _play(next);

    // If queue is now empty after this removal, prefetch next batch.
    if (_suggestionQueue.isEmpty && _current != null) {
      unawaited(_fetchSuggestions(next.id));
    }
  }

  /* ----------------------- Crossfade callbacks --------------------------- */

  /// Called ~13s before song ends (prefetch window: 8s before crossfade starts).
  void _onPrepareNextTrack() {
    if (_repeatMode == PlaybackRepeatMode.one) return;
    final nextSong = _peekNextSong();
    if (nextSong == null) return;
    if (!widget.hasInternet && !nextSong.isLocalAudio) return;

    _resolveSong(nextSong).then((result) {
      if (result == null || !mounted) return;
      final (resolved, stream) = result;
      if (stream != null) {
        _preparedSong = resolved;
        _preparedStreamUrl = stream;
        _audio.prepareNext(_sourceForSong(resolved, stream), uri: stream);
      }
    }).catchError((_) {});
  }

  /// Called when 5 seconds remain — start the 5s crossfade transition.
  void _onCrossfadeTriggered() {
    if (_repeatMode == PlaybackRepeatMode.one) return;
    if (_audio.isCrossfading || _isLoadingTrack) return;
    final nextSong = _peekNextSong();
    if (nextSong == null) return;
    if (!widget.hasInternet && !nextSong.isLocalAudio) return;

    void executeCrossfade(Song resolved, String stream) {
      final source = _sourceForSong(resolved, stream);
      _audio.startCrossfade(
        nextSource: source,
        nextUri: stream,
        onCompleted: () {
          if (!mounted) return;
          _consumeNextSong(resolved);

          setState(() {
            _current = resolved.copyWith(streamUrl: stream);
            _isLoadingTrack = false;
            _songPlayStopwatch.reset();
            _historyAddedForCurrent = false;
            _lyrics = null;
            _parsedLyrics = [];
            _isLoadingLyrics = true;
            if (_audio.playing) {
              _songPlayStopwatch.start();
            }
          });

          _preparedSong = null;
          _preparedStreamUrl = null;

          audioHandler.setSongItem(
            id: resolved.id,
            title: resolved.title,
            artist: resolved.artist,
            album: resolved.album,
            artwork: resolved.artwork,
            duration: resolved.duration > 0
                ? Duration(seconds: resolved.duration)
                : null,
          );

          if (widget.hasInternet && !resolved.id.startsWith('offline_')) {
            Api.lyrics(resolved).then((lyricData) {
              if (mounted && _current?.id == resolved.id) {
                setState(() {
                  _lyrics = lyricData;
                  _parsedLyrics = parseLyrics(lyricData?['syncedLyrics'] as String?);
                  _isLoadingLyrics = false;
                });
              }
            }).catchError((_) {
              if (mounted && _current?.id == resolved.id) {
                setState(() {
                  _isLoadingLyrics = false;
                });
              }
            });
          } else if (mounted && _current?.id == resolved.id) {
            setState(() => _isLoadingLyrics = false);
          }
        },
      );
    }

    if (_preparedSong != null &&
        _preparedSong!.id == nextSong.id &&
        _preparedStreamUrl != null) {
      executeCrossfade(_preparedSong!, _preparedStreamUrl!);
    } else {
      _resolveSong(nextSong).then((result) {
        if (result == null || !mounted) return;
        final (resolved, stream) = result;
        if (stream == null) return;
        executeCrossfade(resolved, stream);
      }).catchError((_) {});
    }
  }

  /// Peek at the next song WITHOUT removing it from the queue.
  Song? _peekNextSong() {
    if (_repeatMode == PlaybackRepeatMode.one) return null;
    if (_playbackHistoryIndex < _playbackHistory.length - 1) {
      return _playbackHistory[_playbackHistoryIndex + 1];
    }
    if (_playbackMode == PlaybackMode.playlist) {
      if (_playlistQueue.isEmpty) return null;
      final nextIdx = _playlistQueueIndex + 1;
      if (nextIdx < _playlistQueue.length) {
        return _playlistQueue[nextIdx];
      } else if (_repeatMode == PlaybackRepeatMode.all) {
        return _playlistQueue.first;
      } else {
        return null;
      }
    } else {
      return _suggestionQueue.isNotEmpty ? _suggestionQueue.first : null;
    }
  }

  /// Consume (advance past) the next song in the queue.
  void _consumeNextSong([Song? justPlayed]) {
    if (_playbackHistoryIndex < _playbackHistory.length - 1) {
      _playbackHistoryIndex++;
      setState(() {});
      return;
    }
    if (_playbackMode == PlaybackMode.playlist) {
      if (_playlistQueue.isEmpty) return;
      final nextIdx = _playlistQueueIndex + 1;
      if (nextIdx < _playlistQueue.length) {
        _playlistQueueIndex = nextIdx;
      } else if (_repeatMode == PlaybackRepeatMode.all) {
        _playlistQueueIndex = 0;
      }
    } else {
      if (_suggestionQueue.isNotEmpty) {
        final consumed = _suggestionQueue.removeAt(0);
        // If queue just became empty, trigger a prefetch.
        if (_suggestionQueue.isEmpty) {
          final targetSong = justPlayed ?? _current ?? consumed;
          unawaited(_fetchSuggestions(targetSong.id));
        }
      }
    }
    setState(() {});
  }

  /* ---------------------- Next / Previous / Controls --------------------- */

  void _next() {
    if (_isLoadingTrack || _current == null) return;

    // Traverse forward in session playback history if user navigated backward earlier
    if (_playbackHistoryIndex < _playbackHistory.length - 1) {
      _playbackHistoryIndex++;
      final nextSong = _playbackHistory[_playbackHistoryIndex];
      _play(nextSong, isHistoryNavigation: true).then((_) {
        // If we reached the tip of playback history and queue is empty, prefetch suggestions
        if (_playbackHistoryIndex == _playbackHistory.length - 1 &&
            _suggestionQueue.isEmpty &&
            mounted) {
          unawaited(_fetchSuggestions(nextSong.id));
        }
      });
      return;
    }

    // At the tip: advance to next song in queue/mode
    _advanceToNextSong();
  }

  void _previous() {
    if (_isLoadingTrack) return;

    Song? songToPlay;

    // 1. Navigate backward in active session playback history
    if (_playbackHistoryIndex > 0) {
      _playbackHistoryIndex--;
      songToPlay = _playbackHistory[_playbackHistoryIndex];
    } else {
      // 2. Fall back to persistent recently played history
      if (_history.isNotEmpty) {
        final currentIdx = _history.indexWhere((s) => s.id == _current?.id);
        if (currentIdx >= 0 && currentIdx + 1 < _history.length) {
          songToPlay = _history[currentIdx + 1];
        } else if (_history.length > 1) {
          songToPlay = _history[1];
        } else if (_history.isNotEmpty && _history.first.id != _current?.id) {
          songToPlay = _history.first;
        }
        if (songToPlay != null) {
          _playbackHistory.insert(0, songToPlay);
          _playbackHistoryIndex = 0;
        }
      }
    }

    if (_playbackMode == PlaybackMode.playlist &&
        _playlistQueue.isNotEmpty) {
      _playlistQueueIndex =
          (_playlistQueueIndex - 1 + _playlistQueue.length) %
              _playlistQueue.length;
      songToPlay = _playlistQueue[_playlistQueueIndex];
      _play(songToPlay, isHistoryNavigation: true);
      return;
    }

    if (songToPlay == null) return;

    // CRITICAL USER REQUIREMENT:
    // Whenever the user clicks previous button, the queue must be empty
    // and the next 15 songs will be fetched from suggestions and put into the queue.
    setState(() {
      _suggestionQueue = [];
      _playlistQueue = [];
      _playbackMode = PlaybackMode.suggestions;
    });

    _play(songToPlay, isHistoryNavigation: true).then((_) {
      if (mounted) {
        unawaited(_fetchSuggestions(songToPlay!.id));
      }
    });
  }

  void _togglePlayPause() {
    if (_current == null) return;
    if (_audio.processingState == ProcessingState.completed) {
      _advanceToNextSong();
      return;
    }
    if (_audio.playing) {
      unawaited(_audio.pause());
    } else {
      unawaited(_audio.play());
    }
  }

  /// Builds a unified play/pause button that visibly shows a loading spinner
  /// whenever the song is resolving, loading, or buffering.
  Widget _buildPlayPauseButton({
    required double iconSize,
    required double spinnerSize,
    required double strokeWidth,
    Color? color,
    bool solid = false,
  }) {
    final effectiveColor =
        color ?? (_isLight ? const Color(0xff0f172a) : Colors.white);
    return StreamBuilder<bool>(
      stream: _audio.playingStream,
      initialData: _audio.playing,
      builder: (_, playSnap) {
        final isPlaying = playSnap.data ?? _audio.playing;
        return StreamBuilder<ProcessingState>(
          stream: _audio.processingStateStream,
          initialData: _audio.processingState,
          builder: (_, procSnap) {
            final proc = procSnap.data ?? _audio.processingState;
            final isBuffering =
                _isLoadingTrack ||
                proc == ProcessingState.buffering ||
                proc == ProcessingState.loading;

            return IconButton(
              tooltip: isPlaying ? 'Pause' : 'Play',
              onPressed: isBuffering ? null : _togglePlayPause,
              icon: isBuffering
                  ? SizedBox(
                      width: spinnerSize,
                      height: spinnerSize,
                      child: CircularProgressIndicator(
                        strokeWidth: strokeWidth,
                        color: effectiveColor,
                      ),
                    )
                  : Icon(
                      solid
                          ? (isPlaying
                                ? PhosphorIconsFill.pause
                                : PhosphorIconsFill.play)
                          : (isPlaying
                                ? PhosphorIconsRegular.pauseCircle
                                : PhosphorIconsRegular.playCircle),
                      size: iconSize,
                      color: effectiveColor,
                    ),
            );
          },
        );
      },
    );
  }

  void _seek(double seconds) =>
      _audio.seek(Duration(milliseconds: (seconds * 1000).round()));

  /* ------------------------------- PALETTE ------------------------------- */

  Future<List<Color>> _paletteFor(Song song) {
    final key = song.artwork.trim().isEmpty
        ? _fallbackArt
        : song.artwork.trim();
    return _paletteFutures.putIfAbsent(key, () async {
      try {
        final ImageProvider imageProvider;
        if (key.startsWith('/') ||
            key.startsWith('file:') ||
            (key.length > 2 && key[1] == ':')) {
          final clean =
              key.startsWith('file://') ? Uri.parse(key).toFilePath() : key;
          imageProvider = FileImage(File(clean));
        } else {
          imageProvider = NetworkImage(key);
        }
        final palette = await PaletteGenerator.fromImageProvider(
          imageProvider,
          maximumColorCount: 12,
        );
        final colors = <Color>[
          if (palette.dominantColor != null) palette.dominantColor!.color,
          ...palette.colors,
        ];
        final representative = <Color>[];
        for (final color in colors) {
          final toned = _toneArtworkColor(color);
          if (representative.every(
            (item) => _colorDistance(item, toned) > 42,
          )) {
            representative.add(toned);
          }
          if (representative.length == 3) break;
        }
        return representative.isEmpty
            ? const [Color(0xff25213f), Color(0xff0b0b12)]
            : representative;
      } catch (_) {
        return const [Color(0xff25213f), Color(0xff0b0b12)];
      }
    });
  }

  List<Color> _paletteOrDefault(AsyncSnapshot<List<Color>> snapshot) =>
      snapshot.data ?? const [Color(0xff25213f), Color(0xff0b0b12)];

  Color _toneArtworkColor(Color color) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withSaturation((hsl.saturation * 1.1).clamp(.35, .95))
        .withLightness(hsl.lightness.clamp(.28, .62))
        .toColor();
  }

  double _colorDistance(Color first, Color second) {
    final red = (first.r - second.r) * 255;
    final green = (first.g - second.g) * 255;
    final blue = (first.b - second.b) * 255;
    return math.sqrt(red * red + green * green + blue * blue);
  }

  /* -------------------------------- BUILD -------------------------------- */

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop:
          !_fullScreen &&
          _openedPlaylist == null &&
          !_viewingLikedSongs &&
          !_viewingOfflineSongs &&
          _shelf == _Shelf.all &&
          _homeMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          if (_fullScreen) {
            if (_queueAnim.value > 0.05) {
              _queueAnim.animateTo(0.0, curve: Curves.easeOutCubic);
              return;
            }
            _closePlayer();
          } else if (_openedPlaylist != null) {
            setState(() => _openedPlaylist = null);
          } else if (_viewingLikedSongs) {
            setState(() => _viewingLikedSongs = false);
          } else if (_viewingOfflineSongs) {
            setState(() => _viewingOfflineSongs = false);
          } else if (!_homeMode) {
            if (_fullSearchSubmitted && _search.text.trim().isNotEmpty) {
              _onSearchChanged(_search.text);
            } else {
              _exitSearch();
            }
          } else {
            _selectShelf(_Shelf.all);
          }
        }
      },
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(
          key: _playerStageKey,
          children: [
            IgnorePointer(ignoring: _fullScreen, child: _styledLibrary()),
            if (_fullScreen && _current != null)
              Positioned.fill(child: _playerTransition(_current!)),
          ],
        ),
      ),
    );
  }

  Route<Song>? _voiceRoute;
  bool _openingVoice = false;

  Future<void> _listen({bool wakeWord = false}) async {
    if (!mounted || _openingVoice || _voiceRoute != null) return;
    if (!widget.hasInternet) {
      if (!wakeWord) {
        _message('Connect to the internet to use voice search.');
      }
      return;
    }
    _openingVoice = true;
    final jarvis = JarvisService.instance;
    final resumeMusic = _audio.playing;
    final prior = _current?.id;
    Song? selection;
    try {
      _searchFocusNode.unfocus();
      await jarvis.stopWakeWordListening();
      if (!mounted) return;
      if (resumeMusic) await _audio.pause();
      if (!mounted) return;
      final route = MaterialPageRoute<Song>(
        fullscreenDialog: true,
        builder: (_) => JarvisListeningOverlay(
          wakeWord: wakeWord,
          recent: _history.isNotEmpty ? _history : _effectiveTrendingSongs,
          hasHistory: _history.isNotEmpty,
          search: _voiceSearch,
          add: _myPlaylists,
        ),
      );
      _voiceRoute = route;
      selection = await Navigator.of(context).push(route);
    } finally {
      _voiceRoute = null;
      await jarvis.cancelSpeechRecognition();
      await jarvis.stopAllJarvisAudio();
      await jarvis.resumeWakeWordListening();
      _openingVoice = false;
    }
    if (!mounted) return;
    if (selection != null) {
      await _playSongFromJarvis(selection);
    } else if (resumeMusic && _current?.id == prior && !_audio.playing) {
      await _audio.play();
    }
  }

  Future<List<Song>> _voiceSearch(String text) async {
    final query = JarvisService.songQuery(text);
    if (query.isEmpty) return [];
    final normalized = query.toLowerCase();
    final local = _offlineSongs.where((song) =>
        normalized == song.title.toLowerCase() ||
        normalized == '${song.title} ${song.artist}'.toLowerCase()).toList();
    if (local.isNotEmpty) return local;
    if (!widget.hasInternet) return [];
    final tracks = await Api.searchSongs(query, n: 8)
        .timeout(const Duration(seconds: AppConstants.jarvisRequestTimeoutSeconds));
    return tracks;
  }

  void _selectShelf(_Shelf shelf) {
    setState(() => _shelf = shelf);
  }

  void _closeCollection() => setState(() => _openedPlaylist = null);

  void _navigate(_Destination target) {
    if (target == _Destination.settings) return _openSettings();
    if (target == _Destination.search &&
        !_homeMode &&
        _openedPlaylist == null &&
        !_viewingOfflineSongs &&
        !_viewingLikedSongs) {
      _searchFocusNode.requestFocus();
      return;
    }
    if (target == _Destination.profile) {
      _openUserMenu();
      return;
    }
    _exitSearch();
    setState(() {
      _openedPlaylist = null;
      _viewingLikedSongs = target == _Destination.likes;
      _viewingOfflineSongs = target == _Destination.offline;
      _homeMode =
          target != _Destination.search;
      _shelf = _Shelf.all;
    });
    if (target == _Destination.search) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_homeMode) _searchFocusNode.requestFocus();
      });
    }
    if (_viewingOfflineSongs && _offlineSongs.isEmpty && !_isScanningOffline) {
      unawaited(_scanDeviceForAudio(showFeedback: false));
    }
  }

  void _changePlayerPage(int page) {
    setState(() => _fullScreenLyrics = page == 1);
  }

  void _mountPlayer() {
    if (_fullScreen) return;
    _queueAnim.value = 0;
    setState(() {
      _fullScreenLyrics = false;
      _fullScreen = true;
    });
  }

  void _closePlayer() => _settlePlayer(false);

  void _openFullScreen() {
    if (_current == null) return;
    _mountPlayer();
    _settlePlayer(true);
  }

  void _settlePlayer(bool expand) {
    final curve = _draggingPlayer ? Curves.easeOutCubic : Curves.easeInOut;
    _draggingPlayer = false;
    _dragFromScroll = false;
    if (!expand) _queueAnim.value = 0;
    final target = expand ? 1.0 : 0.0;
    final remaining = (target - _playerProgress.value).abs();
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: (140 + 300 * remaining).round());
    // Starting another drag cancels this ticker and its completion callback.
    _playerProgress
        .animateTo(target, duration: duration, curve: curve)
        .then((_) {
          if (mounted && !expand) setState(() => _fullScreen = false);
        });
  }

  /* --------------------------------- HOME -------------------------------- */

  Widget _notice() {
    if (AppConstants.noticeContent.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 22),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _isLight ? AppConstants.noticeBgLight : AppConstants.noticeBgDark,
        border: Border.all(
          color: _isLight
              ? AppConstants.noticeBorderLight
              : AppConstants.noticeBorderDark,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            PhosphorIconsRegular.info,
            color: _isLight
                ? AppConstants.noticeIconLight
                : AppConstants.noticeIconDark,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (AppConstants.noticeTitle.trim().isNotEmpty)
                  Text(
                    AppConstants.noticeTitle,
                    style: TextStyle(
                      color: _isLight
                          ? AppConstants.noticeTitleLight
                          : AppConstants.noticeTitleDark,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                Text(
                  AppConstants.noticeContent,
                  style: TextStyle(
                    fontSize: 12,
                    color: _isLight
                        ? AppConstants.noticeTextLight
                        : AppConstants.noticeTextDark,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _noticeVisible = false),
            icon: Icon(
              PhosphorIconsRegular.x,
              size: 17,
              color: _isLight
                  ? AppConstants.noticeCloseIconLight
                  : AppConstants.noticeCloseIconDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _art(String url, {required double width, required double height}) {
    final cleanUrl = url.trim();
    if (cleanUrl.isNotEmpty &&
        (cleanUrl.startsWith('/') ||
            cleanUrl.startsWith('file:') ||
            (cleanUrl.length > 2 && cleanUrl[1] == ':'))) {
      final cleanPath = cleanUrl.startsWith('file://')
          ? Uri.parse(cleanUrl).toFilePath()
          : cleanUrl;
      final file = File(cleanPath);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallbackArtWidget(width, height),
        );
      }
    }
    if (cleanUrl.isEmpty) {
      return _fallbackArtWidget(width, height);
    }
    final effectiveUrl = cleanUrl.isEmpty ? _fallbackArt : cleanUrl;
    return Image.network(
      effectiveUrl,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _fallbackArtWidget(width, height),
    );
  }

  Widget _fallbackArtWidget(double width, double height) {
    return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(_palette.accent, _cardBg, .48)!,
              _cardBg,
              Color.lerp(_palette.accent, _bg, .85)!,
            ],
          ),
        ),
        child: FractionallySizedBox(
          widthFactor: .45,
          heightFactor: .45,
          child: FittedBox(
            child: Icon(
              PhosphorIconsRegular.vinylRecord,
              color: _textColor.withValues(alpha: .72),
            ),
          ),
        ),
      );
  }

  Duration? get _currentTrackDuration {
    final playerDur = _audio.duration;
    if (playerDur != null && playerDur > Duration.zero) {
      return playerDur;
    }
    if (_current != null && _current!.duration > 0) {
      return Duration(seconds: _current!.duration);
    }
    return playerDur;
  }

  Widget _progressBar({double minHeight = 3}) => StreamBuilder<Duration?>(
    stream: _audio.durationStream,
    initialData: _currentTrackDuration,
    builder: (_, durationSnapshot) {
      final duration = durationSnapshot.data ?? _currentTrackDuration;
      return StreamBuilder<Duration>(
        stream: _audio.positionStream,
        initialData: _audio.position,
        builder: (_, positionSnapshot) {
          final position = positionSnapshot.data ?? _audio.position;
          final total = duration?.inMilliseconds ?? 0;
          final value = total <= 0
              ? 0.0
              : (position.inMilliseconds / total).clamp(0.0, 1.0).toDouble();
          return LinearProgressIndicator(
            value: value,
            minHeight: minHeight,
            backgroundColor: Colors.transparent,
            valueColor: AlwaysStoppedAnimation(
              _style == PlayerStyle.linen && _isLight ? Colors.white : _palette.accent,
            ),
          );
        },
      );
    },
  );

  /* -------------------------------- LYRICS -------------------------------- */

  Widget _lyricsBody([ScrollController? controller]) {
    return _LyricsAutoScrollView(
      lyrics: _lyrics,
      parsedLyrics: _parsedLyrics,
      isLoading: _isLoadingLyrics,
      positionStream: _audio.positionStream,
      initialPosition: _audio.position,
      onSeek: _seek,
      controller: controller,
    );
  }

  String _time(Duration value) =>
      '${value.inMinutes}:${(value.inSeconds % 60).toString().padLeft(2, '0')}';

  /* --------------------------- UP NEXT QUEUE (YT MUSIC STYLE) ---------------- */

  List<Song> get _upcomingQueue {
    final list = <Song>[];
    if (_playbackHistoryIndex >= 0 &&
        _playbackHistoryIndex < _playbackHistory.length - 1) {
      list.addAll(_playbackHistory.sublist(_playbackHistoryIndex + 1));
    }
    if (_playbackMode == PlaybackMode.playlist) {
      if (_playlistQueue.isNotEmpty) {
        for (int i = 1; i < _playlistQueue.length; i++) {
          final idx = (_playlistQueueIndex + i) % _playlistQueue.length;
          list.add(_playlistQueue[idx]);
        }
      }
    } else {
      list.addAll(_suggestionQueue);
    }
    return list;
  }

  void _playFromQueue(int targetIdx) {
    if (_playbackHistoryIndex >= 0 &&
        _playbackHistoryIndex < _playbackHistory.length - 1) {
      final historyForwardCount =
          _playbackHistory.length - 1 - _playbackHistoryIndex;
      if (targetIdx < historyForwardCount) {
        _playbackHistoryIndex += (targetIdx + 1);
        _play(_playbackHistory[_playbackHistoryIndex],
            isHistoryNavigation: true);
        return;
      }
      targetIdx -= historyForwardCount;
    }

    if (_playbackMode == PlaybackMode.playlist) {
      if (_playlistQueue.isNotEmpty) {
        _playlistQueueIndex =
            (_playlistQueueIndex + 1 + targetIdx) % _playlistQueue.length;
        _play(_playlistQueue[_playlistQueueIndex]);
      }
    } else {
      if (targetIdx >= 0 && targetIdx < _suggestionQueue.length) {
        final songToPlay = _suggestionQueue[targetIdx];
        _suggestionQueue.removeRange(0, targetIdx + 1);
        _play(songToPlay);
        if (_suggestionQueue.isEmpty) {
          unawaited(_fetchSuggestions(songToPlay.id));
        }
      }
    }
  }

  void _toggleRepeatMode() {
    setState(() {
      switch (_repeatMode) {
        case PlaybackRepeatMode.off:
          _repeatMode = PlaybackRepeatMode.all;
          break;
        case PlaybackRepeatMode.all:
          _repeatMode = PlaybackRepeatMode.one;
          break;
        case PlaybackRepeatMode.one:
          _repeatMode = PlaybackRepeatMode.off;
          break;
      }
    });
    UserStorage.saveRepeatMode(_repeatMode.name);
  }

  void _toggleShuffle() {
    setState(() {
      _isShuffle = !_isShuffle;
      if (_isShuffle) {
        if (_playbackMode == PlaybackMode.playlist) {
          if (_unshuffledPlaylist.isEmpty && _playlistQueue.isNotEmpty) {
            _unshuffledPlaylist = List<Song>.from(_playlistQueue);
          }
          _shuffleQueue();
        } else {
          if (_suggestionQueue.length > 1) {
            _suggestionQueue.shuffle();
          }
        }
      } else {
        if (_playbackMode == PlaybackMode.playlist &&
            _unshuffledPlaylist.isNotEmpty) {
          final cur = _current;
          _playlistQueue = List<Song>.from(_unshuffledPlaylist);
          if (cur != null) {
            final idx = _playlistQueue.indexWhere((s) => s.id == cur.id);
            _playlistQueueIndex = idx >= 0 ? idx : 0;
          }
        }
      }
    });
    UserStorage.saveShuffle(_isShuffle);
  }

  void _shuffleQueue() {
    if (_playbackMode == PlaybackMode.playlist) {
      if (_playlistQueue.length > 2) {
        final currentSong = _playlistQueue[_playlistQueueIndex];
        final remaining = <Song>[];
        for (int i = 0; i < _playlistQueue.length; i++) {
          if (i != _playlistQueueIndex) remaining.add(_playlistQueue[i]);
        }
        remaining.shuffle();
        _playlistQueue = [currentSong, ...remaining];
        _playlistQueueIndex = 0;
        setState(() {});
      }
    } else {
      if (_suggestionQueue.length > 1) {
        _suggestionQueue.shuffle();
        setState(() {});
      }
    }
  }

  void _removeFromQueue(Song song) {
    setState(() {
      // 1. Remove from playlist queue (active playlist loop)
      final currentSong = (_playlistQueueIndex >= 0 && _playlistQueueIndex < _playlistQueue.length)
          ? _playlistQueue[_playlistQueueIndex]
          : null;
      _playlistQueue.removeWhere(
          (s) => s.id == song.id || (s.streamUrl != null && s.streamUrl == song.streamUrl));
      if (_playlistQueue.isEmpty) {
        _playlistQueueIndex = -1;
      } else if (currentSong != null) {
        final newIdx = _playlistQueue.indexWhere(
            (s) => s.id == currentSong.id || (s.streamUrl != null && s.streamUrl == currentSong.streamUrl));
        if (newIdx != -1) {
          _playlistQueueIndex = newIdx;
        } else {
          _playlistQueueIndex = _playlistQueueIndex.clamp(0, _playlistQueue.length - 1);
        }
      } else {
        _playlistQueueIndex = _playlistQueueIndex.clamp(0, _playlistQueue.length - 1);
      }

      // 2. Remove from suggestion queue (Up Next in suggestion mode)
      _suggestionQueue.removeWhere(
          (s) => s.id == song.id || (s.streamUrl != null && s.streamUrl == song.streamUrl));

      // 3. Remove from playback history forward queue (Up Next from history)
      _playbackHistory.removeWhere(
          (s) => s.id == song.id || (s.streamUrl != null && s.streamUrl == song.streamUrl));
      if (_playbackHistoryIndex >= _playbackHistory.length) {
        _playbackHistoryIndex = _playbackHistory.length - 1;
      }

      // 4. Invalidate prepared song and reset crossfade buffer if it was the removed track
      if (_preparedSong?.id == song.id ||
          (_preparedStreamUrl != null && _preparedStreamUrl == song.streamUrl)) {
        _preparedSong = null;
        _preparedStreamUrl = null;
        _audio.clearPrepared();
      }
    });
  }

  void _reorderQueueItem(int oldIndex, int newIndex) {
    if (oldIndex == newIndex) return;
    final currentUpcoming = List<Song>.from(_upcomingQueue);
    if (oldIndex < 0 || oldIndex >= currentUpcoming.length) return;
    if (newIndex < 0 || newIndex >= currentUpcoming.length) return;

    final movedSong = currentUpcoming.removeAt(oldIndex);
    currentUpcoming.insert(newIndex, movedSong);

    setState(() {
      _preparedSong = null;
      _preparedStreamUrl = null;

      if (_playbackHistoryIndex >= 0 &&
          _playbackHistoryIndex < _playbackHistory.length - 1) {
        _playbackHistory.removeRange(
          _playbackHistoryIndex + 1,
          _playbackHistory.length,
        );
      }

      if (_playbackMode == PlaybackMode.playlist) {
        if (_current != null) {
          _playlistQueue = [_current!, ...currentUpcoming];
          _playlistQueueIndex = 0;
        } else {
          _playlistQueue = currentUpcoming;
          _playlistQueueIndex = -1;
        }
      } else {
        _suggestionQueue = currentUpcoming;
      }
    });
  }

  void _onQueueDragUpdate(
    DragUpdateDetails details,
    double collapsedHeight,
    double maxHeight,
  ) {
    final travelDistance = maxHeight - collapsedHeight;
    if (travelDistance <= 0) return;
    final delta = details.primaryDelta ?? 0.0;
    _queueAnim.value =
        (_queueAnim.value - (delta / travelDistance)).clamp(0.0, 1.0);
  }

  void _onQueueDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    if (velocity < -120) {
      _queueAnim.animateTo(1.0, curve: Curves.easeOutCubic);
    } else if (velocity > 80) {
      _queueAnim.animateTo(0.0, curve: Curves.easeOutCubic);
    } else if (_queueAnim.value < 0.70) {
      _queueAnim.animateTo(0.0, curve: Curves.easeOutCubic);
    } else {
      _queueAnim.animateTo(1.0, curve: Curves.easeOutCubic);
    }
  }

  Widget _buildUpNextSheet({
    required Song track,
    required Color artworkColor,
    required double animVal,
    required double collapsedHeight,
    required double maxHeight,
    required double bottomPadding,
  }) {
    final queue = _upcomingQueue;
    final solidSheetBg = _sheetBg;
    final collapsedSheetBg = _isLight
        ? Colors.white.withValues(alpha: 0.62)
        : const Color(0xff141418).withValues(alpha: 0.52);
    final sheetBgColor =
        Color.lerp(collapsedSheetBg, solidSheetBg, animVal)!;

    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22 + 0.18 * animVal),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            decoration: BoxDecoration(
              color: sheetBgColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(22)),
              border: Border(
                top: BorderSide(
                  color: _isLight
                      ? Colors.black.withValues(alpha: 0.08 + 0.04 * animVal)
                      : Colors.white.withValues(alpha: 0.14 + 0.06 * animVal),
                  width: 1.0,
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildUpNextHeader(
                  queue: queue,
                  animVal: animVal,
                  collapsedHeight: collapsedHeight,
                  maxHeight: maxHeight,
                  bottomPadding: bottomPadding,
                ),
                Expanded(
                  child: animVal > 0.03
                      ? Opacity(
                          opacity: ((animVal - 0.03) / 0.20).clamp(0.0, 1.0),
                          child: NotificationListener<ScrollNotification>(
                            onNotification: (notification) {
                              if (notification is OverscrollNotification) {
                                if (notification.overscroll < -12) {
                                  _queueAnim.animateTo(
                                    0.0,
                                    curve: Curves.easeOutCubic,
                                  );
                                  return true;
                                }
                              } else if (notification
                                  is ScrollUpdateNotification) {
                                if (notification.metrics.pixels <= 0 &&
                                    (notification.scrollDelta ?? 0) < -12) {
                                  _queueAnim.animateTo(
                                    0.0,
                                    curve: Curves.easeOutCubic,
                                  );
                                  return true;
                                }
                              } else if (notification
                                  is ScrollEndNotification) {
                                final v = notification
                                        .dragDetails?.primaryVelocity ??
                                    0.0;
                                if (notification.metrics.pixels <= 5 &&
                                    (v > 100 ||
                                        notification.metrics.pixels < -10)) {
                                  _queueAnim.animateTo(
                                    0.0,
                                    curve: Curves.easeOutCubic,
                                  );
                                  return true;
                                }
                              }
                              return false;
                            },
                            child: _buildQueueList(track, queue),
                          ),
                        )
                      : GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _queueAnim.animateTo(
                            1.0,
                            curve: Curves.easeOutCubic,
                          ),
                          onVerticalDragUpdate: (details) =>
                              _onQueueDragUpdate(
                            details,
                            collapsedHeight,
                            maxHeight,
                          ),
                          onVerticalDragEnd: _onQueueDragEnd,
                          child: const SizedBox.expand(),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUpNextHeader({
    required List<Song> queue,
    required double animVal,
    required double collapsedHeight,
    required double maxHeight,
    required double bottomPadding,
  }) {
    final bottomInset = bottomPadding * (1.0 - animVal).clamp(0.0, 1.0);
    final activeColor = _palette.accent;
    final shuffleActive = _isShuffle;
    final repeatActive = _repeatMode != PlaybackRepeatMode.off;

    final IconData repeatIcon = switch (_repeatMode) {
      PlaybackRepeatMode.off => PhosphorIconsRegular.repeat,
      PlaybackRepeatMode.all => PhosphorIconsRegular.repeat,
      PlaybackRepeatMode.one => PhosphorIconsRegular.repeatOnce,
    };

    final String repeatTooltip = switch (_repeatMode) {
      PlaybackRepeatMode.off => 'Repeat: Off',
      PlaybackRepeatMode.all => 'Repeat: All',
      PlaybackRepeatMode.one => 'Repeat: One',
    };

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_queueAnim.value < 0.5) {
          _queueAnim.animateTo(1.0, curve: Curves.easeOutCubic);
        } else {
          _queueAnim.animateTo(0.0, curve: Curves.easeOutCubic);
        }
      },
      onVerticalDragUpdate: (details) =>
          _onQueueDragUpdate(details, collapsedHeight, maxHeight),
      onVerticalDragEnd: _onQueueDragEnd,
      child: Container(
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 7),
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: _isLight
                      ? Colors.black.withValues(alpha: 0.20 + 0.10 * animVal)
                      : Colors.white.withValues(alpha: 0.24 + 0.10 * animVal),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 5),
            SizedBox(
              height: 36,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Collapsed header row
                  Opacity(
                    opacity: (1.0 - animVal * 2.5).clamp(0.0, 1.0),
                    child: IgnorePointer(
                      ignoring: animVal > 0.15,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Icon(
                              PhosphorIconsRegular.playlist,
                              size: 17,
                              color: _textColor,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'UP NEXT',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: _textColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: _isLight
                                    ? Colors.black.withValues(alpha: 0.08)
                                    : Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${queue.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _textColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            if (queue.isNotEmpty)
                              Expanded(
                                child: Text(
                                  'Next: ${queue.first.title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: _subtextColor,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              )
                            else
                              const Spacer(),
                            const SizedBox(width: 6),
                            Icon(
                              PhosphorIconsRegular.caretUp,
                              size: 16,
                              color: _subtextColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Expanded header row
                  Opacity(
                    opacity: ((animVal - 0.15) * 2.5).clamp(0.0, 1.0),
                    child: IgnorePointer(
                      ignoring: animVal < 0.15,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
                        child: Row(
                          children: [
                            Icon(
                              PhosphorIconsRegular.playlist,
                              size: 20,
                              color: _textColor,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Up Next',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: _textColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _isLight
                                    ? Colors.black.withValues(alpha: 0.06)
                                    : Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${queue.length} ${queue.length == 1 ? 'song' : 'songs'}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: _textColor,
                              ),
                            ),
                          ),
                          const Spacer(),
                          // Shuffle button
                          IconButton(
                            onPressed: _toggleShuffle,
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            splashRadius: 18,
                            icon: Icon(
                              PhosphorIconsRegular.shuffle,
                              size: 19,
                              color: shuffleActive
                                  ? activeColor
                                  : _subtextColor,
                            ),
                            tooltip: shuffleActive
                                ? 'Shuffle: On'
                                : 'Shuffle: Off',
                          ),
                          const SizedBox(width: 4),
                          // Repeat button (Repeat One / Repeat All / Off)
                          IconButton(
                            onPressed: _toggleRepeatMode,
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            splashRadius: 18,
                            icon: Icon(
                              repeatIcon,
                              size: 19,
                              color: repeatActive
                                  ? activeColor
                                  : _subtextColor,
                            ),
                            tooltip: repeatTooltip,
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: () => _queueAnim.animateTo(
                              0.0,
                              curve: Curves.easeOutCubic,
                            ),
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            splashRadius: 18,
                            icon: Icon(
                              PhosphorIconsRegular.caretDown,
                              size: 20,
                              color: _textColor,
                            ),
                            tooltip: 'Collapse',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              ),
            ),
            if (animVal > 0.05)
              Opacity(
                opacity: animVal.clamp(0.0, 1.0),
                child: Divider(color: _borderColor, height: 1),
              ),
            if (bottomInset > 0) SizedBox(height: bottomInset),
          ],
        ),
      ),
    );
  }

  Widget _buildQueueNowPlayingCard(Song currentSong) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            'NOW PLAYING',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              color: _subtextColor,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: _isLight
                ? const Color(0xff0f172a).withValues(alpha: 0.05)
                : Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _isLight
                  ? const Color(0x18000000)
                  : Colors.white.withValues(alpha: 0.15),
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _art(currentSong.artwork, width: 44, height: 44),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      currentSong.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      currentSong.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: _subtextColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                PhosphorIconsRegular.waveform,
                size: 20,
                color: _isLight ? const Color(0xff0f172a) : Colors.white,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQueueList(Song currentSong, List<Song> queue) {
    if (queue.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          math.max(MediaQuery.paddingOf(context).bottom, 16.0) + 12.0,
        ),
        children: [
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) > 100) {
                _queueAnim.animateTo(0.0, curve: Curves.easeOutCubic);
              }
            },
            child: _buildQueueNowPlayingCard(currentSong),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'UP NEXT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: _subtextColor,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    PhosphorIconsRegular.musicNotes,
                    size: 36,
                    color: _subtextColor.withValues(alpha: 0.6),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No more tracks in queue',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: _textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Suggestions will be added automatically as playback continues.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _subtextColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ReorderableListView.builder(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        math.max(MediaQuery.paddingOf(context).bottom, 16.0) + 16.0,
      ),
      header: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 100) {
            _queueAnim.animateTo(0.0, curve: Curves.easeOutCubic);
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildQueueNowPlayingCard(currentSong),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'UP NEXT',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: _subtextColor,
                    ),
                  ),
                  Text(
                    'Hold or drag to reorder',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _subtextColor.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      itemCount: queue.length,
      buildDefaultDragHandles: false,
      proxyDecorator: (child, index, animation) {
        return AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final t = Curves.easeInOut.transform(animation.value);
            return Material(
              elevation: 10.0 * t,
              color: _isLight
                  ? Colors.white
                  : const Color(0xff22222a),
              shadowColor: Colors.black.withValues(alpha: 0.5 * t),
              borderRadius: BorderRadius.circular(12),
              child: child,
            );
          },
        );
      },
      itemBuilder: (context, i) {
        final song = queue[i];
        return ReorderableDelayedDragStartListener(
          key: ValueKey('queue_song_${song.id}_${identityHashCode(song)}'),
          index: i,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildQueueItem(song, i),
              if (i < queue.length - 1)
                Divider(
                  color: _borderColor,
                  height: 1,
                  indent: 56,
                ),
            ],
          ),
        );
      },
      onReorderItem: _reorderQueueItem,
    );
  }

  Widget _buildQueueItem(Song song, int index) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _playFromQueue(index),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              child: Text(
                '${index + 1}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _subtextColor,
                ),
              ),
            ),
            const SizedBox(width: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _art(song.artwork, width: 44, height: 44),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: _textColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    song.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: _subtextColor,
                    ),
                  ),
                ],
              ),
            ),
            if (song.duration > 0)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  _time(Duration(seconds: song.duration)),
                  style: TextStyle(
                    fontSize: 12,
                    color: _subtextColor,
                  ),
                ),
              ),
            IconButton(
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              splashRadius: 16,
              icon: Icon(
                PhosphorIconsRegular.x,
                size: 16,
                color: _subtextColor.withValues(alpha: 0.6),
              ),
              onPressed: () => _removeFromQueue(song),
              tooltip: 'Remove from queue',
            ),
            const SizedBox(width: 4),
            ReorderableDragStartListener(
              index: index,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Icon(
                  PhosphorIconsRegular.dotsSixVertical,
                  size: 20,
                  color: _subtextColor.withValues(alpha: 0.75),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /* -------------------------- LIKED SONGS & SETTINGS ----------------------- */

  Future<void> _loadLikedSongs() async {
    try {
      final rawList = await UserStorage.getLikedSongsRaw();
      final loaded = <String, Song>{};
      for (final item in rawList) {
        final song = Song.fromJson(item);
        loaded[song.id] = song;
      }
      if (mounted) {
        setState(() => _likedSongs = loaded);
      }
    } catch (_) {}
  }

  Future<void> _loadHistory() async {
    try {
      final rawList = await UserStorage.getHistorySongsRaw();
      final loaded = rawList
          .map((item) => Song.fromJson(item))
          .take(AppConstants.historyLimit)
          .toList();
      if (mounted) {
        setState(() => _history = loaded);
      }
    } catch (_) {}
  }

  Future<void> _loadEqualizer() async {
    final en = await UserStorage.getEqualizerEnabled();
    final p = await UserStorage.getEqualizerPreset();
    final b = await UserStorage.getEqualizerBands();
    final bb = await UserStorage.getEqualizerBassBoost();
    if (mounted) {
      setState(() {
        _eqEnabled = en;
        _eqPreset = p;
        _eqBands = b;
        _eqBassBoost = bb;
      });
    }
    await _audio.setEqualizerEnabled(en);
    await _audio.setAllEqualizerBands(b);
    await _audio.setBassBoost(bb);
  }

  void _openEqualizerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _EqualizerBottomSheet(
        audio: _audio,
        initialEnabled: _eqEnabled,
        initialPreset: _eqPreset,
        initialBands: List<double>.from(_eqBands),
        initialBassBoost: _eqBassBoost,
        onChanged: (enabled, preset, bands, bassBoost) {
          setState(() {
            _eqEnabled = enabled;
            _eqPreset = preset;
            _eqBands = List<double>.from(bands);
            _eqBassBoost = bassBoost;
          });
        },
      ),
    );
  }

  void _onSongMeaningfullyPlayed(Song song) {
    // 1. Update persistent Recently Played UI list (unique, updated to top, max 10)
    _history.removeWhere((item) => item.id == song.id);
    _history.insert(0, song);
    if (_history.length > AppConstants.historyLimit) {
      _history = _history.take(AppConstants.historyLimit).toList();
    }
    unawaited(UserStorage.saveHistorySongsRaw(
      _history.map((s) => s.toJson()).toList(),
    ));

    // 2. Update session playback history sequence (preserves repetitions)
    if (!_isNavigatingHistory) {
      _playbackHistory.add(song);
      _playbackHistoryIndex = _playbackHistory.length - 1;
    }
  }

  Future<void> _clearHistory() async {
    setState(() {
      _history = [];
      _playbackHistory.clear();
      _playbackHistoryIndex = -1;
    });
    await UserStorage.saveHistorySongsRaw([]);
  }

  Future<void> _toggleLike(Song song) async {
    if (!widget.hasInternet) {
      _message('Connect to the internet to update Liked Songs.');
      return;
    }
    final currentlyLiked = _likedSongs.containsKey(song.id);
    final updated = Map<String, Song>.from(_likedSongs);
    if (currentlyLiked) {
      updated.remove(song.id);
      _removeFromQueue(song);
    } else {
      updated[song.id] = song;
    }
    setState(() => _likedSongs = updated);

    final rawList = updated.values.map((s) => s.toJson()).toList();
    await UserStorage.saveLikedSongsRaw(rawList);
  }

  Future<void> _openUserMenu() async {
    final offline = !widget.hasInternet;
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _sheetBg,
      builder: (ctx) {
        Widget item(
          String key,
          String title,
          IconData icon,
          Color tint, {
          int? count,
          bool locked = false,
        }) => ListTile(
          leading: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: (locked ? _subtextColor : tint).withValues(alpha: .13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              color: locked ? _subtextColor : tint,
              size: 22,
            ),
          ),
          title: _line(
            title,
            heading: true,
            size: 16,
            color: locked ? _subtextColor : null,
          ),
          subtitle: locked
              ? _line('Requires internet', size: 11.5, color: _subtextColor)
              : null,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (locked)
                Icon(
                  PhosphorIconsRegular.wifiSlash,
                  color: _subtextColor,
                  size: 16,
                )
              else if (count != null)
                _line('$count', color: _subtextColor),
              const SizedBox(width: 10),
              Icon(
                PhosphorIconsRegular.caretRight,
                color: _subtextColor,
                size: 16,
              ),
            ],
          ),
          onTap: () => Navigator.pop(ctx, key),
        );
        return _MenuSheet(title: 'Your library', children: [
          item(
            'playlists',
            'My Playlists',
            PhosphorIconsFill.playlist,
            _isLight ? const Color(0xff7742bd) : const Color(0xffc09aff),
            count: _personalPlaylists.length,
            locked: offline,
          ),
          item(
            'liked',
            'Liked Songs',
            PhosphorIconsFill.heart,
            _isLight ? const Color(0xffc32855) : const Color(0xffff7996),
            count: _likedSongs.length,
            locked: offline,
          ),
          item(
            'offline',
            'Offline Songs',
            PhosphorIconsFill.folderSimple,
            _isLight ? const Color(0xff007156) : const Color(0xff72d8b3),
            count: _offlineSongs.length,
          ),
          Divider(height: 24, indent: 14, endIndent: 14, color: _borderColor),
          item(
            'equalizer',
            'Equalizer',
            PhosphorIconsRegular.slidersHorizontal,
            _textColor,
          ),
          item(
            'settings',
            'Settings',
            PhosphorIconsRegular.gearSix,
            _textColor,
          ),
        ]);
      },
    );
    if (!mounted) return;
    switch (choice) {
      case 'playlists': _myPlaylists();
      case 'settings': _openSettings();
      case 'equalizer': _openEqualizerSheet();
      case 'liked': _navigate(_Destination.likes);
      case 'offline': _navigate(_Destination.offline);
    }
  }

  Duration? get _sleepTimerRemaining {
    if (_sleepTimerEndTime == null) return null;
    final diff = _sleepTimerEndTime!.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  void _setSleepTimer(Duration duration) {
    _sleepTimer?.cancel();
    if (duration <= Duration.zero) {
      setState(() {
        _sleepTimer = null;
        _sleepTimerEndTime = null;
      });
      return;
    }
    setState(() {
      _sleepTimerEndTime = DateTime.now().add(duration);
    });
    _sleepTimer = Timer(duration, () async {
      await _audio.pause();
      if (mounted) {
        setState(() {
          _sleepTimer = null;
          _sleepTimerEndTime = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(
                  PhosphorIconsRegular.moonStars,
                  color: Colors.white,
                  size: 20,
                ),
                SizedBox(width: 10),
                Text(
                  'Sleep timer reached. Music paused.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            backgroundColor: const Color(0xee1c1c22),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    });
  }

  void _cancelSleepTimer() {
    _sleepTimer?.cancel();
    setState(() {
      _sleepTimer = null;
      _sleepTimerEndTime = null;
    });
  }

  void _openSettings() {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _SettingsBottomSheet(
        userProfile: _userProfile,
        currentQuality: _songQuality,
        currentLanguage: _musicLanguage,
        getSleepTimerRemaining: () => _sleepTimerRemaining,
        onSaveProfile: (name, age) async {
          final updated = (_userProfile ?? UserProfile(name: name, age: age))
              .copyWith(name: name, age: age, language: _musicLanguage);
          await UserStorage.saveProfile(
            name: name,
            age: age,
            language: _musicLanguage,
          );
          if (mounted) {
            setState(() => _userProfile = updated);
          }
        },
        onSetSleepTimer: (duration) {
          _setSleepTimer(duration);
        },
        onCancelSleepTimer: () {
          _cancelSleepTimer();
        },
        onQualityChanged: _changeQuality,
        onLanguageChanged: (lang) async {
          if (mounted) {
            setState(() => _musicLanguage = lang);
          }
          await AuthService.instance.updateLanguage(lang);
          if (_userProfile != null) {
            _userProfile = _userProfile!.copyWith(language: lang);
          }
        },
        onSignOut: widget.onSignOut,
      ),
    );
  }

  void _playNext(Song song) {
    if (!widget.hasInternet && !song.isLocalAudio) {
      _message('Connect to the internet to queue online songs.');
      return;
    }
    if (_current == null) {
      _playSongForSuggestionMode(song);
      return;
    }

    setState(() {
      // 1. Remove song if already present in upcoming queue
      _playlistQueue.removeWhere((s) => s.id == song.id && s != _current);
      _suggestionQueue.removeWhere((s) => s.id == song.id);

      // 2. Clear forward history branch so upcoming queue reflects new top
      if (_playbackHistoryIndex >= 0 &&
          _playbackHistoryIndex < _playbackHistory.length - 1) {
        _playbackHistory.removeRange(
          _playbackHistoryIndex + 1,
          _playbackHistory.length,
        );
      }

      // 3. Insert at top of queue
      if (_playbackMode == PlaybackMode.playlist) {
        final insertIdx = (_playlistQueueIndex + 1).clamp(0, _playlistQueue.length);
        _playlistQueue.insert(insertIdx, song);
      } else {
        _suggestionQueue.insert(0, song);
      }

      // 4. Invalidate pre-buffered crossfade song
      _preparedSong = null;
      _preparedStreamUrl = null;
      _audio.clearPrepared();
    });

    if (mounted) {
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Playing next: ${song.title}'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _addToQueue(Song song) {
    if (!widget.hasInternet && !song.isLocalAudio) {
      _message('Connect to the internet to queue online songs.');
      return;
    }
    if (_current == null) {
      _playSongForSuggestionMode(song);
      return;
    }

    setState(() {
      // Remove duplicate if already present in upcoming queues
      _playlistQueue.removeWhere((s) => s.id == song.id && s != _current);
      _suggestionQueue.removeWhere((s) => s.id == song.id);

      // Add to last of queue
      if (_playbackMode == PlaybackMode.playlist) {
        _playlistQueue.add(song);
      } else {
        _suggestionQueue.add(song);
      }
    });

    if (mounted) {
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Added to queue: ${song.title}'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _removePlaylistTrack(Playlist playlist, Song song) {
    final remaining = playlist.songs.where((s) => s.id != song.id).toList();
    if (playlist.isPersonal) {
      _savePersonal(playlist.withTracks(remaining));
    } else {
      setState(() => _openedPlaylist = playlist.copyWith(songs: remaining));
      _removeFromQueue(song);
    }
  }

  Future<void> _loadOfflineSongs() async {
    try {
      final rawList = await UserStorage.getOfflineSongsRaw();
      final loaded = <Song>[];
      for (final item in rawList) {
        final song = Song.fromJson(item);
        final stream = song.streamUrl;
        if (stream != null && stream.isNotEmpty) {
          final lower = stream.toLowerCase();
          // Exclude any WhatsApp voice notes or files
          if (lower.contains('whatsapp') ||
              lower.contains('com.whatsapp') ||
              lower.endsWith('.opus')) {
            continue;
          }
          final clean = stream.startsWith('file://') ? Uri.parse(stream).toFilePath() : stream;
          final file = File(clean);
          if (await file.exists()) {
            loaded.add(song);
          }
        }
      }
      if (mounted) {
        setState(() => _offlineSongs = loaded);
      }
      // If any WhatsApp audio was purged, save the cleaned list back to storage
      if (loaded.length != rawList.length) {
        unawaited(UserStorage.saveOfflineSongsRaw(loaded.map((s) => s.toJson()).toList()));
      }
    } catch (_) {}
  }

  Future<void> _saveOfflineSongs() async {
    try {
      final list = _offlineSongs.map((s) => s.toJson()).toList();
      await UserStorage.saveOfflineSongsRaw(list);
    } catch (_) {}
  }

  Song _fileToSong(File file) {
    final fileName = file.uri.pathSegments.isNotEmpty ? file.uri.pathSegments.last : 'Unknown Audio';
    String cleanTitle = fileName;
    final dotIndex = cleanTitle.lastIndexOf('.');
    if (dotIndex > 0) {
      cleanTitle = cleanTitle.substring(0, dotIndex);
    }
    String artist = 'Device Audio';
    String title = cleanTitle;
    if (cleanTitle.contains(' - ')) {
      final parts = cleanTitle.split(' - ');
      if (parts.length >= 2) {
        artist = parts[0].trim();
        title = parts.sublist(1).join(' - ').trim();
      }
    } else if (cleanTitle.contains('-')) {
      final parts = cleanTitle.split('-');
      if (parts.length >= 2) {
        artist = parts[0].trim();
        title = parts.sublist(1).join('-').trim();
      }
    }
    return Song(
      id: 'offline_${file.path}',
      title: title.isEmpty ? 'Unknown Track' : title,
      artist: artist.isEmpty ? 'Device Audio' : artist,
      album: 'Device Storage',
      artwork: '',
      streamUrl: file.path,
    );
  }

  Future<void> _scanDeviceForAudio({bool showFeedback = true}) async {
    if (_isScanningOffline) return;
    setState(() => _isScanningOffline = true);

    int newlyFound = 0;
    try {
      final currentPaths = _offlineSongs
          .map((s) => s.streamUrl)
          .whereType<String>()
          .toSet();
      final added = <Song>[];

      // 1. High-speed native Android MediaStore query (runs on native background worker thread)
      if (Platform.isAndroid) {
        try {
          const channel = MethodChannel('com.example.song_player_mobile/offline_audio');
          await channel.invokeMethod<bool>('requestStoragePermission');
          final mediaFiles = await channel.invokeListMethod<Map>('getAudioFiles');
          if (mediaFiles != null) {
            for (final item in mediaFiles) {
              final path = item['path']?.toString();
              if (path != null && path.isNotEmpty) {
                final lower = path.toLowerCase();
                if (lower.contains('whatsapp') ||
                    lower.contains('com.whatsapp') ||
                    lower.endsWith('.opus')) {
                  continue;
                }
                if (!currentPaths.contains(path)) {
                  currentPaths.add(path);
                  final title = item['title']?.toString() ?? '';
                  final artist = item['artist']?.toString() ?? 'Device Audio';
                  final album = item['album']?.toString() ?? 'Device Storage';
                  final duration = (item['duration'] as num?)?.toInt() ?? 0;

                  added.add(
                    Song(
                      id: 'offline_$path',
                      title: title.isNotEmpty ? title : 'Audio Track',
                      artist: (artist.isNotEmpty && artist != '<unknown>') ? artist : 'Device Audio',
                      album: (album.isNotEmpty && album != '<unknown>') ? album : 'Device Storage',
                      duration: duration,
                      artwork: '',
                      streamUrl: path,
                    ),
                  );
                  newlyFound++;
                }
              }
            }
          }
        } catch (_) {}
      }

      // 2. Off-main-thread supplemental background scan of user music directories
      // Executed inside a dedicated background Isolate (zero UI thread freezing)
      try {
        final backgroundPaths = await compute(
          _scanMusicDirectoriesInBackground,
          currentPaths.toList(),
        );

        for (final path in backgroundPaths) {
          if (!currentPaths.contains(path)) {
            currentPaths.add(path);
            final file = File(path);
            added.add(_fileToSong(file));
            newlyFound++;
          }
        }
      } catch (_) {}

      if (added.isNotEmpty && mounted) {
        setState(() {
          _offlineSongs.addAll(added);
        });
        await _saveOfflineSongs();
      }
    } catch (_) {} finally {
      if (mounted) {
        setState(() => _isScanningOffline = false);
        if (showFeedback) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                newlyFound > 0
                    ? 'Found $newlyFound new device audio ${newlyFound == 1 ? 'track' : 'tracks'}.'
                    : (_offlineSongs.isEmpty
                        ? 'No audio files found. Try using "Import Files".'
                        : 'Device scan complete. ${_offlineSongs.length} total tracks available.'),
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    }
  }

  Future<void> _importOfflineSongs() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.audio,
      );
      if (files.isEmpty) return;

      int addedCount = 0;
      final currentPaths = _offlineSongs.map((s) => s.streamUrl).whereType<String>().toSet();
      final added = <Song>[];

      for (final file in files) {
        final path = file.path;
        if (path != null && path.isNotEmpty) {
          final lower = path.toLowerCase();
          if (lower.contains('whatsapp') ||
              lower.contains('com.whatsapp') ||
              lower.endsWith('.opus')) {
            continue;
          }
          if (!currentPaths.contains(path)) {
            final f = File(path);
            if (f.existsSync()) {
              currentPaths.add(path);
              added.add(_fileToSong(f));
              addedCount++;
            }
          }
        }
      }

      if (!mounted) return;

      if (added.isNotEmpty) {
        setState(() {
          _offlineSongs.addAll(added);
        });
        await _saveOfflineSongs();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Imported $addedCount audio ${addedCount == 1 ? 'track' : 'tracks'} to Offline Songs.'),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Selected audio tracks are already in Offline Songs or excluded.'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to import audio: $e'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _removeOfflineSong(Song song) {
    setState(() {
      _offlineSongs.removeWhere(
          (s) => s.id == song.id || (s.streamUrl != null && s.streamUrl == song.streamUrl));
      _removeFromQueue(song);
    });
    _saveOfflineSongs();
  }

  Future<void> _showStoragePermissionDialog() async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _sheetBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        actionsOverflowButtonSpacing: 8,
        title: Row(
          children: [
            const Icon(PhosphorIconsRegular.shieldCheck, color: Color(0xff3B82F6), size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Storage Permission Required',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  color: _textColor,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Android requires "All files access" to delete or rename audio files directly on your device storage. Tap "Open Settings" and toggle "Allow access to manage all files" for Sonix Music.',
          style: TextStyle(fontSize: 13.5, color: _textColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: _subtextColor, fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              if (Platform.isAndroid) {
                const channel = MethodChannel('com.example.song_player_mobile/offline_audio');
                await channel.invokeMethod('requestAllFilesAccess');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff3B82F6),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Open Settings', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteOfflineSongFromStorage(Song song) async {
    final path = song.streamUrl;
    if (path == null || path.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cannot locate song file on storage.')),
        );
      }
      return;
    }

    bool fileDeleted = false;

    // 1. Try Android native platform channel if on Android
    if (Platform.isAndroid) {
      try {
        const channel = MethodChannel('com.example.song_player_mobile/offline_audio');
        final res = await channel.invokeMethod<bool>('deleteAudioFile', {'path': path});
        fileDeleted = res ?? false;
      } on PlatformException catch (e) {
        if (e.code == 'ALL_FILES_ACCESS_REQUIRED') {
          if (mounted) {
            await _showStoragePermissionDialog();
          }
          return;
        }
      } catch (_) {}
    }

    // 2. Direct Dart File.delete fallback
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
        fileDeleted = true;
      }
    } catch (_) {}

    // Verify if file is gone
    try {
      final f = File(path);
      if (!await f.exists()) {
        fileDeleted = true;
      }
    } catch (_) {}

    if (!fileDeleted) {
      if (mounted) {
        if (Platform.isAndroid) {
          await _showStoragePermissionDialog();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not delete file from device storage. Please check storage permissions.'),
            ),
          );
        }
      }
      return;
    }

    // If currently playing, skip to next song or stop
    if (_current != null && (_current!.id == song.id || _current!.streamUrl == path)) {
      if (_playlistQueue.length > 1) {
        _next();
      } else {
        await _audio.stop();
        if (mounted) {
          _playerProgress.value = 0;
          setState(() {
            _fullScreen = false;
            _current = null;
          });
        }
      }
    }

    // Remove from in-memory offline songs and queue
    _removeOfflineSong(song);
    _replacePersonalTrack(song, null);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Deleted "${song.title}" from device storage.'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _renameOfflineSongOnStorage(Song song, String newTitle) async {
    final cleanTitle = newTitle.trim();
    if (cleanTitle.isEmpty) return;

    final oldPath = song.streamUrl;
    if (oldPath == null || oldPath.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cannot locate song file on storage.')),
        );
      }
      return;
    }

    final oldFile = File(oldPath);
    if (!await oldFile.exists()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Original song file not found on storage.')),
        );
      }
      return;
    }

    String? newPath;

    // 1. Try Android native platform channel
    if (Platform.isAndroid) {
      try {
        const channel = MethodChannel('com.example.song_player_mobile/offline_audio');
        newPath = await channel.invokeMethod<String>('renameAudioFile', {
          'path': oldPath,
          'newName': cleanTitle,
        });
      } on PlatformException catch (e) {
        if (e.code == 'ALL_FILES_ACCESS_REQUIRED') {
          if (mounted) {
            await _showStoragePermissionDialog();
          }
          return;
        }
      } catch (_) {}
    }

    // 2. Direct Dart File rename fallback
    if (newPath == null || newPath.isEmpty) {
      try {
        final parentDir = oldFile.parent.path;
        final oldFileName = oldFile.uri.pathSegments.last;
        final dotIdx = oldFileName.lastIndexOf('.');
        final ext = dotIdx != -1 ? oldFileName.substring(dotIdx) : '';
        final candidatePath = '$parentDir/$cleanTitle$ext';

        if (candidatePath != oldPath) {
          final candidateFile = File(candidatePath);
          if (await candidateFile.exists()) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('A file with that name already exists in this folder.')),
              );
            }
            return;
          }
          final renamed = await oldFile.rename(candidatePath);
          newPath = renamed.path;
        } else {
          newPath = oldPath;
        }
      } catch (e) {
        if (mounted) {
          if (Platform.isAndroid) {
            await _showStoragePermissionDialog();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Failed to rename file: $e')),
            );
          }
        }
        return;
      }
    }

    if (newPath.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to rename file on storage.')),
        );
      }
      return;
    }

    final updatedSong = Song(
      id: 'offline_$newPath',
      title: cleanTitle,
      artist: song.artist,
      album: song.album,
      artwork: song.artwork,
      duration: song.duration,
      streamUrl: newPath,
      downloadUrls: song.downloadUrls,
    );

    setState(() {
      final offIdx = _offlineSongs.indexWhere(
        (s) => s.id == song.id || (s.streamUrl != null && s.streamUrl == oldPath),
      );
      if (offIdx != -1) {
        _offlineSongs[offIdx] = updatedSong;
      }

      final qIdx = _playlistQueue.indexWhere(
        (s) => s.id == song.id || (s.streamUrl != null && s.streamUrl == oldPath),
      );
      if (qIdx != -1) {
        _playlistQueue[qIdx] = updatedSong;
      }

      if (_current != null && (_current!.id == song.id || _current!.streamUrl == oldPath)) {
        _current = updatedSong;
      }
    });

    _replacePersonalTrack(song, updatedSong);
    await _saveOfflineSongs();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Renamed file to "$cleanTitle"'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showRenameSongDialog(Song song) {
    final textCtrl = TextEditingController(text: song.title);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _sheetBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        actionsOverflowButtonSpacing: 8,
        title: Text(
          'Rename Audio File',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: _textColor,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Changes the file name directly on your device storage:',
              style: TextStyle(fontSize: 12, color: _subtextColor),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textCtrl,
              autofocus: true,
              style: TextStyle(color: _textColor),
              decoration: InputDecoration(
                hintText: 'Enter new song title',
                hintStyle: TextStyle(color: _subtextColor),
                filled: true,
                fillColor: _isLight
                    ? const Color(0xfff1f5f9)
                    : Colors.white.withValues(alpha: .06),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xff3B82F6), width: 1.5),
                ),
                suffixText: song.streamUrl != null && song.streamUrl!.contains('.')
                    ? '.${song.streamUrl!.split('.').last}'
                    : null,
                suffixStyle: TextStyle(
                  color: _subtextColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: TextStyle(color: _subtextColor, fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              final newName = textCtrl.text.trim();
              if (newName.isNotEmpty) {
                Navigator.pop(ctx);
                _renameOfflineSongOnStorage(song, newName);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff3B82F6),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Rename', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showDeleteFromStorageDialog(Song song) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _sheetBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        actionsOverflowButtonSpacing: 8,
        title: Row(
          children: [
            const Icon(PhosphorIconsRegular.warning, color: Colors.redAccent, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Delete from Storage',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: _textColor,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to permanently delete "${song.title}" from your device storage?',
              style: TextStyle(fontSize: 13.5, color: _textColor),
            ),
            const SizedBox(height: 8),
            const Text(
              'This will erase the audio file from your device and cannot be undone.',
              style: TextStyle(fontSize: 12, color: Colors.redAccent),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: TextStyle(color: _subtextColor, fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteOfflineSongFromStorage(song);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Delete Permanently', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

}

/* --------------------------- AUTO-SCROLL LYRICS -------------------------- */

class _LyricsAutoScrollView extends StatefulWidget {
  const _LyricsAutoScrollView({
    required this.lyrics,
    required this.parsedLyrics,
    this.isLoading = false,
    required this.positionStream,
    this.initialPosition,
    required this.onSeek,
    this.controller,
  });

  final Map<String, dynamic>? lyrics;
  final List<LyricLine> parsedLyrics;
  final bool isLoading;
  final Stream<Duration> positionStream;
  final Duration? initialPosition;
  final ValueChanged<double> onSeek;
  final ScrollController? controller;

  @override
  State<_LyricsAutoScrollView> createState() => _LyricsAutoScrollViewState();
}

class _LyricsAutoScrollViewState extends State<_LyricsAutoScrollView> {
  late final ScrollController _internalController;
  final Map<int, GlobalKey> _itemKeys = {};
  int _lastActiveIndex = -1;
  bool _userInteracting = false;
  bool _hasInitialScrolled = false;
  Timer? _userResumeTimer;

  ScrollController get _effectiveController =>
      widget.controller ?? _internalController;

  GlobalKey _getKey(int index) =>
      _itemKeys.putIfAbsent(index, () => GlobalKey());

  @override
  void initState() {
    super.initState();
    _internalController = ScrollController();
    _computeInitialActiveIndex();
  }

  void _computeInitialActiveIndex() {
    final pos = widget.initialPosition;
    if (pos == null || widget.parsedLyrics.isEmpty) return;
    final time = pos.inMilliseconds;
    var active = -1;
    for (var i = 0; i < widget.parsedLyrics.length; i++) {
      if (time >= widget.parsedLyrics[i].time * 1000) {
        active = i;
      }
    }
    if (active >= 0) {
      _lastActiveIndex = active;
    }
  }

  @override
  void didUpdateWidget(covariant _LyricsAutoScrollView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.parsedLyrics != oldWidget.parsedLyrics ||
        (oldWidget.isLoading && !widget.isLoading)) {
      _lastActiveIndex = -1;
      _userInteracting = false;
      _hasInitialScrolled = false;
      _userResumeTimer?.cancel();
      _itemKeys.clear();
      _computeInitialActiveIndex();
    }
  }

  @override
  void dispose() {
    _userResumeTimer?.cancel();
    _internalController.dispose();
    super.dispose();
  }

  void _scrollToIndex(
    int index, {
    Duration duration = const Duration(milliseconds: 350),
    Curve curve = Curves.easeOutCubic,
  }) {
    if (index < 0 || index >= widget.parsedLyrics.length) return;
    if (!mounted || !_effectiveController.hasClients) return;

    final key = _getKey(index);
    final itemContext = key.currentContext;

    if (itemContext != null && itemContext.mounted) {
      Scrollable.ensureVisible(
        itemContext,
        alignment: 0.5,
        duration: duration,
        curve: curve,
      );
    } else {
      // If layout has not finished yet, retry on next frame
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _effectiveController.hasClients) {
          final retryContext = _getKey(index).currentContext;
          if (retryContext != null && retryContext.mounted) {
            Scrollable.ensureVisible(
              retryContext,
              alignment: 0.5,
              duration: duration,
              curve: curve,
            );
          }
        }
      });
    }
  }

  void _triggerInitialScroll(int active) {
    if (_hasInitialScrolled) return;
    _hasInitialScrolled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_userInteracting) {
        final targetIndex = active >= 0 ? active : _lastActiveIndex;
        if (targetIndex >= 0) {
          _scrollToIndex(
            targetIndex,
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
          );
        }
      }
    });
  }

  Widget _buildLyricItem(int i, bool isCurrent, bool isLight) {
    final style = Appearance.styleOf(context);
    return InkWell(
      key: _getKey(i),
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        widget.onSeek(widget.parsedLyrics[i].time);
        _userResumeTimer?.cancel();
        setState(() => _userInteracting = false);
        _scrollToIndex(
          i,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          style: TextStyle(
            fontFamily: style.font,
            fontSize: AppConstants.lyricsFontSize,
            fontWeight: AppConstants.lyricsFontWeight,
            color: isCurrent
                ? style.palette(isLight).accent
                : isCurrent
                ? (isLight ? const Color(0xff0f172a) : Colors.white)
                : (isLight ? const Color(0x660f172a) : const Color(0x66ffffff)),
            height: AppConstants.lyricsLineHeight,
          ),
          child: Text(widget.parsedLyrics[i].text),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    if (widget.isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: isLight ? const Color(0xff0f172a) : Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Loading lyrics...',
              style: TextStyle(
                fontSize: 14,
                color: isLight ? const Color(0xff64748b) : _muted,
              ),
            ),
          ],
        ),
      );
    }

    final plain = widget.lyrics?['plainLyrics'] as String?;
    final hasPlain = plain != null && plain.trim().isNotEmpty;

    if (widget.parsedLyrics.isEmpty) {
      if (hasPlain) {
        return SingleChildScrollView(
          controller: _effectiveController,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Text(
            plain.trim(),
            style: TextStyle(
              fontSize: AppConstants.plainLyricsFontSize,
              fontWeight: AppConstants.plainLyricsFontWeight,
              height: 1.7,
              color: isLight ? const Color(0xff334155) : const Color(0xddffffff),
            ),
          ),
        );
      }

      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: isLight
                      ? Colors.black.withValues(alpha: 0.05)
                      : Colors.white.withValues(alpha: 0.07),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  PhosphorIconsRegular.textAa,
                  size: 28,
                  color: isLight ? const Color(0xff64748b) : _muted,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No lyrics found for this track',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: isLight ? const Color(0xff1e293b) : Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Lyrics are not available for this song.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.normal,
                  color: isLight ? const Color(0xff64748b) : _muted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return StreamBuilder<Duration>(
      stream: widget.positionStream,
      initialData: widget.initialPosition,
      builder: (context, snapshot) {
        final time =
            (snapshot.data ?? widget.initialPosition)?.inMilliseconds ?? 0;
        var active = -1;
        for (var i = 0; i < widget.parsedLyrics.length; i++) {
          if (time >= widget.parsedLyrics[i].time * 1000) {
            active = i;
          }
        }

        if (active != _lastActiveIndex) {
          _lastActiveIndex = active;
          if (!_userInteracting && active >= 0 && _hasInitialScrolled) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _scrollToIndex(active);
            });
          }
        }

        if (!_hasInitialScrolled && active >= 0) {
          _triggerInitialScroll(active);
        }

        return Stack(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final halfViewport = constraints.maxHeight.isFinite
                    ? constraints.maxHeight / 2
                    : 300.0;
                final verticalPadding = math.max(0.0, halfViewport - 35.0);

                return NotificationListener<UserScrollNotification>(
                  onNotification: (notification) {
                    if (notification.direction != ScrollDirection.idle) {
                      _userResumeTimer?.cancel();
                      if (!_userInteracting) {
                        setState(() => _userInteracting = true);
                      }
                    } else {
                      _userResumeTimer?.cancel();
                      _userResumeTimer = Timer(
                        const Duration(milliseconds: 6000),
                        () {
                          if (mounted && _userInteracting) {
                            setState(() => _userInteracting = false);
                            if (_lastActiveIndex >= 0) {
                              _scrollToIndex(_lastActiveIndex);
                            }
                          }
                        },
                      );
                    }
                    return false;
                  },
                  child: SingleChildScrollView(
                    controller: _effectiveController,
                    padding: EdgeInsets.fromLTRB(
                      22,
                      verticalPadding,
                      22,
                      verticalPadding + 40,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (int i = 0; i < widget.parsedLyrics.length; i++)
                          _buildLyricItem(i, i == active, isLight),
                      ],
                    ),
                  ),
                );
              },
            ),
            // Floating "Sync lyrics" pill when user scrolled away
            if (_userInteracting && active >= 0)
              Positioned(
                bottom:
                    24.0 + math.max(MediaQuery.paddingOf(context).bottom, 14.0),
                left: 0,
                right: 0,
                child: Center(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () {
                        _userResumeTimer?.cancel();
                        setState(() => _userInteracting = false);
                        _scrollToIndex(
                          active,
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.easeOutCubic,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isLight
                              ? Colors.white
                              : const Color(0xff222228),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isLight
                                ? const Color(0x28000000)
                                : Colors.white24,
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isLight
                                  ? Colors.black.withValues(alpha: .15)
                                  : Colors.black54,
                              blurRadius: 14,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              PhosphorIconsBold.arrowsClockwise,
                              size: 16,
                              color: isLight
                                  ? const Color(0xff0f172a)
                                  : Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Sync lyrics',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isLight
                                    ? const Color(0xff0f172a)
                                    : Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/* -------------------------------------------------------------------------- */
/*                            EQUALIZER BOTTOM SHEET                          */
/* -------------------------------------------------------------------------- */

class _EqualizerBottomSheet extends StatefulWidget {
  final CrossfadePlayer audio;
  final bool initialEnabled;
  final String initialPreset;
  final List<double> initialBands;
  final double initialBassBoost;
  final void Function(
    bool enabled,
    String preset,
    List<double> bands,
    double bassBoost,
  ) onChanged;

  const _EqualizerBottomSheet({
    required this.audio,
    required this.initialEnabled,
    required this.initialPreset,
    required this.initialBands,
    required this.initialBassBoost,
    required this.onChanged,
  });

  @override
  State<_EqualizerBottomSheet> createState() => _EqualizerBottomSheetState();
}

class _EqualizerBottomSheetState extends State<_EqualizerBottomSheet> {
  // Theme-aware audio equalizer design tokens
  PlayerStyle get _style => Appearance.styleOf(context);
  PlayerPalette get _palette => _style.palette(_isLight);
  bool get _isLight => Theme.of(context).brightness == Brightness.light;

  Color get _sheetBg => _palette.background;
  Color get _cardBg => _palette.surface;
  Color get _elevatedBg =>
      _isLight ? const Color(0xffF1F5F9) : const Color(0xff222222);
  Color get _accent =>
      _isLight ? const Color(0xff0F172A) : const Color(0xffB0B0B0);
  Color get _accentSoft =>
      _isLight ? const Color(0xffF1F5F9) : const Color(0xff2E2E2E);
  Color get _textColor => _palette.ink;
  Color get _secondaryText => _palette.secondary;
  Color get _mutedText =>
      _isLight ? const Color(0xff94A3B8) : const Color(0xff6E6E6E);
  Color get _borderColor => _palette.edge;
  Color get _sliderInactive =>
      _isLight ? const Color(0xffCBD5E1) : const Color(0xff3A3A3A);
  Color get _posEqColor =>
      _isLight ? const Color(0xff0F172A) : const Color(0xffD4D4D4);
  Color get _negEqColor =>
      _isLight ? const Color(0xff64748B) : const Color(0xff8A8A8A);
  String get _eqFont => _style.font;
  Color get _activeAccent =>
      _palette.accent;

  late bool _enabled;
  late String _preset;
  late List<double> _bands;
  late double _bassBoost;
  List<String> _frequencies = ['60Hz', '230Hz', '910Hz', '3.6kHz', '14kHz'];
  double _minDb = -10.0;
  double _maxDb = 10.0;

  static const Map<String, List<double>> _presets = {
    'Flat': [0.0, 0.0, 0.0, 0.0, 0.0],
    'Bass Boost': [6.0, 4.5, 1.0, 0.0, 0.0],
    'Rock': [4.5, 2.5, -1.0, 2.5, 4.0],
    'Pop': [-1.0, 1.5, 3.5, 2.0, -1.0],
    'Electronic': [5.0, 3.5, 0.0, 2.5, 4.0],
    'Hip Hop': [5.5, 3.0, 0.0, 1.5, 3.0],
    'Jazz': [3.0, 1.5, -1.5, 1.5, 3.0],
    'Classical': [4.0, 2.5, -2.0, 2.0, 3.5],
    'Vocal Boost': [-2.0, 0.0, 4.5, 3.5, 1.0],
    'Acoustic': [3.5, 2.0, 1.0, 2.5, 3.0],
    'Deep Bass': [7.0, 5.0, 1.5, -1.0, -2.0],
  };

  static const List<String> _presetNames = [
    'Flat',
    'Bass Boost',
    'Rock',
    'Pop',
    'Electronic',
    'Hip Hop',
    'Jazz',
    'Classical',
    'Vocal Boost',
    'Acoustic',
    'Deep Bass',
  ];

  @override
  void initState() {
    super.initState();
    _enabled = widget.initialEnabled;
    _preset = widget.initialPreset;
    _bands = List<double>.from(widget.initialBands);
    while (_bands.length < 5) {
      _bands.add(0.0);
    }
    _bassBoost = widget.initialBassBoost;

    widget.audio.getEqualizerParameters().then((params) {
      if (mounted && params != null && params.bands.isNotEmpty) {
        setState(() {
          _minDb = params.minDecibels.clamp(-20.0, -6.0);
          _maxDb = params.maxDecibels.clamp(6.0, 20.0);
          _frequencies = params.bands.map((b) {
            final f = b.centerFrequency;
            if (f < 1000) return '${f.round()}Hz';
            if (f % 1000 == 0) return '${(f / 1000).round()}kHz';
            return '${(f / 1000).toStringAsFixed(1)}kHz';
          }).toList();
          while (_bands.length < params.bands.length) {
            _bands.add(0.0);
          }
        });
      }
    });
  }

  void _toggleEnabled(bool val) {
    setState(() => _enabled = val);
    widget.audio.setEqualizerEnabled(val);
    UserStorage.saveEqualizerEnabled(val);
    widget.onChanged(_enabled, _preset, _bands, _bassBoost);
  }

  void _selectPreset(String presetName) {
    final target = _presets[presetName];
    if (target != null) {
      setState(() {
        _preset = presetName;
        _bands = List<double>.from(target);
      });
      widget.audio.setAllEqualizerBands(_bands);
      UserStorage.saveEqualizerPreset(presetName);
      UserStorage.saveEqualizerBands(_bands);
      widget.onChanged(_enabled, _preset, _bands, _bassBoost);
    }
  }

  void _onBandChanged(int index, double gain) {
    setState(() {
      _bands[index] = gain;
      String matched = 'Custom';
      for (final entry in _presets.entries) {
        if (entry.value.length == _bands.length) {
          bool match = true;
          for (int i = 0; i < _bands.length; i++) {
            if ((_bands[i] - entry.value[i]).abs() > 0.1) {
              match = false;
              break;
            }
          }
          if (match) {
            matched = entry.key;
            break;
          }
        }
      }
      _preset = matched;
    });
    widget.audio.setEqualizerBandGain(index, gain);
    UserStorage.saveEqualizerPreset(_preset);
    UserStorage.saveEqualizerBands(_bands);
    widget.onChanged(_enabled, _preset, _bands, _bassBoost);
  }

  void _onBassBoostChanged(double val) {
    setState(() => _bassBoost = val);
    widget.audio.setBassBoost(val);
    UserStorage.saveEqualizerBassBoost(val);
    widget.onChanged(_enabled, _preset, _bands, _bassBoost);
  }

  void _reset() {
    setState(() {
      _preset = 'Flat';
      _bands = List.filled(_bands.length, 0.0);
      _bassBoost = 0.0;
    });
    widget.audio.setAllEqualizerBands(_bands);
    widget.audio.setBassBoost(0.0);
    UserStorage.saveEqualizerPreset('Flat');
    UserStorage.saveEqualizerBands(_bands);
    UserStorage.saveEqualizerBassBoost(0.0);
    widget.onChanged(_enabled, _preset, _bands, _bassBoost);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: Border(top: BorderSide(color: _borderColor, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Drag handle
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _sliderInactive,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // 2. Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _accentSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Center(
                        child: Icon(
                          PhosphorIconsRegular.slidersHorizontal,
                          color: _accent,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Equalizer',
                            style: TextStyle(
                              fontFamily: _eqFont,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: _textColor,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 140),
                            style: TextStyle(
                              fontFamily: _eqFont,
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: _enabled ? _activeAccent : _secondaryText,
                            ),
                            child: Text(
                              _enabled
                                  ? 'Active · $_preset'
                                  : 'Bypassed · $_preset',
                            ),
                          ),
                        ],
                      ),
                    ),
                    Transform.scale(
                      scale: 0.88,
                      child: Switch.adaptive(
                        value: _enabled,
                        activeTrackColor: _activeAccent,
                        activeThumbColor: Colors.white,
                        inactiveTrackColor: _borderColor,
                        inactiveThumbColor: _mutedText,
                        onChanged: _toggleEnabled,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 3. Preset Section Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'PRESETS',
                      style: TextStyle(
                        fontFamily: _eqFont,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.0,
                        color: _mutedText,
                      ),
                    ),
                    GestureDetector(
                      onTap: _reset,
                      behavior: HitTestBehavior.opaque,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            PhosphorIconsRegular.arrowCounterClockwise,
                            size: 13,
                            color: _secondaryText,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Reset to Flat',
                            style: TextStyle(
                              fontFamily: _eqFont,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: _secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // 4. Horizontal Scrollable Presets (full bleed with 24px insets)
              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: _presetNames.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 8),
                  itemBuilder: (ctx, i) {
                    final name = _presetNames[i];
                    final isSel = _preset == name;
                    return GestureDetector(
                      onTap: () => _selectPreset(name),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isSel ? _activeAccent : _elevatedBg,
                          borderRadius: BorderRadius.circular(20),
                          border: isSel
                              ? null
                              : Border.all(color: _borderColor, width: 1),
                        ),
                        child: Center(
                          child: Text(
                            name,
                            style: TextStyle(
                              fontFamily: _eqFont,
                              fontSize: 12,
                              fontWeight:
                                  isSel ? FontWeight.w600 : FontWeight.w500,
                              color: isSel ? _palette.onAccent : _secondaryText,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 18),

              // 5. Equalizer Graph (Card)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: AnimatedOpacity(
                  opacity: _enabled ? 1.0 : 0.38,
                  duration: const Duration(milliseconds: 150),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _borderColor, width: 1),
                    ),
                    child: Column(
                      children: [
                        // dB range guideline text
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '+${_maxDb.round()} dB',
                              style: TextStyle(
                                fontFamily: _eqFont,
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: _mutedText,
                              ),
                            ),
                            Text(
                              '0 dB',
                              style: TextStyle(
                                fontFamily: _eqFont,
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: _mutedText,
                              ),
                            ),
                            Text(
                              '${_minDb.round()} dB',
                              style: TextStyle(
                                fontFamily: _eqFont,
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: _mutedText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Sliders area
                        SizedBox(
                          height: 175,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: List.generate(_bands.length, (index) {
                              final gain = _bands[index];
                              final freqLabel = index < _frequencies.length
                                  ? _frequencies[index]
                                  : 'B${index + 1}';
                              final isPos = gain > 0.05;
                              final isNeg = gain < -0.05;
                              final color = isPos
                                  ? _posEqColor
                                  : (isNeg ? _negEqColor : _mutedText);
                              final text = isPos
                                  ? '+${gain.toStringAsFixed(1)}'
                                  : (isNeg
                                      ? gain.toStringAsFixed(1)
                                      : '0.0');

                              return Expanded(
                                child: Column(
                                  children: [
                                    // dB label above slider
                                    Text(
                                      text,
                                      style: TextStyle(
                                        fontFamily: _eqFont,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: color,
                                      ),
                                    ),
                                    const SizedBox(height: 6),

                                    // Vertical slider with 0dB baseline
                                    Expanded(
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          Positioned(
                                            left: 2,
                                            right: 2,
                                            child: Container(
                                              height: 1,
                                              color: _borderColor,
                                            ),
                                          ),
                                          RotatedBox(
                                            quarterTurns: 3,
                                            child: SliderTheme(
                                              data: SliderTheme.of(context)
                                                  .copyWith(
                                                trackHeight: 2.8,
                                                thumbShape:
                                                    const RoundSliderThumbShape(
                                                  enabledThumbRadius: 5.5,
                                                  elevation: 1,
                                                  pressedElevation: 3,
                                                ),
                                                overlayShape:
                                                    const RoundSliderOverlayShape(
                                                  overlayRadius: 12,
                                                ),
                                                activeTrackColor: _activeAccent,
                                                inactiveTrackColor:
                                                    _sliderInactive,
                                                thumbColor: _activeAccent,
                                                overlayColor: _activeAccent
                                                    .withValues(alpha: 0.16),
                                              ),
                                              child: Slider(
                                                value: gain.clamp(
                                                  _minDb,
                                                  _maxDb,
                                                ),
                                                min: _minDb,
                                                max: _maxDb,
                                                onChanged: _enabled
                                                    ? (val) => _onBandChanged(
                                                          index,
                                                          val,
                                                        )
                                                    : null,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 8),

                                    // Frequency label badge
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _elevatedBg,
                                        borderRadius:
                                            BorderRadius.circular(6),
                                        border: Border.all(
                                          color: _borderColor,
                                          width: 1,
                                        ),
                                      ),
                                      child: Text(
                                        freqLabel,
                                        style: TextStyle(
                                          fontFamily: _eqFont,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w500,
                                          color: _secondaryText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 6. Bass Boost Card
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: AnimatedOpacity(
                  opacity: _enabled ? 1.0 : 0.38,
                  duration: const Duration(milliseconds: 150),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _borderColor, width: 1),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _accentSoft,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Center(
                                child: Icon(
                                  PhosphorIconsBold.speakerSimpleHigh,
                                  size: 18,
                                  color: _accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Bass Boost',
                                    style: TextStyle(
                                      fontFamily: _eqFont,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: _textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Low-frequency depth & punch',
                                    style: TextStyle(
                                      fontFamily: _eqFont,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w400,
                                      color: _secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${(_bassBoost * 100).round()}%',
                              style: TextStyle(
                                fontFamily: _eqFont,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: _bassBoost > 0.001
                                    ? _activeAccent
                                    : _secondaryText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3.5,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 7.0,
                              elevation: 1,
                              pressedElevation: 3,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 13,
                            ),
                            activeTrackColor: _activeAccent,
                            inactiveTrackColor: _sliderInactive,
                            thumbColor: _activeAccent,
                            overlayColor:
                                _activeAccent.withValues(alpha: 0.16),
                          ),
                          child: Slider(
                            value: _bassBoost.clamp(0.0, 1.0),
                            min: 0.0,
                            max: 1.0,
                            onChanged: _enabled ? _onBassBoostChanged : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Bottom safe-area spacing
              SizedBox(
                height: math.max(
                      MediaQuery.paddingOf(context).bottom,
                      16.0,
                    ) +
                    10.0,
              ),
            ],
          ),
        ),
      ),
    );
  }
} 



