part of 'main.dart';

const _downloadChannel = MethodChannel(
  'com.example.song_player_mobile/offline_audio',
);

extension _Downloads on _SonixHomeState {
  Future<void> _download(Song song) async {
    if (!widget.hasInternet) {
      _message('Connect to the internet to download songs.');
      return;
    }
    if (_downloads.values.any((s) => s.id == song.id) ||
        !_preparingDownloads.add(song.id)) {
      _message('This song is already downloading');
      return;
    }
    try {
      var source = song;
      if (!source.isLocalAudio && source.downloadUrls.isEmpty) {
        try {
          final details = await Api.details(song.id);
          if (details != null) source = Song.fromJson(details);
        } catch (_) {
          // A direct link may still be usable if the catalog is unavailable.
        }
      }
      final raw = source.downloadUrl ?? song.downloadUrl;
      final uri = Uri.tryParse(
        (raw ?? '').replaceFirst(RegExp(r'^http://'), 'https://'),
      );
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        _message('No download available for this song');
        return;
      }
      final mp3 = uri.path.toLowerCase().endsWith('.mp3');
      final mime = mp3 ? 'audio/mpeg' : 'audio/mp4';
      String safe(String text) =>
          text.replaceAll(RegExp(r'[\x00-\x1f<>:"/\\|?*]'), ' ').trim();
      final title = String.fromCharCodes(safe(song.title).runes.take(31));
      final artist = String.fromCharCodes(safe(song.artist).runes.take(19));
      final name = '$artist - $title.${mp3 ? 'mp3' : 'm4a'}';
      if (defaultTargetPlatform == TargetPlatform.android) {
        final id = await _downloadChannel.invokeMethod<int>('enqueueAudio', {
          'url': uri.toString(),
          'name': name,
          'title': song.title,
          'mime': mime,
        });
        if (id == null) throw StateError('No download ID');
        _downloads[id] = song;
        _message('Downloading ${song.title}');
        _scheduleDownloadCheck();
        await _saveDownloads();
      } else {
        _message('Downloading ${song.title}');
        final response = await http
            .get(uri)
            .timeout(const Duration(minutes: 2));
        if (response.statusCode != 200 ||
            response.bodyBytes.isEmpty ||
            response.headers['content-type']?.startsWith('text/') == true) {
          throw const HttpException('Audio unavailable');
        }
        final location = await FilePicker.saveFile(
          fileName: name,
          bytes: response.bodyBytes,
          mimeType: mime,
        );
        if (!mounted || location == null) return;
        if (location.scheme == 'file') {
          _addDownloadedSong(song, location.toFilePath());
        }
        _message('Saved ${song.title}');
      }
    } catch (_) {
      _message('Could not download ${song.title}. Try again.');
    } finally {
      _preparingDownloads.remove(song.id);
    }
  }

  Future<void> _saveDownloads() => UserStorage.saveDownloads({
    for (final entry in _downloads.entries)
      '${entry.key}': {
        'id': entry.value.id,
        'title': entry.value.title,
        'artist': entry.value.artist,
        'album': entry.value.album,
        'artwork': entry.value.artwork,
        'duration': entry.value.duration,
      },
  });

  Future<void> _restoreDownloads() async {
    if (defaultTargetPlatform != TargetPlatform.android || !mounted) return;
    try {
      final jobs = await UserStorage.pendingDownloads();
      if (!mounted) return;
      for (final job in jobs.entries) {
        _downloads[int.parse(job.key)] = Song.fromJson(job.value);
      }
      _checkDownloads();
    } catch (_) {
      _message('Unable to restore download status');
    }
  }

  // Android handles transfers and notifications even while Sonix is closed.
  // Poll only while visible and only until all files enter the offline library.
  void _scheduleDownloadCheck() {
    _downloadTimer?.cancel();
    if (mounted && _watchDownloads && _downloads.isNotEmpty) {
      _downloadTimer = Timer(const Duration(seconds: 2), _checkDownloads);
    }
  }

  Future<void> _checkDownloads() async {
    if (!mounted ||
        !_watchDownloads ||
        _checkingDownloads ||
        _downloads.isEmpty) {
      return;
    }
    _checkingDownloads = true;
    final jobs = Map.of(_downloads);
    try {
      final status = await _downloadChannel.invokeMapMethod<String, String>(
        'audioDownloadStatus',
        {'ids': jobs.keys.toList()},
      );
      if (status == null || !mounted) return;
      var changed = false;
      for (final entry in jobs.entries) {
        final path = status['${entry.key}'] ?? '';
        if (path == 'pending') continue;
        final song = entry.value;
        if (path.isNotEmpty && await File(path).exists()) {
          if (!mounted) return;
          _addDownloadedSong(song, path);
          _message('Saved ${song.title} to Offline Songs');
        } else if (path.isNotEmpty) {
          _message('Downloaded ${song.title} to Downloads/Sonix');
        } else {
          _message('Download failed or cancelled for ${song.title}');
        }
        _downloads.remove(entry.key);
        changed = true;
      }
      if (changed) await _saveDownloads();
    } on PlatformException {
      // A transient provider error can be retried on the next check.
    } finally {
      _checkingDownloads = false;
      _scheduleDownloadCheck();
    }
  }
}
