part of '../main.dart';

enum _Shelf {
  all('All'),
  speed('Speed Dial'),
  trending('Trending'),
  picks('For You'),
  most('Most Played'),
  top('Top Hits'),
  playlists('Featured Playlists'),
  history('Recently Played');

  const _Shelf(this.title);
  final String title;
}

enum _Destination {
  home('Home', PhosphorIconsRegular.house, PhosphorIconsFill.house),
  search(
    'Search',
    PhosphorIconsRegular.magnifyingGlass,
    PhosphorIconsFill.magnifyingGlass,
  ),
  likes('Liked', PhosphorIconsRegular.heart, PhosphorIconsFill.heart),
  offline(
    'Offline',
    PhosphorIconsRegular.folderSimple,
    PhosphorIconsFill.folderSimple,
  ),
  profile(
    'Library',
    PhosphorIconsRegular.userCircle,
    PhosphorIconsFill.userCircle,
  ),
  settings('Settings', PhosphorIconsRegular.gearSix, PhosphorIconsFill.gearSix);

  const _Destination(this.title, this.icon, this.active);
  final String title;
  final IconData icon, active;
}

extension _StyleLibrary on _SonixHomeState {
  List<Song> _songs(_Shelf shelf) => switch (shelf) {
    _Shelf.speed => _effectiveSpeedDialSongs,
    _Shelf.trending => _effectiveTrendingSongs,
    _Shelf.picks => _effectiveSuggestedSongs,
    _Shelf.most => _effectiveMostPlayedSongs,
    _Shelf.top => _effectiveTopHitsSongs,
    _Shelf.history => _history,
    _ => const [],
  };

  Widget _line(
    String text, {
    double size = 14,
    Color? color,
    FontWeight? weight,
    bool heading = false,
    int lines = 1,
    TextAlign? align,
    double? spacing,
  }) => Text(
    text,
    maxLines: lines,
    overflow: TextOverflow.ellipsis,
    textAlign: align,
    style: TextStyle(
      fontSize: size,
      color: color ?? _textColor,
      letterSpacing: spacing ?? (heading ? -.5 : 0),
      fontWeight: weight ?? (heading ? _style.weight : FontWeight.w500),
      fontFamily: heading ? _style.titleFont : _style.font,
    ),
  );

  Widget _action(
    String label,
    IconData icon,
    VoidCallback? call, {
    Color? color,
    Color? fill,
    double size = 21,
    double box = 42,
    bool outline = false,
  }) => IconButton(
    tooltip: label,
    onPressed: call,
    style: IconButton.styleFrom(
      padding: EdgeInsets.zero,
      minimumSize: Size.square(box),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: fill,
      foregroundColor: color ?? _textColor,
      side: outline ? BorderSide(color: _borderColor) : null,
    ),
    icon: Icon(icon, size: size),
  );

  Widget _cover(
    String url,
    double w,
    double h, {
    double? radius,
    bool circle = false,
    Key? key,
  }) => ClipRRect(
    key: key,
    borderRadius: BorderRadius.circular(circle ? 999 : radius ?? _style.radius),
    child: ColoredBox(
      color: _cardBg,
      child: url.isEmpty
          ? _fallbackArtWidget(w, h)
          : _art(url, width: w, height: h),
    ),
  );

  Widget _frost(
    Widget child, {
    double radius = 30,
    Color? color,
    bool border = true,
  }) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      child: Container(
        decoration: BoxDecoration(
          color:
              color ??
              (_isLight ? Colors.white70 : Colors.white.withValues(alpha: .09)),
          borderRadius: BorderRadius.circular(radius),
          border: border ? Border.all(color: _borderColor) : null,
        ),
        child: child,
      ),
    ),
  );

  Widget _heart(Song song, {Color? fill, Color? color}) {
    final liked = _likedSongs.containsKey(song.id);
    return _action(
      liked ? 'Unlike' : 'Like',
      liked ? PhosphorIconsFill.heart : PhosphorIconsRegular.heart,
      () => _toggleLike(song),
      fill: fill,
      color: liked
          ? (_style == PlayerStyle.pulse && !_isLight
                ? const Color(0xffdeb4ed)
                : _style == PlayerStyle.linen
                ? Colors.redAccent
                : _palette.accent)
          : color,
    );
  }

  void _startSong(Song song) {
    if (_current?.id == song.id) {
      _togglePlayPause();
    } else {
      _playSongForSuggestionMode(song);
    }
  }

  Widget _styledLibrary() {
    final offline = !widget.hasInternet;
    final blockedByOffline = offline && !_viewingOfflineSongs;
    final searching =
        !_homeMode &&
        _openedPlaylist == null &&
        !_viewingLikedSongs &&
        !_viewingOfflineSongs;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Container(
      decoration: BoxDecoration(gradient: _style.backdrop(_isLight)),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                if (searching && !blockedByOffline) _searchHeader(),
                Expanded(
                  child: blockedByOffline
                      ? const NoInternetScreen(embedded: true)
                      : _openedPlaylist != null ||
                            _viewingLikedSongs ||
                            _viewingOfflineSongs
                      ? _collection()
                      : searching
                      ? _searchPage()
                      : _styledHome(),
                ),
                if (!keyboard) ...[
                  if (_current != null) _draggableMini(_current!),
                  if (offline ||
                      (_style != PlayerStyle.mono &&
                          _style != PlayerStyle.catalog &&
                          _style != PlayerStyle.flux))
                    SlideTransition(
                      position: Tween(
                        begin: Offset.zero,
                        end: const Offset(0, 1.6),
                      ).animate(_playerProgress),
                      child: _dock(),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dock() {
    final s = _style;
    final grouped = s == PlayerStyle.grove;
    final pulse = s == PlayerStyle.pulse;
    final labels =
        s == PlayerStyle.mulberry ||
        s == PlayerStyle.stereo ||
        pulse ||
        s == PlayerStyle.linen ||
        s == PlayerStyle.vault ||
        s == PlayerStyle.backstage;
    final raised = s.glass || s == PlayerStyle.bloom;
    final offline = !widget.hasInternet;
    final selected = offline
        ? (_viewingOfflineSongs ? _Destination.offline : _Destination.home)
        : _viewingLikedSongs
        ? _Destination.likes
        : _viewingOfflineSongs
        ? _Destination.offline
        : !_homeMode
        ? _Destination.search
        : _Destination.home;
    final items = offline
        ? [
            _Destination.home,
            _Destination.offline,
            _Destination.profile,
            _Destination.settings,
          ]
        : switch (s) {
      PlayerStyle.mulberry || PlayerStyle.stereo => [
        _Destination.home,
        _Destination.profile,
        _Destination.search,
        _Destination.settings,
      ],
      PlayerStyle.sunset => [
        _Destination.home,
        _Destination.likes,
        _Destination.search,
      ],
      PlayerStyle.violet => [
        _Destination.home,
        _Destination.search,
        _Destination.profile,
        _Destination.settings,
      ],
      PlayerStyle.grove => [
        _Destination.home,
        _Destination.offline,
        _Destination.likes,
        _Destination.profile,
      ],
      PlayerStyle.bloom => [
        _Destination.home,
        _Destination.search,
        _Destination.likes,
        _Destination.profile,
      ],
      PlayerStyle.backstage || PlayerStyle.vault => [
        _Destination.home,
        _Destination.search,
        _Destination.profile,
      ],
      PlayerStyle.orbit || PlayerStyle.pulse => [
        _Destination.home,
        _Destination.likes,
        _Destination.offline,
        _Destination.search,
      ],
      PlayerStyle.prism => [
        _Destination.home,
        _Destination.offline,
        _Destination.search,
        _Destination.likes,
        _Destination.settings,
      ],
      _ => [
        _Destination.home,
        _Destination.search,
        _Destination.likes,
        _Destination.offline,
      ],
    };
    Widget item(_Destination dest) {
      final active = dest == selected;
      final highlighted =
          active && (s == PlayerStyle.prism || s == PlayerStyle.violet);
      final text = labels || (grouped && active);
      final color = highlighted
          ? (s == PlayerStyle.violet ? Colors.white : _palette.onAccent)
          : active
          ? (s.edition || s == PlayerStyle.vault || s == PlayerStyle.bloom
                ? _palette.accent
                : _textColor)
          : _subtextColor;
      final icon = Icon(
        active ? dest.active : dest.icon,
        size: labels ? 21 : 24,
        color: color,
      );
      final name = _line(dest.title, size: 10, color: color);
      return Expanded(
        flex: grouped && active ? 2 : 1,
        child: Semantics(
          selected: active,
          button: true,
          child: Tooltip(
            message: dest.title,
            child: InkWell(
              onTap: () => _navigate(dest),
              borderRadius: BorderRadius.circular(30),
              child: Center(
                child: Container(
                  height: labels ? 50 : 44,
                  width: grouped && active
                      ? 94
                      : labels
                      ? 72
                      : 44,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    gradient: highlighted && s == PlayerStyle.violet
                        ? _violetGradient
                        : null,
                    color: highlighted
                        ? _palette.accent
                        : grouped && active
                        ? _borderColor
                        : null,
                  ),
                  child: grouped && active
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            icon,
                            const SizedBox(width: 4),
                            Flexible(child: name),
                          ],
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [icon, if (text) name],
                        ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final bar = SizedBox(
      height: labels ? 62 : 56,
      child: Row(
        children: [
          for (final dest in items) ...[
            if (!offline &&
                (pulse || s == PlayerStyle.orbit) &&
                dest == _Destination.offline)
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _palette.accent,
                  gradient: pulse
                      ? null
                      : const SweepGradient(
                          colors: [
                            Color(0xff9da5ff),
                            Color(0xff6f369d),
                            Color(0xffffbafa),
                            Color(0xff9da5ff),
                          ],
                        ),
                ),
                child: _action(
                  'Jarvis',
                  PhosphorIconsFill.microphone,
                  _listen,
                  color: pulse ? _palette.onAccent : Colors.white,
                  size: 25,
                ),
              ),
            item(dest),
          ],
        ],
      ),
    );
    return Padding(
      padding: raised
          ? const EdgeInsets.fromLTRB(14, 6, 14, 10)
          : EdgeInsets.zero,
      child: s.glass
          ? Row(
              children: [
                Expanded(
                  child: _frost(
                    bar,
                    color: s == PlayerStyle.orbit && !_isLight
                        ? const Color(0xaa161228)
                        : null,
                  ),
                ),
                if (!offline && grouped) ...[
                  const SizedBox(width: 8),
                  _frost(
                    _action(
                      'Search',
                      PhosphorIconsRegular.magnifyingGlass,
                      () => _navigate(_Destination.search),
                      box: 52,
                    ),
                  ),
                ],
              ],
            )
          : Container(
              decoration: BoxDecoration(
                color: s == PlayerStyle.encore || pulse ? _bg : _cardBg,
                borderRadius: BorderRadius.circular(raised ? 22 : 0),
              ),
              child: bar,
            ),
    );
  }

  Widget _miniPlayer(Song song) {
    final s = _style;
    if (s.edition) return _editionMini(song);
    final black = s == PlayerStyle.linen && _isLight;
    final color = black ? Colors.white : _textColor;
    final r = s == PlayerStyle.pulse ? 32.0 : s.radius;
    final contents = InkWell(
      key: const ValueKey('mini-player'),
      onTap: _openFullScreen,
      onLongPress: () => _trackOptions(song),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            _cover(
              song.artwork,
              46,
              46,
              key: _miniArtKey,
              radius: math.min(r, 15),
              circle: s == PlayerStyle.orbit,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _line(song.title, heading: true, color: color),
                  _line(
                    song.artist,
                    size: 12,
                    color: color.withValues(alpha: .7),
                  ),
                  const SizedBox(height: 5),
                  _progressBar(minHeight: 2),
                ],
              ),
            ),
            if (MediaQuery.sizeOf(context).width >= 360 &&
                s != PlayerStyle.violet)
              _heart(song, color: color),
            _buildPlayPauseButton(
              iconSize: 22,
              spinnerSize: 18,
              strokeWidth: 2,
              solid: true,
              color: color,
            ),
            if (s != PlayerStyle.violet)
              _action(
                'Next',
                PhosphorIconsFill.skipForward,
                _next,
                color: color,
                box: 36,
              ),
          ],
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(black ? 0 : 12, 6, black ? 0 : 12, 4),
      child: s.glass
          ? _frost(contents, radius: r)
          : Container(
              decoration: BoxDecoration(
                color: black ? Colors.black : _cardBg,
                borderRadius: BorderRadius.circular(black ? 0 : r),
                gradient: s == PlayerStyle.encore && !_isLight
                    ? const LinearGradient(
                        colors: [Color(0xff1f1e23), Color(0xff523321)],
                      )
                    : null,
              ),
              child: contents,
            ),
    );
  }

  Widget _top() {
    final s = _style;
    final name = _userProfile?.name.trim().split(RegExp(r'\s+')).first;
    final first = name == null || name.isEmpty ? 'Sonix Music' : name;
    final circle =
        s == PlayerStyle.grove ||
        s == PlayerStyle.prism ||
        s == PlayerStyle.linen;
    final fill = circle ? _cardBg : null;
    final avatar = _action(
      'Library',
      PhosphorIconsRegular.user,
      _openUserMenu,
      fill: _cardBg,
      outline: true,
    );
    final mic = _action(
      'Jarvis',
      PhosphorIconsRegular.microphone,
      _listen,
      fill: fill,
    );
    final find = _action(
      'Search',
      PhosphorIconsRegular.magnifyingGlass,
      () => _navigate(_Destination.search),
      fill: fill,
    );
    final title = switch (s) {
      PlayerStyle.grove => 'Hello $first!',
      PlayerStyle.linen => 'My Soundwaves',
      PlayerStyle.pulse => 'Discover',
      PlayerStyle.orbit => 'Listen now',
      PlayerStyle.bloom =>
        _likedSongs.isEmpty ? 'Trending songs' : 'Favorite songs',
      PlayerStyle.vault => 'My Music',
      PlayerStyle.encore => 'Welcome Back',
      _ => 'Sonix Music',
    };
    final inlineTitle =
        s != PlayerStyle.prism &&
        s != PlayerStyle.mono &&
        s != PlayerStyle.violet &&
        s != PlayerStyle.backstage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (!inlineTitle || s == PlayerStyle.encore) ...[
              if (s == PlayerStyle.backstage)
                _action('Library', PhosphorIconsRegular.list, _openUserMenu)
              else
                avatar,
              const SizedBox(width: 10),
            ],
            if (inlineTitle)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (s == PlayerStyle.bloom || s == PlayerStyle.encore)
                      _line(
                        s == PlayerStyle.bloom
                            ? 'Listen to your'
                            : 'Hello $first,',
                        color: _subtextColor,
                      ),
                    _line(
                      title,
                      heading: true,
                      size: s == PlayerStyle.encore
                          ? 18
                          : s == PlayerStyle.vault
                          ? 23
                          : s == PlayerStyle.linen
                          ? 26
                          : 30,
                      color: s == PlayerStyle.pulse ? _palette.accent : null,
                      lines: 2,
                    ),
                  ],
                ),
              )
            else if (s == PlayerStyle.violet)
              Expanded(child: _filters(compact: true))
            else
              const Spacer(),
            if (s != PlayerStyle.pulse && s != PlayerStyle.orbit) mic,
            if (s == PlayerStyle.mono ||
                s == PlayerStyle.prism ||
                s == PlayerStyle.vault ||
                s == PlayerStyle.backstage)
              find,
            if (s == PlayerStyle.prism)
              _action(
                'Liked Songs',
                PhosphorIconsRegular.heart,
                () => _navigate(_Destination.likes),
                fill: fill,
              ),
            if (inlineTitle && s != PlayerStyle.encore) avatar,
            if (s == PlayerStyle.backstage)
              _action('Settings', PhosphorIconsRegular.gearSix, _openSettings),
          ],
        ),
        if (s == PlayerStyle.prism || s == PlayerStyle.mono) ...[
          const SizedBox(height: 22),
          if (s == PlayerStyle.mono)
            _line('Music made for', size: 21, color: _subtextColor),
          _line(
            s == PlayerStyle.prism ? 'Hi, $first' : _userProfile?.name ?? first,
            heading: true,
            size: 34,
          ),
          if (s == PlayerStyle.mono) Divider(height: 30, color: _subtextColor),
        ],
        if (s == PlayerStyle.bloom) ...[
          const SizedBox(height: 18),
          InkWell(
            onTap: () => _navigate(_Destination.search),
            child: Container(
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(18),
              ),
              padding: const EdgeInsets.all(15),
              child: Row(
                children: [
                  Icon(
                    PhosphorIconsRegular.magnifyingGlass,
                    color: _subtextColor,
                    size: 19,
                  ),
                  const SizedBox(width: 12),
                  _line('Search', color: _subtextColor),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _filters({bool compact = false}) {
    final s = _style;
    final list = compact
        ? [_Shelf.all, _Shelf.trending, _Shelf.top]
        : [
            _Shelf.all,
            _Shelf.speed,
            _Shelf.trending,
            _Shelf.top,
            _Shelf.most,
            _Shelf.picks,
            _Shelf.playlists,
          ];
    return SizedBox(
      height: compact ? 38 : 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final shelf = list[i];
          final on = shelf == _shelf;
          final tab = s == PlayerStyle.backstage;
          return Semantics(
            selected: on,
            button: true,
            child: InkWell(
              onTap: () => _selectShelf(shelf),
              child: Container(
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(horizontal: compact ? 11 : 16),
                decoration: BoxDecoration(
                  color: tab
                      ? null
                      : on
                      ? _palette.accent
                      : _cardBg,
                  gradient: on && compact
                      ? _violetGradient
                      : on && s == PlayerStyle.encore
                      ? _goldGradient
                      : null,
                  border: compact ? Border.all(color: _borderColor) : null,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: _line(
                  shelf.title,
                  heading: true,
                  spacing: 0,
                  size: compact ? 12 : 15,
                  color: tab
                      ? (on ? _textColor : _palette.accent)
                      : on
                      ? (compact
                            ? Colors.white
                            : s == PlayerStyle.encore
                            ? Colors.black
                            : _palette.onAccent)
                      : _textColor,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _styledHome() {
    final s = _style;
    final filter = _shelf != _Shelf.all;
    if (s.edition && !filter) return _editionHome();
    final chips =
        s == PlayerStyle.prism ||
        s == PlayerStyle.backstage ||
        s == PlayerStyle.encore;
    final history = _history.isNotEmpty ? _Shelf.history : _Shelf.speed;
    final sections = <_Shelf>{
      _Shelf.speed,
      _Shelf.trending,
      _Shelf.picks,
      _Shelf.most,
      _Shelf.top,
      _Shelf.playlists,
      if (_history.isNotEmpty) _Shelf.history,
    };
    final items = <Widget>[];
    void rail(
      _Shelf shelf, {
      String? title,
      _Tile mode = _Tile.square,
      double w = 132,
    }) {
      sections.remove(shelf);
      final songs = _songs(shelf);
      if (songs.isEmpty) return;
      items.add(_sectionTitle(shelf, title));
      items.add(_rail(songs, w, mode));
    }

    void playlistGrid({int? limit}) {
      sections.remove(_Shelf.playlists);
      final lists = _effectiveFeaturedPlaylists;
      if (lists.isEmpty) return;
      items.add(_sectionTitle(_Shelf.playlists, null));
      items.add(_grid(lists.take(limit ?? lists.length).toList()));
    }

    items.add(_top());
    if (_noticeVisible && AppConstants.noticeContent.trim().isNotEmpty) {
      items.add(_notice());
    }
    if (chips && (filter || s != PlayerStyle.encore)) {
      items.add(const SizedBox(height: 18));
      items.add(_filters());
    }
    if (filter) {
      items.add(_sectionTitle(_shelf, null, back: true));
      if (_shelf == _Shelf.playlists) {
        items.add(_grid(_effectiveFeaturedPlaylists));
      } else {
        final songs = _songs(_shelf);
        if (songs.isNotEmpty) {
          items.add(_playActions(songs));
          items.addAll(songs.map((song) => _trackRow(song, songs)));
        } else {
          items.add(
            _line('Your listening history is empty.', color: _subtextColor),
          );
        }
      }
    } else {
      switch (s) {
        case PlayerStyle.violet:
          items.add(const SizedBox(height: 16));
          items.add(_shortcuts());
          rail(_Shelf.trending, title: 'Trending for you', w: 130);
          rail(_Shelf.picks, title: 'Recommended for today');
        case PlayerStyle.grove:
          rail(
            _Shelf.trending,
            title: 'Trending now',
            mode: _Tile.poster,
            w: 245,
          );
          rail(_Shelf.most, title: 'Popular songs', mode: _Tile.poster, w: 155);
        case PlayerStyle.linen:
          items.add(_spotlight(_effectiveTrendingSongs.first, light: true));
          rail(_Shelf.most, title: 'On Repeat', w: 84, mode: _Tile.small);
          items.add(_sectionTitle(_Shelf.picks, 'Picked For You'));
          items.add(
            _pairs(
              _effectiveSuggestedSongs.take(4).map(_pastel).toList(),
              gap: 10,
            ),
          );
          sections.remove(_Shelf.picks);
        case PlayerStyle.pulse:
          rail(_Shelf.trending, w: 145);
          items.add(_sectionTitle(history, null));
          items.addAll(
            _songs(
              history,
            ).take(6).map((song) => _trackRow(song, _songs(history))),
          );
          sections.remove(history);
        case PlayerStyle.orbit:
          rail(_Shelf.trending, title: 'In rotation', mode: _Tile.disc, w: 158);
          items.add(_sectionTitle(_Shelf.picks, 'Made for you'));
          items.addAll(
            _effectiveSuggestedSongs.map(
              (song) => _trackRow(song, _effectiveSuggestedSongs),
            ),
          );
          sections.remove(_Shelf.picks);
        case PlayerStyle.prism:
          items.add(_sectionTitle(_Shelf.trending, 'Curated & trending'));
          items.add(_spotlight(_effectiveTrendingSongs.first));
          sections.remove(_Shelf.trending);
          items.add(_sectionTitle(_Shelf.playlists, 'Top playlists'));
          items.addAll(_effectiveFeaturedPlaylists.take(5).map(_playlistEntry));
          sections.remove(_Shelf.playlists);
        case PlayerStyle.bloom:
          items.add(const SizedBox(height: 20));
          final favs = _likedSongs.values.toList();
          items.add(
            _rail(
              favs.isEmpty ? _effectiveTrendingSongs : favs,
              193,
              _Tile.tag,
            ),
          );
          rail(history, w: 64, mode: _Tile.small);
          if (favs.isEmpty) sections.remove(_Shelf.trending);
        case PlayerStyle.encore:
          items.add(const SizedBox(height: 24));
          items.add(_discover());
          items.add(const SizedBox(height: 24));
          items.add(
            _line('CATEGORIES', size: 13, spacing: 1.6, color: _subtextColor),
          );
          items.add(const SizedBox(height: 12));
          items.add(_filters());
          rail(history, w: 160, mode: _Tile.ticket);
        case PlayerStyle.mono:
          rail(_Shelf.picks, title: 'For you', w: 120);
          rail(_Shelf.top, w: 120);
          rail(history, title: 'Jump back in', w: 120);
        case PlayerStyle.vault:
          items.add(const SizedBox(height: 22));
          items.add(_folders());
          playlistGrid(limit: 6);
        case PlayerStyle.backstage:
          items.add(const SizedBox(height: 12));
          items.add(_backstageHero());
          items.add(_sectionTitle(_Shelf.top, 'Top'));
          items.addAll(
            _effectiveTopHitsSongs
                .take(5)
                .map((song) => _trackRow(song, _effectiveTopHitsSongs)),
          );
          sections.remove(_Shelf.top);
        default:
          break;
      }
      for (final shelf in sections.toList()) {
        if (shelf == _Shelf.playlists) {
          playlistGrid(limit: 4);
        } else {
          rail(
            shelf,
            w: s == PlayerStyle.mono ? 120 : 135,
            mode: s == PlayerStyle.orbit ? _Tile.disc : _Tile.square,
          );
        }
      }
    }
    return ListView.builder(
      key: ValueKey((s, _shelf)),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
      itemCount: items.length,
      itemBuilder: (_, index) => items[index],
    );
  }

  Widget _sectionTitle(_Shelf shelf, String? title, {bool back = false}) {
    final s = _style;
    final heading = title ?? shelf.title;
    final small = s == PlayerStyle.encore;
    return Padding(
      padding: EdgeInsets.only(top: back ? 12 : 22, bottom: 10),
      child: Row(
        children: [
          if (back)
            _action(
              'All music',
              PhosphorIconsRegular.arrowLeft,
              () => _selectShelf(_Shelf.all),
            ),
          Expanded(
            child: _line(
              small ? heading.toUpperCase() : heading,
              heading: !small,
              spacing: small ? 1.5 : null,
              color: small ? _subtextColor : null,
              size: small
                  ? 14
                  : s == PlayerStyle.violet
                  ? 18
                  : s == PlayerStyle.prism
                  ? 22
                  : 20,
            ),
          ),
          if (shelf == _Shelf.history && _history.isNotEmpty)
            _action(
              'Clear history',
              PhosphorIconsRegular.trash,
              _clearHistory,
              size: 17,
              box: 36,
            ),
          if (!back)
            InkWell(
              onTap: () => _selectShelf(shelf),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                child: _line(
                  s == PlayerStyle.violet ? 'Show all' : 'See all',
                  color: _subtextColor,
                  size: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pairs(List<Widget> tiles, {double gap = 12}) => Column(
    children: [
      for (int i = 0; i < tiles.length; i += 2) ...[
        if (i > 0) SizedBox(height: gap),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: tiles[i]),
            SizedBox(width: gap),
            Expanded(
              child: i + 1 < tiles.length
                  ? tiles[i + 1]
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ],
    ],
  );

  Widget _shortcuts() {
    Widget tile(
      Widget art,
      String title,
      VoidCallback tap, [
      VoidCallback? hold,
    ]) => InkWell(
      onLongPress: hold,
      onTap: tap,
      child: Container(
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: _borderColor),
        ),
        padding: const EdgeInsets.all(3),
        child: Row(
          children: [
            art,
            const SizedBox(width: 7),
            Expanded(child: _line(title, size: 11.5, lines: 2)),
          ],
        ),
      ),
    );
    return _pairs([
      tile(
        Container(
          width: 45,
          height: 45,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            gradient: const LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [Color(0xff6564ef), Color(0xff63f5c9)],
            ),
          ),
          child: const Icon(PhosphorIconsFill.heart, size: 21),
        ),
        'Favorite Songs',
        () => _navigate(_Destination.likes),
      ),
      for (final song in _effectiveSpeedDialSongs.take(5))
        tile(
          _cover(song.artwork, 45, 45, radius: 6),
          song.title,
          () => _startSong(song),
          () => _trackOptions(song),
        ),
    ], gap: 8);
  }

  Widget _rail(List<Song> songs, double w, _Tile mode) {
    final overlay =
        mode == _Tile.tag || mode == _Tile.poster || mode == _Tile.ticket;
    final h =
        w *
        switch (mode) {
          _Tile.poster => 1.15,
          _Tile.tag => 1.35,
          _Tile.ticket => .67,
          _ => 1.0,
        };
    final compact = mode == _Tile.small || _style == PlayerStyle.mono;
    final footer = overlay || (compact && w < 70)
        ? 0.0
        : MediaQuery.textScalerOf(context).scale(compact ? 32 : 54) + 8;
    return SizedBox(
      height: h + footer,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: songs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final song = songs[i];
          final art = _cover(
            song.artwork,
            w,
            h,
            radius: mode == _Tile.small ? 16 : null,
            circle: mode == _Tile.disc,
          );
          return Semantics(
            button: true,
            label: song.title,
            child: InkWell(
              key: ValueKey('cover-${song.id}'),
              onTap: () => _startSong(song),
              onLongPress: () => _trackOptions(song, songs),
              child: SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (overlay)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(_style.radius),
                        child: Stack(
                          children: [
                            art,
                            if (mode != _Tile.tag)
                              const Positioned.fill(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Colors.black87,
                                      ],
                                      stops: [.32, 1],
                                    ),
                                  ),
                                ),
                              ),
                            Positioned(
                              left: 13,
                              bottom: 14,
                              right: 13,
                              child: mode == _Tile.tag
                                  ? Align(
                                      alignment: Alignment.centerLeft,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.black54,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 7,
                                        ),
                                        child: _line(song.title, size: 13),
                                      ),
                                    )
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _line(
                                          song.title,
                                          heading: true,
                                          size: w > 200 ? 19 : 14,
                                          color: Colors.white,
                                        ),
                                        if (mode != _Tile.ticket)
                                          _line(
                                            song.artist,
                                            color: Colors.white70,
                                            size: 13,
                                          ),
                                      ],
                                    ),
                            ),
                            if (mode == _Tile.ticket)
                              const Positioned(
                                top: 9,
                                right: 9,
                                child: Icon(
                                  PhosphorIconsFill.playCircle,
                                  color: Colors.white,
                                ),
                              ),
                          ],
                        ),
                      )
                    else ...[
                      art,
                      if (footer > 0) ...[
                        const SizedBox(height: 6),
                        _line(
                          song.title,
                          size: w < 95 ? 12 : 14,
                          heading: true,
                          spacing: 0,
                          color: _current?.id == song.id
                              ? _palette.accent
                              : null,
                        ),
                        if (!compact)
                          _line(song.artist, size: 12, color: _subtextColor),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _pastel(Song song) => InkWell(
    onTap: () => _startSong(song),
    onLongPress: () => _trackOptions(song),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: !_isLight
            ? const [
                Color(0xff372c24),
                Color(0xff272a39),
                Color(0xff243630),
                Color(0xff39282d),
              ][_effectiveSuggestedSongs.indexOf(song) % 4]
            : const [
                Color(0xfff4ebe3),
                Color(0xffecedf8),
                Color(0xffe5f2ed),
                Color(0xfff9edef),
              ][_effectiveSuggestedSongs.indexOf(song) % 4],
      ),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: _cover(
              song.artwork,
              double.infinity,
              double.infinity,
              circle: true,
            ),
          ),
          const SizedBox(height: 9),
          _line(song.title),
          _line(song.artist, size: 12, color: _subtextColor),
        ],
      ),
    ),
  );

  Widget _spotlight(Song song, {bool light = false}) {
    final color = light ? Colors.white : const Color(0xff211128);
    return Column(
      children: [
        if (light)
          ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: () => _selectShelf(_Shelf.trending),
            leading: _cover(song.artwork, 42, 42, circle: true),
            title: _line('Trending now', size: 12, color: _subtextColor),
            subtitle: _line(song.artist, size: 16, heading: true),
          ),
        InkWell(
          onTap: () => _startSong(song),
          onLongPress: () => _trackOptions(song),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: light ? Colors.black : const Color(0xffd6a2ee),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Row(
              children: [
                if (light) ...[
                  Flexible(
                    flex: 4,
                    child: AspectRatio(
                      aspectRatio: .9,
                      child: _cover(
                        song.artwork,
                        double.infinity,
                        double.infinity,
                        radius: 17,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  flex: light ? 8 : 7,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line(
                        song.title,
                        size: light ? 16 : 20,
                        heading: true,
                        lines: 2,
                        color: color,
                      ),
                      _line(
                        song.artist,
                        size: 13,
                        color: color.withValues(alpha: .72),
                        lines: 2,
                      ),
                      const SizedBox(height: 19),
                      Row(
                        children: [
                          _action(
                            _current?.id == song.id && _audio.playing
                                ? 'Pause'
                                : 'Play',
                            _current?.id == song.id && _audio.playing
                                ? PhosphorIconsFill.pause
                                : PhosphorIconsFill.play,
                            () => _startSong(song),
                            fill: color,
                            color: light ? Colors.black : Colors.white,
                            size: 17,
                          ),
                          _heart(song, color: color),
                          _action(
                            'More options',
                            PhosphorIconsRegular.dotsThree,
                            () => _trackOptions(song),
                            color: color,
                            box: 34,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!light)
                  Flexible(
                    flex: 5,
                    child: AspectRatio(
                      aspectRatio: .85,
                      child: _cover(
                        song.artwork,
                        double.infinity,
                        double.infinity,
                        radius: 48,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _discover() {
    Widget panel(Song song, double ratio) => InkWell(
      onTap: () => _startSong(song),
      onLongPress: () => _trackOptions(song),
      child: AspectRatio(
        aspectRatio: ratio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _cover(song.artwork, double.infinity, double.infinity),
            Positioned(
              left: 5,
              right: 5,
              bottom: 6,
              child: _frost(
                Padding(
                  padding: const EdgeInsets.fromLTRB(9, 9, 5, 9),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _line(song.title, heading: true, size: 14),
                            _line(song.artist, size: 11),
                          ],
                        ),
                      ),
                      const Icon(PhosphorIconsFill.playCircle, size: 30),
                    ],
                  ),
                ),
                color: _isLight
                    ? Colors.white.withValues(alpha: .86)
                    : Colors.black54,
                radius: 12,
                border: false,
              ),
            ),
          ],
        ),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: panel(_effectiveTrendingSongs.first, .68)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            children: [
              InkWell(
                onTap: () => _selectShelf(_Shelf.trending),
                child: Row(
                  children: [
                    Expanded(child: _line('Discover', heading: true, size: 21)),
                    const Icon(PhosphorIconsRegular.arrowRight),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              panel(_effectiveTrendingSongs.last, 1),
            ],
          ),
        ),
      ],
    );
  }

  Widget _folders() {
    Widget folder(String name, int count, IconData icon, VoidCallback tap) =>
        InkWell(
          onTap: tap,
          child: Stack(
            children: [
              Container(
                width: 88,
                height: 36,
                decoration: BoxDecoration(
                  color: _isLight ? _borderColor : const Color(0xff303343),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              Container(
                margin: const EdgeInsets.only(top: 13),
                padding: const EdgeInsets.fromLTRB(14, 26, 12, 11),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _line(name, size: 16, heading: true),
                    Row(
                      children: [
                        Expanded(
                          child: _line(
                            '$count songs',
                            color: _subtextColor,
                            size: 13,
                          ),
                        ),
                        Icon(icon, size: 22, color: _subtextColor),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
    return _pairs([
      folder(
        'Offline Songs',
        _offlineSongs.length,
        PhosphorIconsRegular.downloadSimple,
        () => _navigate(_Destination.offline),
      ),
      folder(
        'Liked Songs',
        _likedSongs.length,
        PhosphorIconsRegular.heart,
        () => _navigate(_Destination.likes),
      ),
      folder(
        'Speed Dial',
        _effectiveSpeedDialSongs.length,
        PhosphorIconsRegular.waveform,
        () => _selectShelf(_Shelf.speed),
      ),
      folder(
        'History',
        _history.length,
        PhosphorIconsRegular.clockCounterClockwise,
        () => _selectShelf(_Shelf.history),
      ),
    ], gap: 16);
  }

  Widget _backstageHero() {
    final song = _current ?? _effectiveTrendingSongs.first;
    return InkWell(
      onTap: _current == null ? () => _startSong(song) : _openFullScreen,
      onLongPress: () => _trackOptions(song),
      child: AspectRatio(
        aspectRatio: 1.15,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _cover(song.artwork, double.infinity, double.infinity),
            Align(
              alignment: Alignment.bottomCenter,
              child: _frost(
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _line(
                        song.title,
                        size: 20,
                        heading: true,
                        align: TextAlign.center,
                      ),
                      _line(
                        song.artist,
                        color: _isLight ? _subtextColor : Colors.white70,
                        align: TextAlign.center,
                      ),
                      if (_current != null)
                        _transport(compact: true)
                      else
                        _action(
                          'Play',
                          PhosphorIconsFill.playCircle,
                          () => _startSong(song),
                          size: 32,
                        ),
                    ],
                  ),
                ),
                color: _isLight
                    ? Colors.white.withValues(alpha: .86)
                    : Colors.black54,
                border: false,
                radius: 5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grid(List<Playlist> playlists) => _pairs(
    playlists
        .map(
          (list) => InkWell(
            onTap: () => _openPlaylist(list),
            child: Container(
              padding: EdgeInsets.all(_style == PlayerStyle.linen ? 12 : 0),
              decoration: BoxDecoration(
                color: _style == PlayerStyle.linen ? _cardBg : null,
                borderRadius: BorderRadius.circular(_style.radius),
              ),
              child: Column(
                crossAxisAlignment: _style == PlayerStyle.linen
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: _style == PlayerStyle.linen ? 1.2 : 1,
                    child: _cover(
                      list.artwork,
                      double.infinity,
                      double.infinity,
                    ),
                  ),
                  const SizedBox(height: 7),
                  _line(list.title, heading: true, size: 16),
                  _line(
                    list.songCount > 0 ? '${list.songCount} tracks' : list.type,
                    color: _subtextColor,
                    size: 12,
                  ),
                ],
              ),
            ),
          ),
        )
        .toList(),
  );

  Widget _playlistEntry(Playlist list) => ListTile(
    contentPadding: EdgeInsets.zero,
    onTap: () => _openPlaylist(list),
    leading: _cover(list.artwork, 56, 56, radius: 17),
    title: _line(list.title, heading: true, size: 16),
    subtitle: _line(list.description, color: _subtextColor, size: 12),
    trailing: const Icon(PhosphorIconsRegular.caretRight, size: 18),
  );

  Widget _playActions(List<Song> songs) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _palette.accent,
              foregroundColor: _palette.onAccent,
            ),
            onPressed: () => _playPlaylist(songs),
            icon: const Icon(PhosphorIconsFill.play, size: 17),
            label: const Text('Play all'),
          ),
        ),
        const SizedBox(width: 12),
        _action(
          'Shuffle',
          PhosphorIconsRegular.shuffle,
          () => _playPlaylist([...songs]..shuffle()),
          outline: true,
        ),
      ],
    ),
  );

  Widget _collection() {
    final playlist = _openedPlaylist;
    if (playlist != null && playlist.isPersonal) {
      return Column(
        children: [
          _personalHeader(playlist),
          Expanded(child: _personalTracks(playlist)),
        ],
      );
    }
    final offline = _viewingOfflineSongs;
    final songs =
        playlist?.songs ??
        (offline ? _offlineSongs : _likedSongs.values.toList());
    final title =
        playlist?.title ?? (offline ? 'Offline Songs' : 'Liked Songs');
    final loading = playlist != null
        ? _loadingPlaylist
        : offline && _isScanningOffline;
    final s = _style;
    final hero = playlist != null && playlist.artwork.isNotEmpty;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
          child: Row(
            children: [
              _action('Back', PhosphorIconsRegular.caretLeft, () {
                if (playlist != null) {
                  _closeCollection();
                } else {
                  _navigate(_Destination.home);
                }
              }, outline: s.glass),
              const SizedBox(width: 8),
              Expanded(child: _line(title, heading: true, size: 18)),
              if (offline) ...[
                _action(
                  'Import files',
                  PhosphorIconsRegular.folderPlus,
                  _importOfflineSongs,
                ),
                _action(
                  'Scan storage',
                  PhosphorIconsRegular.arrowsClockwise,
                  loading ? null : () => _scanDeviceForAudio(),
                ),
              ] else
                _action(
                  'Search',
                  PhosphorIconsRegular.magnifyingGlass,
                  () => _navigate(_Destination.search),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            key: ValueKey((s, playlist?.id, offline)),
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
            itemCount: 1 + songs.length,
            itemBuilder: (_, i) {
              if (i > 0) {
                return _trackRow(
                  songs[i - 1],
                  songs,
                  offlineIndex: offline ? i - 1 : null,
                );
              }
              return Column(
                children: [
                  Container(
                    padding: EdgeInsets.all(s == PlayerStyle.linen ? 18 : 4),
                    decoration: BoxDecoration(
                      color: s == PlayerStyle.linen
                          ? (_isLight ? const Color(0xfff6ece2) : _cardBg)
                          : null,
                      borderRadius: BorderRadius.circular(s.radius),
                    ),
                    child: Column(
                      children: [
                        if (hero) ...[
                          if (s == PlayerStyle.linen)
                            _line('Selected for you', color: _subtextColor),
                          if (s == PlayerStyle.linen)
                            _line(title, heading: true, size: 23),
                          const SizedBox(height: 12),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth:
                                  s == PlayerStyle.grove ||
                                      s == PlayerStyle.vault
                                  ? 390
                                  : 195,
                            ),
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: _cover(
                                playlist.artwork,
                                double.infinity,
                                double.infinity,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (s != PlayerStyle.linen)
                            _line(
                              title,
                              heading: true,
                              size: s == PlayerStyle.mono ? 30 : 24,
                              lines: 2,
                              align: TextAlign.center,
                            ),
                          if (playlist.description.isNotEmpty)
                            _line(
                              playlist.description,
                              size: 13,
                              color: _subtextColor,
                              lines: 2,
                              align: TextAlign.center,
                            ),
                        ] else if (songs.isNotEmpty &&
                            !offline &&
                            s != PlayerStyle.violet) ...[
                          Icon(
                            PhosphorIconsFill.heart,
                            color: _palette.accent,
                            size: 58,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (songs.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _line(
                            '${songs.length} ${songs.length == 1 ? "track" : "tracks"}',
                            size: 13,
                            color: _subtextColor,
                          ),
                          _playActions(songs),
                        ],
                      ],
                    ),
                  ),
                  if (loading)
                    const Padding(
                      padding: EdgeInsets.all(28),
                      child: CircularProgressIndicator(),
                    )
                  else if (songs.isEmpty) ...[
                    const SizedBox(height: 40),
                    Icon(
                      offline
                          ? PhosphorIconsRegular.folderSimple
                          : playlist != null
                          ? PhosphorIconsRegular.musicNotes
                          : PhosphorIconsRegular.heart,
                      color: _palette.accent,
                      size: 56,
                    ),
                    const SizedBox(height: 15),
                    _line(
                      offline
                          ? 'No offline songs'
                          : playlist != null
                          ? 'No tracks available'
                          : 'No liked songs yet',
                      size: 20,
                      heading: true,
                    ),
                    if (playlist == null) ...[
                      const SizedBox(height: 9),
                      _line(
                        offline
                            ? 'Import music from this device.'
                            : 'Tap the heart on a track to save it here.',
                        lines: 2,
                        color: _subtextColor,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: offline
                            ? _importOfflineSongs
                            : () => _navigate(_Destination.search),
                        child: Text(
                          offline ? 'Import audio files' : 'Find music',
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 10),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _trackRow(
    Song song,
    List<Song> queue, {
    int? offlineIndex,
    VoidCallback? play,
  }) {
    final s = _style;
    final active = _current?.id == song.id;
    final card = s == PlayerStyle.violet || s == PlayerStyle.vault;
    final large =
        s == PlayerStyle.vault ||
        s == PlayerStyle.pulse ||
        s == PlayerStyle.orbit;
    final size = large
        ? 65.0
        : s == PlayerStyle.mono
        ? 44.0
        : 52.0;
    final tap =
        play ??
        () => offlineIndex == null
            ? _startSong(song)
            : _playPlaylistSong(queue, offlineIndex);
    void options() => _trackOptions(song, queue);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: s == PlayerStyle.vault ? 8 : 4),
      child: InkWell(
        onTap: tap,
        onLongPress: options,
        child: Container(
          padding: EdgeInsets.all(
            s == PlayerStyle.vault
                ? 12
                : card
                ? 5
                : 2,
          ),
          decoration: BoxDecoration(
            color: card ? _cardBg : null,
            borderRadius: BorderRadius.circular(s.radius),
            border: s == PlayerStyle.violet
                ? Border.all(color: _borderColor)
                : null,
          ),
          child: Row(
            children: [
              _cover(song.artwork, size, size, radius: math.min(s.radius, 18)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _line(
                      song.title,
                      heading: true,
                      color: active ? _palette.accent : null,
                      size: large ? 16 : 14,
                    ),
                    _line(song.artist, size: 12, color: _subtextColor),
                    if (s == PlayerStyle.vault)
                      InkWell(
                        onTap: options,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 7),
                          child: _line(
                            'More options',
                            size: 12,
                            color: _subtextColor,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (s == PlayerStyle.vault)
                _action(
                  active && _audio.playing ? 'Pause' : 'Play',
                  active && _audio.playing
                      ? PhosphorIconsRegular.pause
                      : PhosphorIconsRegular.play,
                  tap,
                  outline: true,
                )
              else ...[
                if (s == PlayerStyle.orbit && song.duration > 0)
                  _line(_time(Duration(seconds: song.duration)), size: 12)
                else if (offlineIndex == null &&
                    s != PlayerStyle.violet &&
                    s != PlayerStyle.mono)
                  _heart(song),
                _action(
                  'More options',
                  s == PlayerStyle.backstage
                      ? PhosphorIconsRegular.dotsThreeVertical
                      : s == PlayerStyle.mono
                      ? PhosphorIconsRegular.dotsThreeCircle
                      : PhosphorIconsBold.dotsThree,
                  options,
                  color: s == PlayerStyle.violet ? _palette.accent : null,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

enum _Tile { square, small, disc, poster, tag, ticket }

const _violetGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff73379c), Color(0xffb13ce4), Color(0xff7732a7)],
);
const _goldGradient = LinearGradient(
  colors: [Color(0xfff2ea70), Color(0xffff8c08)],
);
