part of 'main.dart';

extension _PersonalPlaylist on Playlist {
  bool get isPersonal => type == 'PERSONAL';

  Playlist withTracks(Iterable<Song> tracks) {
    final items = {for (final song in tracks) song.id: song}.values.toList();
    return copyWith(
      songs: items,
      songCount: items.length,
      artwork:
          items
              .map((s) => s.artwork)
              .where((url) => url.isNotEmpty)
              .firstOrNull ??
          '',
    );
  }

  // Online playback resolves the current stream for each ID at playback time.
  Map<String, dynamic> toStorage() => {
    'id': id,
    'title': title,
    'songs': [
      for (final s in songs)
        {
          'id': s.id,
          'title': s.title,
          'artist': s.artist,
          'album': s.album,
          'artwork': s.artwork,
          'duration': s.duration,
          if (s.id.startsWith('offline_')) 'streamUrl': s.streamUrl,
        },
    ],
  };
}

extension _Playlists on _SonixHomeState {
  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  Future<void> _loadPersonalPlaylists() async {
    try {
      final items = await UserStorage.getPlaylists();
      if (!mounted) return;
      _replacePersonalPlaylists([
        for (final item in items)
          Playlist(
            id: item['id'],
            title: item['title'],
            type: 'PERSONAL',
          ).withTracks(
            (item['songs'] as List).cast<Map<String, dynamic>>().map(
              Song.fromJson,
            ),
          ),
      ]);
    } catch (_) {
      _message('Unable to load your playlists');
    }
  }

  Future<bool> _persistPlaylists(List<Playlist> next) async {
    final before = _personalPlaylists;
    _replacePersonalPlaylists(next);
    try {
      if (await UserStorage.savePlaylists(
        next.map((p) => p.toStorage()).toList(),
      )) {
        return true;
      }
    } catch (_) {
      // Restore the previous view if this write is still the latest one.
    }
    if (mounted && identical(next, _personalPlaylists)) {
      _replacePersonalPlaylists(before);
      _message('Unable to save playlists on this device');
    }
    return false;
  }

  Future<bool> _savePersonal(Playlist item) => _persistPlaylists([
    if (!_personalPlaylists.any((p) => p.id == item.id)) item,
    for (final p in _personalPlaylists) p.id == item.id ? item : p,
  ]);

  void _replacePersonalTrack(Song song, Song? replacement) {
    if (!_personalPlaylists.any((p) => p.songs.any((s) => s.id == song.id))) {
      return;
    }
    _persistPlaylists([
      for (final p in _personalPlaylists)
        p.withTracks([
          for (final s in p.songs)
            if (s.id != song.id) s else ?replacement,
        ]),
    ]);
  }

  Future<String?> _playlistName([Playlist? playlist]) {
    final form = GlobalKey<FormState>();
    var name = playlist?.title ?? '';
    return showDialog<String>(
      context: context,
      builder: (ctx) {
        void submit() {
          if (form.currentState!.validate()) Navigator.pop(ctx, name);
        }

        return AlertDialog(
          scrollable: true,
          title: Text(playlist == null ? 'New playlist' : 'Rename playlist'),
          content: Form(
            key: form,
            child: TextFormField(
              autofocus: true,
              initialValue: name,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Playlist name'),
              onChanged: (text) => name = text.trim(),
              onFieldSubmitted: (_) => submit(),
              validator: (_) {
                if (name.isEmpty) return 'Enter a playlist name';
                if (_personalPlaylists.any(
                  (p) =>
                      p.id != playlist?.id &&
                      p.title.toLowerCase() == name.toLowerCase(),
                )) {
                  return 'This name is already in use';
                }
                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: submit,
              child: Text(playlist == null ? 'Create' : 'Save'),
            ),
          ],
        );
      },
    );
  }

  Widget _personalArt(Playlist playlist, double size) {
    final covers = playlist.songs
        .map((s) => s.artwork)
        .where((s) => s.isNotEmpty)
        .toSet()
        .take(4)
        .toList();
    final accent = _palette.accent;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .19),
      child: SizedBox.square(
        dimension: size,
        child: covers.isEmpty
            ? DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(accent, _bg, .35)!,
                      Color.lerp(accent, _bg, .86)!,
                    ],
                  ),
                ),
                child: Icon(
                  PhosphorIconsFill.playlist,
                  size: size * .49,
                  color: _textColor,
                ),
              )
            : covers.length < 4
            ? _art(covers.first, width: size, height: size)
            : Wrap(
                children: [
                  for (final art in covers)
                    _art(art, width: size / 2, height: size / 2),
                ],
              ),
      ),
    );
  }

  String _trackCount(Playlist playlist) =>
      '${playlist.songs.length} ${playlist.songs.length == 1 ? "song" : "songs"}';

  Future<void> _myPlaylists([Song? song]) async {
    if (!widget.hasInternet) {
      _message('Connect to the internet to access My Playlists.');
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: _sheetBg,
      builder: (ctx) => _MenuSheet(
        title: song == null ? 'My Playlists' : 'Add to Playlist',
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: _palette.accent,
              foregroundColor: _palette.onAccent,
              child: const Icon(PhosphorIconsRegular.plus),
            ),
            title: _line('New playlist', heading: true, size: 16),
            onTap: () => Navigator.pop(ctx, 'new'),
          ),
          if (_personalPlaylists.isNotEmpty)
            Divider(color: _borderColor, indent: 16, endIndent: 16, height: 24),
          for (final p in _personalPlaylists)
            Builder(
              builder: (_) {
                final added =
                    song != null && p.songs.any((s) => s.id == song.id);
                return ListTile(
                  leading: _personalArt(p, 46),
                  title: _line(p.title, heading: true, size: 16),
                  subtitle: _line(
                    added ? 'Already added' : _trackCount(p),
                    size: 12,
                    color: _subtextColor,
                  ),
                  trailing: Icon(
                    added
                        ? PhosphorIconsFill.checkCircle
                        : song == null
                        ? PhosphorIconsRegular.caretRight
                        : PhosphorIconsRegular.plus,
                    color: added ? _palette.accent : _subtextColor,
                    size: 20,
                  ),
                  onTap: added ? null : () => Navigator.pop(ctx, p.id),
                );
              },
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    Playlist playlist;
    if (choice == 'new') {
      final name = await _playlistName();
      if (name == null || !mounted) return;
      playlist = Playlist(
        id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
        title: name,
        type: 'PERSONAL',
      );
    } else {
      playlist = _personalPlaylists.firstWhere((p) => p.id == choice);
    }
    if (song != null) {
      final ok = await _savePersonal(
        playlist.withTracks([...playlist.songs, song]),
      );
      if (ok) _message('Added to ${playlist.title}');
    } else {
      if (choice == 'new' && !await _savePersonal(playlist)) return;
      if (mounted) _openPlaylist(playlist);
    }
  }

  Future<void> _editPlaylist(Playlist playlist) async {
    final choice = await _optionsSheet<String>(
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _personalArt(playlist, 68),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _line(playlist.title, size: 19, lines: 2, heading: true),
                    const SizedBox(height: 4),
                    _line(
                      _trackCount(playlist),
                      size: 13,
                      color: _subtextColor,
                    ),
                  ],
                ),
              ),
              if (playlist.songs.isNotEmpty)
                _action(
                  'Play playlist',
                  PhosphorIconsFill.play,
                  () => Navigator.pop(ctx, 'play'),
                  color: _palette.onAccent,
                  fill: _palette.accent,
                  box: 48,
                ),
            ],
          ),
          const SizedBox(height: 20),
          _optionGroup([
            _optionTile(
              'Add songs',
              PhosphorIconsRegular.plus,
              () => Navigator.pop(ctx, 'add'),
            ),
            _optionTile(
              'Rename playlist',
              PhosphorIconsRegular.pencilSimple,
              () => Navigator.pop(ctx, 'rename'),
            ),
            _optionTile(
              'Delete playlist',
              PhosphorIconsRegular.trash,
              () => Navigator.pop(ctx, 'delete'),
              warning: true,
            ),
          ]),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 'play') {
      await _playPlaylist(playlist.songs);
    } else if (choice == 'add') {
      await _pickTracks(playlist);
    } else if (choice == 'rename') {
      final name = await _playlistName(playlist);
      if (mounted && name != null) {
        _savePersonal(playlist.copyWith(title: name));
      }
    } else if (choice == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete playlist?'),
          content: Text(
            '“${playlist.title}” will be removed from My Playlists. Your songs will stay on your device.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (mounted && confirmed == true) {
        _persistPlaylists(
          _personalPlaylists.where((p) => p.id != playlist.id).toList(),
        );
      }
    }
  }

  Future<void> _pickTracks(Playlist playlist) async {
    final picked = await showModalBottomSheet<List<Song>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _sheetBg,
      builder: (_) => _TrackPicker(
        existing: playlist.songs.map((s) => s.id).toSet(),
        suggestions: [
          ?_current,
          ..._likedSongs.values,
          ..._history,
          ..._offlineSongs,
          ..._effectiveSpeedDialSongs,
          ..._effectiveTrendingSongs,
        ],
        art: (song) => _cover(song.artwork, 44, 44, radius: 9),
      ),
    );
    if (mounted && picked != null && picked.isNotEmpty) {
      await _savePersonal(playlist.withTracks([...playlist.songs, ...picked]));
    }
  }

  Widget _personalHeader(Playlist playlist) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
    child: Row(
      children: [
        _action('Back', PhosphorIconsRegular.caretLeft, _closeCollection),
        Expanded(child: _line('My Playlists', heading: true, size: 18)),
        _action(
          'Playlist options',
          PhosphorIconsBold.dotsThree,
          () => _editPlaylist(playlist),
        ),
      ],
    ),
  );

  Widget _personalTracks(Playlist playlist) => ListView.builder(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 36),
    itemCount: playlist.songs.length + 1,
    itemBuilder: (_, i) {
      final songs = playlist.songs;
      if (i > 0) {
        return _trackRow(
          songs[i - 1],
          songs,
          play: () => _playPlaylistSong(songs, i - 1),
        );
      }
      return Column(
        children: [
          _personalArt(playlist, 132),
          const SizedBox(height: 16),
          _line(
            playlist.title,
            size: 25,
            heading: true,
            lines: 2,
            align: TextAlign.center,
          ),
          const SizedBox(height: 5),
          _line(_trackCount(playlist), color: _subtextColor, size: 13),
          if (songs.isNotEmpty)
            _playActions(songs)
          else ...[
            const SizedBox(height: 20),
            _line(
              'Find a song or choose from your library.',
              color: _subtextColor,
              lines: 2,
              align: TextAlign.center,
            ),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            onPressed: () => _pickTracks(playlist),
            icon: const Icon(PhosphorIconsRegular.plus, size: 18),
            label: const Text('Add songs'),
          ),
          const SizedBox(height: 12),
        ],
      );
    },
  );
}

class _TrackPicker extends StatefulWidget {
  const _TrackPicker({
    required this.existing,
    required this.suggestions,
    required this.art,
  });
  final Set<String> existing;
  final List<Song> suggestions;
  final Widget Function(Song song) art;

  @override
  State<_TrackPicker> createState() => _TrackPickerState();
}

class _TrackPickerState extends State<_TrackPicker> {
  final _picked = <String, Song>{};
  Timer? _debounce;
  String _query = '';
  List<Song> _results = [];
  bool _loading = false;

  void _search(String value) {
    _debounce?.cancel();
    final query = value.trim();
    setState(() {
      _query = query;
      _loading = query.isNotEmpty;
      _results = [];
    });
    if (query.isEmpty) return;
    if (!ConnectivityService.instance.hasInternet) {
      setState(() => _loading = false);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      List<Song> results;
      try {
        results = await Api.searchSongs(query);
      } catch (_) {
        results = [];
      }
      if (!mounted || _query != query) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matches = <String, Song>{
      for (final s in widget.suggestions)
        if ('${s.title} ${s.artist}'.toLowerCase().contains(
          _query.toLowerCase(),
        ))
          s.id: s,
      for (final s in _results) s.id: s,
    }.values.toList();
    return FractionallySizedBox(
      heightFactor: .91,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            0,
            14,
            MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            children: [
              const _Handle(),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(PhosphorIconsRegular.x),
                  ),
                  const Expanded(
                    child: Text(
                      'Add songs',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  FilledButton(
                    onPressed: _picked.isEmpty
                        ? null
                        : () => Navigator.pop(context, _picked.values.toList()),
                    child: Text('Add (${_picked.length})'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                onChanged: _search,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Search songs or artists',
                  prefixIcon: Icon(PhosphorIconsRegular.magnifyingGlass),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(18)),
                  ),
                ),
              ),
              if (_loading) const LinearProgressIndicator(),
              Expanded(
                child: matches.isEmpty && !_loading
                    ? const Center(child: Text('No matching songs'))
                    : ListView.builder(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: matches.length,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        itemBuilder: (_, i) {
                          final song = matches[i];
                          final exists = widget.existing.contains(song.id);
                          final picked = _picked.containsKey(song.id);
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 5,
                            ),
                            leading: widget.art(song),
                            title: Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              exists ? 'Already added' : song.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Icon(
                              exists || picked
                                  ? PhosphorIconsFill.checkCircle
                                  : PhosphorIconsRegular.plusCircle,
                              color: exists
                                  ? Theme.of(context).disabledColor
                                  : picked
                                  ? Theme.of(context).colorScheme.primary
                                  : null,
                            ),
                            onTap: exists
                                ? null
                                : () => setState(() {
                                    if (picked) {
                                      _picked.remove(song.id);
                                    } else {
                                      _picked[song.id] = song;
                                    }
                                  }),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
