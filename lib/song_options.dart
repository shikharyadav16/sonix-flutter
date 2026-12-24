part of 'main.dart';

extension _SongOptions on _SonixHomeState {
  BorderRadius get _optionRadius =>
      BorderRadius.circular(_style.radius.clamp(12, 24));
  Color get _optionDanger =>
      _isLight ? const Color(0xffb42e3d) : const Color(0xffff8892);

  Future<T?> _optionsSheet<T>(WidgetBuilder content) {
    return showModalBottomSheet<T>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: _bg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(_style.radius.clamp(20, 32)),
        ),
      ),
      builder: (sheet) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _textColor.withValues(alpha: .23),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(height: 22),
                content(sheet),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _optionGroup(List<Widget> rows) => Material(
    color: _cardBg,
    borderRadius: _optionRadius,
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: ListTile.divideTiles(tiles: rows, color: _borderColor).toList(),
    ),
  );

  Widget _optionTile(
    String title,
    IconData icon,
    VoidCallback action, {
    String? value,
    bool warning = false,
  }) => ListTile(
    onTap: action,
    minLeadingWidth: 24,
    horizontalTitleGap: 12,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    leading: Icon(icon, size: 22, color: warning ? _optionDanger : _textColor),
    title: _line(
      title,
      size: 14,
      weight: FontWeight.w600,
      color: warning ? _optionDanger : null,
      lines: 2,
    ),
    trailing: warning
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (value != null) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 92),
                  child: _line(value, size: 12, color: _subtextColor),
                ),
                const SizedBox(width: 6),
              ],
              Icon(
                PhosphorIconsRegular.caretRight,
                size: 15,
                color: _subtextColor,
              ),
            ],
          ),
  );

  void _trackOptions(Song song, [List<Song>? queue]) {
    _searchFocusNode.unfocus();
    final playlist = _openedPlaylist;
    final removable =
        playlist != null && playlist.songs.any((s) => s.id == song.id);
    final local = song.id.startsWith('offline_');
    final onDevice = local && _offlineSongs.any((s) => s.id == song.id);
    final current = _current?.id == song.id;
    final liked = _likedSongs.containsKey(song.id);
    final accent = _palette.accent;
    final details = [
      if (song.album.isNotEmpty &&
          song.album != 'JioSaavn' &&
          song.album != song.title)
        song.album,
      if (song.duration > 0) _time(Duration(seconds: song.duration)),
      if (local) 'On device',
    ].join('  ·  ');

    void play() {
      if (current) return _togglePlayPause();
      if (local) {
        final source = queue ?? _offlineSongs;
        final index = source.indexWhere((s) => s.id == song.id);
        if (index >= 0) {
          _playPlaylistSong(source, index);
          return;
        }
      }
      _startSong(song);
    }

    _optionsSheet<void>((sheet) {
      VoidCallback closeThen(VoidCallback action) => () {
        Navigator.pop(sheet);
        action();
      };

      Widget shortcut(
        String label,
        IconData icon,
        VoidCallback action, {
        bool primary = false,
      }) => Expanded(
        child: InkWell(
          onTap: closeThen(action),
          borderRadius: _optionRadius,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            child: Column(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: primary ? accent : _cardBg,
                  ),
                  child: SizedBox.square(
                    dimension: 50,
                    child: Icon(
                      icon,
                      size: 23,
                      color: primary ? _palette.onAccent : _textColor,
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _line(label, size: 12, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      );

      Widget entry(
        String title,
        IconData icon,
        VoidCallback action, {
        String? value,
        bool warning = false,
      }) => _optionTile(
        title,
        icon,
        closeThen(action),
        value: value,
        warning: warning,
      );
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _cover(song.artwork, 74, 74, radius: math.min(16, _style.radius)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _line(song.title, heading: true, size: 19, lines: 2),
                    const SizedBox(height: 3),
                    _line(song.artist, size: 14, color: _subtextColor),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      _line(details, size: 12, color: _subtextColor),
                    ],
                  ],
                ),
              ),
              _action(
                liked ? 'Remove from Liked Songs' : 'Add to Liked Songs',
                liked ? PhosphorIconsFill.heart : PhosphorIconsRegular.heart,
                closeThen(() => _toggleLike(song)),
                color: liked ? accent : _textColor,
                size: 24,
                box: 48,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StreamBuilder<bool>(
                stream: _audio.playingStream,
                initialData: _audio.playing,
                builder: (_, state) {
                  final playing = current && state.data == true;
                  return shortcut(
                    playing ? 'Pause' : 'Play',
                    playing ? PhosphorIconsFill.pause : PhosphorIconsFill.play,
                    play,
                    primary: true,
                  );
                },
              ),
              shortcut(
                'Play Next',
                PhosphorIconsRegular.skipForward,
                () => _playNext(song),
              ),
              shortcut(
                'Add to Queue',
                PhosphorIconsRegular.queue,
                () => _addToQueue(song),
              ),
              if (!local)
                shortcut(
                  'Download',
                  PhosphorIconsRegular.downloadSimple,
                  () => _download(song),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _optionGroup([
            entry(
              'Add to Playlist',
              PhosphorIconsRegular.playlist,
              () => _myPlaylists(song),
            ),
            if (removable)
              entry(
                'Remove from Playlist',
                PhosphorIconsRegular.minusCircle,
                () => _removePlaylistTrack(playlist, song),
                warning: true,
              ),
            entry(
              'Equalizer',
              PhosphorIconsRegular.slidersHorizontal,
              _openEqualizerSheet,
              value: _eqEnabled ? _eqPreset : 'Off',
            ),
          ]),
          if (onDevice) ...[
            const SizedBox(height: 12),
            _optionGroup([
              entry(
                'Rename File',
                PhosphorIconsRegular.pencilSimple,
                () => _showRenameSongDialog(song),
              ),
              entry(
                'Remove from Offline Playlist',
                PhosphorIconsRegular.minusCircle,
                () => _removeOfflineSong(song),
                warning: true,
              ),
              entry(
                'Delete from Device Storage',
                PhosphorIconsRegular.trash,
                () => _showDeleteFromStorageDialog(song),
                warning: true,
              ),
            ]),
          ],
          if (local && song.streamUrl != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 16, 6, 0),
              child: Row(
                children: [
                  Icon(
                    PhosphorIconsRegular.folderSimple,
                    color: _subtextColor,
                    size: 17,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _line(
                      song.streamUrl!,
                      size: 12,
                      lines: 3,
                      color: _subtextColor,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    });
  }
}
