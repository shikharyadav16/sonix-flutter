part of '../main.dart';

extension _Editions on _SonixHomeState {
  LinearGradient get _editionGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: switch (_style) {
      PlayerStyle.mulberry => const [Color(0xffc44e82), Color(0xff622581)],
      PlayerStyle.sunset => const [Color(0xffffa95b), Color(0xffff4794)],
      PlayerStyle.flux => const [
        Color(0xff08ebbf),
        Color(0xffccfa83),
        Color(0xff9363fc),
      ],
      _ => [_palette.accent, _palette.accent],
    },
  );

  Widget _editionHome() {
    final s = _style;
    final hot = _effectiveTrendingSongs;
    final recent = _history.isEmpty ? _effectiveSpeedDialSongs : _history;
    final picks = _effectiveSuggestedSongs;
    final lead = _current ?? hot.first;
    final lists = [..._personalPlaylists, ..._effectiveFeaturedPlaylists];
    final title = switch (s) {
      PlayerStyle.mulberry => 'Playlists',
      PlayerStyle.press => 'On the record',
      PlayerStyle.catalog => 'Sonix Music',
      PlayerStyle.stereo => 'Discover',
      PlayerStyle.flux => 'For You',
      PlayerStyle.live => 'Spotlight',
      PlayerStyle.noir => 'Now in rotation',
      _ => 'HOME',
    };
    final items = <Widget>[
      Row(
        children: [
          if (s == PlayerStyle.catalog ||
              s == PlayerStyle.press ||
              s == PlayerStyle.stereo)
            _action(
              'Library',
              s == PlayerStyle.catalog
                  ? PhosphorIconsRegular.list
                  : PhosphorIconsRegular.userCircle,
              _openUserMenu,
            ),
          Expanded(
            child: _line(
              title,
              heading: true,
              size: s == PlayerStyle.sunset
                  ? 29
                  : s == PlayerStyle.press
                  ? 23
                  : 20,
              align: s == PlayerStyle.press || s == PlayerStyle.stereo
                  ? TextAlign.center
                  : TextAlign.left,
            ),
          ),
          _action(
            'Jarvis',
            PhosphorIconsRegular.microphone,
            _listen,
            color: s == PlayerStyle.flux ? _palette.accent : null,
          ),
          _action(
            'Search',
            PhosphorIconsRegular.magnifyingGlass,
            () => _navigate(_Destination.search),
          ),
          if (s != PlayerStyle.catalog &&
              s != PlayerStyle.press &&
              s != PlayerStyle.stereo)
            _action('Library', PhosphorIconsRegular.userCircle, _openUserMenu),
        ],
      ),
      const SizedBox(height: 12),
      if (_noticeVisible && AppConstants.noticeContent.trim().isNotEmpty)
        _notice(),
    ];
    void section(String title, _Shelf shelf) {
      items.add(_sectionTitle(shelf, title));
    }

    void row(Song song, List<Song> songs, {int? index}) {
      final plus = s == PlayerStyle.mulberry;
      final active = song.id == _current?.id;
      items.add(
        ListTile(
          contentPadding: EdgeInsets.zero,
          onTap: () => _startSong(song),
          onLongPress: () => _trackOptions(song, songs),
          leading: index != null
              ? CircleAvatar(
                  radius: 14,
                  backgroundColor: _cardBg,
                  child: _line('$index', size: 12),
                )
              : _cover(
                  song.artwork,
                  s == PlayerStyle.sunset ? 60 : 50,
                  s == PlayerStyle.sunset ? 60 : 50,
                  radius: s == PlayerStyle.catalog ? 7 : 11,
                ),
          title: _line(
            song.title,
            heading: true,
            size: 15,
            color: active ? _palette.accent : null,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _line(song.artist, size: 12, color: _subtextColor),
              if (s == PlayerStyle.sunset && song.duration > 0)
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xffffc13b),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  child: _line(
                    _time(Duration(seconds: song.duration)),
                    size: 10,
                    color: Colors.black,
                  ),
                ),
            ],
          ),
          trailing: _action(
            plus ? 'Add to Playlist' : 'More options',
            plus
                ? PhosphorIconsRegular.plus
                : PhosphorIconsBold.dotsThreeVertical,
            () => plus ? _myPlaylists(song) : _trackOptions(song, songs),
            color: plus ? _palette.accent : _subtextColor,
          ),
        ),
      );
    }

    void recordRail() {
      items.add(
        SizedBox(
          height: 205,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: lists.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (_, i) {
              final p = lists[i];
              return InkWell(
                onTap: () => _openPlaylist(p),
                child: Container(
                  width: 162,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: _borderColor),
                    borderRadius: BorderRadius.circular(22),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_cardBg, _bg],
                    ),
                  ),
                  child: Column(
                    children: [
                      _discArt(p.artwork, 116, grooves: false),
                      const SizedBox(height: 10),
                      _line(
                        p.title,
                        heading: true,
                        size: 16,
                        align: TextAlign.center,
                      ),
                      _line(
                        p.isPersonal ? _trackCount(p) : 'Featured playlist',
                        size: 12,
                        color: _subtextColor,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    switch (s) {
      case PlayerStyle.mulberry:
        final playlist = lists.first;
        items.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line(playlist.title, heading: true, size: 23, lines: 3),
                      _line(
                        playlist.isPersonal
                            ? _trackCount(playlist)
                            : 'Featured playlist',
                        color: _palette.accent,
                        size: 13,
                      ),
                      const SizedBox(height: 18),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: _editionGradient,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: TextButton(
                          onPressed: () => _openPlaylist(playlist),
                          child: const Text(
                            'Open playlist',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                InkWell(
                  onTap: () => _openPlaylist(playlist),
                  child: _cover(playlist.artwork, 114, 114, radius: 15),
                ),
              ],
            ),
          ),
        );
        section('Songs for you', _Shelf.picks);
        for (final song in picks.take(6)) {
          row(song, picks);
        }
        section('More playlists', _Shelf.playlists);
        items.add(_grid(lists.skip(1).take(4).toList()));
      case PlayerStyle.press:
        items.add(
          Center(
            child: InkWell(
              onTap: () =>
                  _current == null ? _startSong(lead) : _openFullScreen(),
              onLongPress: () => _trackOptions(lead),
              child: Column(
                children: [
                  _discArt(
                    lead.artwork,
                    math.min(MediaQuery.sizeOf(context).width * .7, 290.0),
                    rotating: _current != null,
                  ),
                  const SizedBox(height: 16),
                  _line(
                    lead.title,
                    size: 36,
                    heading: true,
                    align: TextAlign.center,
                    lines: 2,
                    spacing: -1.4,
                  ),
                  _line(lead.artist, size: 14, color: _subtextColor),
                ],
              ),
            ),
          ),
        );
        if (_current != null) items.add(_timeline());
        items.add(
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _heart(lead),
              FilledButton.icon(
                onPressed: () => _startSong(lead),
                icon: Icon(
                  _current != null && _audio.playing
                      ? PhosphorIconsFill.pause
                      : PhosphorIconsFill.play,
                  size: 16,
                ),
                label: Text(
                  _current != null && _audio.playing ? 'Pause' : 'Listen',
                ),
              ),
              _action(
                'More options',
                PhosphorIconsRegular.dotsThree,
                () => _trackOptions(lead),
              ),
            ],
          ),
        );
        section('The collection', _Shelf.top);
        items.add(_rail(_effectiveTopHitsSongs, 132, _Tile.disc));
      case PlayerStyle.catalog:
        items.add(
          _CatalogTabs(
            tracks: [...hot, ...picks, ..._effectiveSpeedDialSongs],
            playlists: lists,
            row: (song, queue) => _trackRow(song, queue),
            albums: _grid,
            open: _openPlaylist,
            art: (url) => _cover(url, 46, 46, circle: true),
          ),
        );
        return Column(
          children: [
            ...items
                .take(items.length - 1)
                .map(
                  (w) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: w,
                  ),
                ),
            Expanded(child: items.last),
          ],
        );
      case PlayerStyle.stereo:
        items.add(
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (label, action) in <(String, VoidCallback)>[
                  ('Music', () => _selectShelf(_Shelf.trending)),
                  ('Playlists', _myPlaylists),
                  ('Liked', () => _navigate(_Destination.likes)),
                  ('Recent', () => _selectShelf(_Shelf.history)),
                ])
                  TextButton(
                    onPressed: action,
                    child: _line(
                      label,
                      color: label == 'Music' ? _palette.accent : _textColor,
                    ),
                  ),
              ],
            ),
          ),
        );
        section('Popular playlists', _Shelf.playlists);
        recordRail();
        section('On repeat', _Shelf.most);
        items.add(_rail(_effectiveMostPlayedSongs, 124, _Tile.disc));
      case PlayerStyle.flux:
        final tiles = <(String, String, VoidCallback)>[
          (
            _history.isEmpty ? 'Speed Dial' : 'Recently played',
            recent.first.artwork,
            () =>
                _selectShelf(_history.isEmpty ? _Shelf.speed : _Shelf.history),
          ),
          (
            'Favourites',
            _likedSongs.values.firstOrNull?.artwork ?? hot.first.artwork,
            () => _navigate(_Destination.likes),
          ),
          (
            'Most played',
            _effectiveMostPlayedSongs.first.artwork,
            () => _selectShelf(_Shelf.most),
          ),
          ('Playlists', lists.first.artwork, _myPlaylists),
          (
            'Top hits',
            _effectiveTopHitsSongs.first.artwork,
            () => _selectShelf(_Shelf.top),
          ),
          (
            'Offline',
            picks.first.artwork,
            () => _navigate(_Destination.offline),
          ),
        ];
        items.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int column = 0; column < 2; column++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        6,
                        column == 1 ? 28 : 0,
                        6,
                        0,
                      ),
                      child: Column(
                        children: [
                          for (int i = column; i < tiles.length; i += 2)
                            InkWell(
                              onTap: tiles[i].$3,
                              child: Column(
                                children: [
                                  AspectRatio(
                                    aspectRatio: i % 3 == 0 ? 1 : .86,
                                    child: _cover(
                                      tiles[i].$2,
                                      double.infinity,
                                      double.infinity,
                                      radius: i.isEven ? 7 : 18,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  _line(
                                    tiles[i].$1,
                                    size: 16,
                                    lines: 2,
                                    align: TextAlign.center,
                                  ),
                                  const SizedBox(height: 14),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      case PlayerStyle.live:
        items.add(_heroCover(lead, 245, artist: true));
        section('Popular songs', _Shelf.trending);
        for (final (index, song) in hot.take(5).indexed) {
          row(song, hot, index: index + 1);
        }
        section('Featured records', _Shelf.top);
        items.add(_rail(_effectiveTopHitsSongs, 115, _Tile.disc));
      case PlayerStyle.noir:
        items.add(_heroCover(lead, 352, monochrome: true));
        section('Essentials', _Shelf.trending);
        items.add(_rail(hot, 168, _Tile.poster));
        section(
          'From your rotation',
          _history.isEmpty ? _Shelf.speed : _Shelf.history,
        );
        for (final song in recent.take(4)) {
          row(song, recent);
        }
      case PlayerStyle.sunset:
        items.add(
          SizedBox(
            height: 182,
            child: PageView.builder(
              itemCount: hot.length,
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _heroCover(hot[i], 182),
              ),
            ),
          ),
        );
        section('TOP TRACKS', _Shelf.top);
        for (final song in _effectiveTopHitsSongs.take(6)) {
          row(song, _effectiveTopHitsSongs);
        }
      default:
        break;
    }
    if (s != PlayerStyle.mulberry) {
      section('For you', _Shelf.picks);
      items.add(_rail(picks, 124, _Tile.square));
    }
    if (s != PlayerStyle.stereo && s != PlayerStyle.mulberry) {
      section('Featured playlists', _Shelf.playlists);
      items.add(_grid(lists.take(4).toList()));
    }
    return ListView.builder(
      key: ValueKey(s),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      itemCount: items.length,
      itemBuilder: (_, i) => items[i],
    );
  }

  Widget _heroCover(
    Song song,
    double height, {
    bool artist = false,
    bool monochrome = false,
  }) {
    final art = _cover(
      song.artwork,
      double.infinity,
      double.infinity,
      radius: 0,
    );
    return InkWell(
      onTap: () => _startSong(song),
      onLongPress: () => _trackOptions(song),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_style.radius),
        child: SizedBox(
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (monochrome)
                ColorFiltered(colorFilter: _grayscale, child: art)
              else
                art,
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Color(0x44000000),
                      Color(0xf0000000),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 14,
                bottom: 16,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _line(
                            artist ? song.artist : song.title,
                            size: artist ? 21 : 24,
                            heading: true,
                            color: Colors.white,
                            lines: 2,
                          ),
                          _line(
                            artist ? song.title : song.artist,
                            color: Colors.white70,
                            size: 13,
                          ),
                        ],
                      ),
                    ),
                    _action(
                      'Play song',
                      PhosphorIconsFill.play,
                      () => _startSong(song),
                      fill: _palette.accent,
                      color: _palette.onAccent,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _discArt(
    String url,
    double size, {
    bool grooves = true,
    bool rotating = false,
  }) {
    final disc = SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (grooves)
            Positioned.fill(child: CustomPaint(painter: const _VinylPainter())),
          _cover(
            url,
            size * (grooves ? .46 : 1),
            size * (grooves ? .46 : 1),
            circle: true,
          ),
          Container(
            width: size * .08,
            height: size * .08,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black,
              border: Border.all(color: Colors.white70, width: 1.3),
            ),
          ),
        ],
      ),
    );
    return rotating ? _Turntable(playing: _audio.playing, child: disc) : disc;
  }

  Widget _editionMini(Song song) {
    final s = _style;
    final flux = s == PlayerStyle.flux;
    return Container(
      padding: EdgeInsets.all(flux ? 2 : 0),
      decoration: BoxDecoration(
        gradient: flux ? _editionGradient : null,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(flux ? 28 : 12),
        ),
      ),
      child: Material(
        color: _cardBg,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(flux ? 26 : 10),
        ),
        child: InkWell(
          key: const ValueKey('mini-player'),
          onTap: _openFullScreen,
          onLongPress: () => _trackOptions(song),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 6, 8),
                child: Row(
                  children: [
                    _cover(
                      song.artwork,
                      41,
                      41,
                      key: _miniArtKey,
                      circle:
                          s == PlayerStyle.catalog || s == PlayerStyle.press,
                      radius: 8,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _line(song.title, heading: true, size: 14),
                          _line(song.artist, size: 12, color: _subtextColor),
                        ],
                      ),
                    ),
                    if (s == PlayerStyle.catalog || flux)
                      _action(
                        'Previous',
                        PhosphorIconsFill.skipBack,
                        _previous,
                        size: 16,
                        box: 36,
                      ),
                    _buildPlayPauseButton(
                      iconSize: 20,
                      spinnerSize: 18,
                      strokeWidth: 2,
                      color: _palette.accent,
                      solid: true,
                    ),
                    if (s == PlayerStyle.stereo)
                      _heart(song)
                    else
                      _action(
                        'Next',
                        PhosphorIconsFill.skipForward,
                        _next,
                        size: 17,
                        box: 38,
                      ),
                  ],
                ),
              ),
              _progressBar(minHeight: 2),
            ],
          ),
        ),
      ),
    );
  }

  Widget _editionPlayer(Song song, BoxConstraints bounds) {
    final s = _style;
    final vinyl = s == PlayerStyle.press || s == PlayerStyle.stereo;
    final full =
        s == PlayerStyle.noir ||
        s == PlayerStyle.live ||
        s == PlayerStyle.sunset;
    final width = bounds.maxWidth;
    final size = math.min(
      width * (vinyl ? .88 : .78),
      math.max(166.0, bounds.maxHeight * .5),
    );
    final flux = s == PlayerStyle.flux;
    final panel = s == PlayerStyle.mulberry;
    final center = s != PlayerStyle.catalog && !full;
    final fg = full ? Colors.white : _textColor;
    Widget controls() {
      final gradient = s == PlayerStyle.sunset || panel;
      final accent = gradient
          ? Colors.white
          : s == PlayerStyle.live || s == PlayerStyle.stereo
          ? Colors.black
          : _palette.onAccent;
      final play = _buildPlayPauseButton(
        iconSize: 26,
        spinnerSize: 22,
        strokeWidth: 2,
        solid: true,
        color: accent,
      );
      Widget skip(bool next) => _action(
        next ? 'Next' : 'Previous',
        panel
            ? (next ? PhosphorIconsFill.fastForward : PhosphorIconsFill.rewind)
            : (next
                  ? PhosphorIconsFill.skipForward
                  : PhosphorIconsFill.skipBack),
        next ? _next : _previous,
        size: panel ? 30 : 22,
        color: panel || flux ? _palette.accent : fg,
        fill: s == PlayerStyle.press ? _borderColor : null,
        box: s == PlayerStyle.press ? 50 : 40,
      );
      final minimal = panel || s == PlayerStyle.press || s == PlayerStyle.live;
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          if (!minimal)
            _action(
              'Shuffle',
              PhosphorIconsRegular.shuffle,
              _toggleShuffle,
              color: _isShuffle ? _palette.accent : fg,
              box: 36,
            ),
          skip(false),
          Container(
            width: s == PlayerStyle.press ? 72 : 58,
            height: s == PlayerStyle.press ? 72 : 58,
            decoration: BoxDecoration(
              color: s == PlayerStyle.live || s == PlayerStyle.stereo
                  ? Colors.white
                  : _palette.accent,
              shape: BoxShape.circle,
              gradient: gradient ? _editionGradient : null,
            ),
            child: play,
          ),
          skip(true),
          if (!minimal)
            _action(
              'Repeat',
              _repeatMode == PlaybackRepeatMode.one
                  ? PhosphorIconsRegular.repeatOnce
                  : PhosphorIconsRegular.repeat,
              _toggleRepeatMode,
              color: _repeatMode == PlaybackRepeatMode.off
                  ? fg
                  : _palette.accent,
              box: 36,
            ),
        ],
      );
    }

    Widget labels() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Column(
        crossAxisAlignment: center
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: _line(
              song.title,
              heading: true,
              lines: 2,
              size: s == PlayerStyle.press
                  ? 36
                  : full
                  ? 29
                  : 23,
              align: center ? TextAlign.center : TextAlign.left,
              color: fg,
              spacing: s == PlayerStyle.press ? -1.3 : null,
            ),
          ),
          const SizedBox(height: 4),
          _line(
            song.artist,
            lines: 2,
            size: 14,
            color: fg.withValues(alpha: .76),
            align: center ? TextAlign.center : TextAlign.left,
          ),
        ],
      ),
    );
    if (full) {
      final art = _cover(
        song.artwork,
        double.infinity,
        double.infinity,
        key: _playerArtKey,
        radius: 0,
      );
      final sunset = s == PlayerStyle.sunset;
      return ClipRRect(
        borderRadius: BorderRadius.circular(_isLight ? 22 : 0),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (s == PlayerStyle.noir)
              ColorFiltered(colorFilter: _grayscale, child: art)
            else
              art,
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black12,
                    Colors.black26,
                    Colors.black.withValues(alpha: sunset ? .99 : .86),
                  ],
                  stops: [0, sunset ? .32 : .47, 1],
                ),
              ),
            ),
            _playerScroll(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: bounds.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    labels(),
                    if (s == PlayerStyle.live) controls(),
                    if (s == PlayerStyle.live || sunset)
                      _graphicSeek(sunset)
                    else
                      _photoSeek(),
                    if (s != PlayerStyle.live) controls(),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    final art = KeyedSubtree(
      key: _playerArtKey,
      child: vinyl
          ? _discArt(
              song.artwork,
              size,
              grooves: s == PlayerStyle.press,
              rotating: true,
            )
          : _cover(song.artwork, size, size, radius: flux ? 30 : s.radius),
    );
    Widget playerArt() {
      if (s == PlayerStyle.stereo) {
        final next = _upcomingQueue.firstOrNull;
        return SizedBox(
          height: size,
          width: width,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (next != null)
                Positioned(
                  left: width * .94,
                  child: GestureDetector(
                    onTap: _next,
                    child: _discArt(next.artwork, size * .78, grooves: false),
                  ),
                ),
              Positioned(
                left: width * .035,
                child: Container(
                  padding: EdgeInsets.all(size * .15),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black,
                    border: Border.all(color: Colors.white70, width: 2),
                  ),
                  child: SizedBox.square(
                    dimension: size * .62,
                    child: FittedBox(child: art),
                  ),
                ),
              ),
            ],
          ),
        );
      }
      if (flux) {
        return Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            gradient: _editionGradient,
            borderRadius: BorderRadius.circular(33),
          ),
          child: art,
        );
      }
      return art;
    }

    return _playerScroll(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: bounds.maxHeight),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            const SizedBox(height: 8),
            playerArt(),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: panel ? _cardBg : null,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(36),
                ),
              ),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  if (panel)
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _borderColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  labels(),
                  _timeline(),
                  const SizedBox(height: 8),
                  controls(),
                  if (panel || s == PlayerStyle.press || s == PlayerStyle.live)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _action(
                          'Shuffle',
                          PhosphorIconsRegular.shuffle,
                          _toggleShuffle,
                          color: _isShuffle ? _palette.accent : _subtextColor,
                        ),
                        _action(
                          'Add to Playlist',
                          PhosphorIconsRegular.playlist,
                          () => _myPlaylists(song),
                          color: _palette.accent,
                        ),
                        _action(
                          'Repeat',
                          _repeatMode == PlaybackRepeatMode.one
                              ? PhosphorIconsRegular.repeatOnce
                              : PhosphorIconsRegular.repeat,
                          _toggleRepeatMode,
                          color: _repeatMode == PlaybackRepeatMode.off
                              ? _subtextColor
                              : _palette.accent,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photoSeek() => _playhead(
    (position, total, fraction) => Slider(
      value: fraction,
      activeColor: Colors.white,
      inactiveColor: Colors.white30,
      onChanged: total > Duration.zero ? (v) => _audio.seek(total * v) : null,
    ),
  );

  Widget _graphicSeek(bool curves) => _playhead(
    (position, total, fraction) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
      child: Column(
        children: [
          CustomPaint(
            painter: _MusicTrace(fraction, curves),
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 0,
                thumbColor: Colors.white,
                overlayColor: Colors.white12,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              ),
              child: Slider(
                padding: EdgeInsets.symmetric(vertical: curves ? 35 : 24),
                value: fraction,
                onChanged: total > Duration.zero
                    ? (v) => _audio.seek(total * v)
                    : null,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _line(_time(position), size: 12, color: Colors.white70),
              _line(_time(total), size: 12, color: Colors.white70),
            ],
          ),
        ],
      ),
    ),
  );
}

const _grayscale = ColorFilter.matrix([
  .2126,
  .7152,
  .0722,
  0,
  0,
  .2126,
  .7152,
  .0722,
  0,
  0,
  .2126,
  .7152,
  .0722,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
]);

class _MusicTrace extends CustomPainter {
  const _MusicTrace(this.fraction, this.curves);
  final double fraction;
  final bool curves;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (!curves) {
      pen.strokeWidth = 3;
      for (double x = 1; x < size.width; x += 6) {
        final h =
            4 + math.sin(x * .67).abs() * 11 + math.cos(x * .1).abs() * 21;
        pen.color = x < size.width * fraction
            ? const Color(0xffff3165)
            : Colors.white38;
        canvas.drawLine(
          Offset(x, size.height - 3),
          Offset(x, size.height - 3 - h),
          pen,
        );
      }
      return;
    }
    for (int i = 2; i >= 0; i--) {
      pen.strokeWidth = i == 0 ? 2 : 1;
      pen.color = Colors.white12;
      if (i == 0) {
        pen.shader = const LinearGradient(
          colors: [Color(0xffffab51), Color(0xffff459d), Colors.white],
        ).createShader(Offset.zero & size);
      }
      final path = Path();
      for (double x = 0; x <= size.width; x++) {
        final y =
            size.height / 2 +
            math.sin(2 * math.pi * x / size.width + i * 2.2) *
                size.height *
                (.16 + .08 * i);
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(_MusicTrace old) =>
      fraction != old.fraction || curves != old.curves;
}

class _Turntable extends StatefulWidget {
  const _Turntable({required this.playing, required this.child});
  final bool playing;
  final Widget child;
  @override
  State<_Turntable> createState() => _TurntableState();
}

class _TurntableState extends State<_Turntable>
    with SingleTickerProviderStateMixin {
  late final _motor = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  );
  @override
  void initState() {
    super.initState();
    if (widget.playing) _motor.repeat();
  }

  @override
  void didUpdateWidget(_Turntable old) {
    super.didUpdateWidget(old);
    if (old.playing != widget.playing) {
      if (widget.playing) {
        _motor.repeat();
      } else {
        _motor.stop();
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      RotationTransition(turns: _motor, child: widget.child);
  @override
  void dispose() {
    _motor.dispose();
    super.dispose();
  }
}

class _VinylPainter extends CustomPainter {
  const _VinylPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final pen = Paint()
      ..shader = const SweepGradient(
        colors: [
          Color(0xff050505),
          Color(0xff39393d),
          Color(0xff111114),
          Color(0xff020202),
          Color(0xff29292c),
          Color(0xff080808),
          Color(0xff050505),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawCircle(c, c.dx, pen);
    pen
      ..shader = null
      ..color = const Color(0x1cffffff)
      ..strokeWidth = .7
      ..style = PaintingStyle.stroke;
    for (double radius = c.dx * .46; radius < c.dx; radius += 2.75) {
      canvas.drawCircle(c, radius, pen);
    }
  }

  @override
  bool shouldRepaint(_VinylPainter old) => false;
}

class _CatalogTabs extends StatelessWidget {
  const _CatalogTabs({
    required this.tracks,
    required this.playlists,
    required this.row,
    required this.albums,
    required this.open,
    required this.art,
  });
  final List<Song> tracks;
  final List<Playlist> playlists;
  final Widget Function(Song, List<Song>) row;
  final Widget Function(List<Playlist>) albums;
  final ValueChanged<Playlist> open;
  final Widget Function(String) art;

  @override
  Widget build(BuildContext context) {
    final artists = <String, List<Song>>{};
    final records = <String, List<Song>>{};
    for (final track in tracks) {
      artists.putIfAbsent(track.artist, () => []).add(track);
      if (track.album.isNotEmpty) {
        records.putIfAbsent(track.album, () => []).add(track);
      }
    }
    final list = [
      for (final entry in records.entries)
        Playlist(
          id: 'record_${entry.value.first.id}',
          title: entry.key,
          artwork: entry.value.first.artwork,
          type: 'ALBUM',
          songs: entry.value,
        ),
    ];
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelPadding: EdgeInsets.symmetric(horizontal: 12),
            tabs: [
              Tab(text: 'Songs'),
              Tab(text: 'Albums'),
              Tab(text: 'Artists'),
              Tab(text: 'Playlists'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: tracks.length,
                  itemBuilder: (_, i) => row(tracks[i], tracks),
                ),
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [albums(list)],
                ),
                ListView(
                  children: [
                    for (final entry in artists.entries)
                      ListTile(
                        leading: art(entry.value.first.artwork),
                        title: Text(
                          entry.key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => open(
                          Playlist(
                            id: 'artist_${entry.value.first.id}',
                            title: entry.key,
                            artwork: entry.value.first.artwork,
                            songs: entry.value,
                            type: 'ARTIST',
                          ),
                        ),
                      ),
                  ],
                ),
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [albums(playlists)],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
