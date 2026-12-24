part of 'main.dart';

enum _SearchFilter {
  all('All'),
  songs('Songs'),
  artists('Artists'),
  albums('Albums'),
  playlists('Playlists'),
  library('Your library');

  const _SearchFilter(this.title);
  final String title;
}

extension _SearchPage on _SonixHomeState {
  Widget _searchHeader() {
    final accent = _palette.accent;
    final compact = MediaQuery.sizeOf(context).width < 365;
    final radius = BorderRadius.circular(_style.radius.clamp(14, 26));
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 14, 8),
      child: Row(
        children: [
          _action(
            'Back to Home',
            PhosphorIconsRegular.arrowLeft,
            _exitSearch,
            box: 44,
            size: 23,
          ),
          const SizedBox(width: 3),
          Expanded(
            child: TextField(
              controller: _search,
              focusNode: _searchFocusNode,
              textInputAction: TextInputAction.search,
              onChanged: _onSearchChanged,
              onSubmitted: _runSearch,
              cursorColor: accent,
              style: TextStyle(
                fontFamily: _style.font,
                fontSize: 15,
                color: _textColor,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: compact
                    ? 'Songs, artists…'
                    : 'Songs, artists, albums…',
                hintStyle: TextStyle(fontSize: 14, color: _subtextColor),
                prefixIcon: Icon(
                  PhosphorIconsRegular.magnifyingGlass,
                  size: 20,
                  color: _subtextColor,
                ),
                prefixIconConstraints: const BoxConstraints(minWidth: 41),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : _action(
                        'Clear',
                        PhosphorIconsFill.xCircle,
                        () => _editQuery(''),
                        color: _subtextColor,
                        size: 19,
                      ),
                filled: true,
                fillColor: _cardBg,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 8,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: radius,
                  borderSide: BorderSide(color: _borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: radius,
                  borderSide: BorderSide(color: accent.withValues(alpha: .58)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          _action(
            'Jarvis',
            PhosphorIconsFill.microphone,
            _listen,
            box: 46,
            fill: accent,
            color: _palette.onAccent,
          ),
        ],
      ),
    );
  }

  Widget _heading(String title, {String? link, VoidCallback? onTap}) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 9),
    child: Row(
      children: [
        Expanded(child: _line(title, size: 21, heading: true)),
        if (link != null)
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              minimumSize: const Size(52, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: onTap,
            child: _line(
              link,
              size: 13,
              weight: FontWeight.w600,
              color: _palette.accent,
            ),
          ),
      ],
    ),
  );

  Widget _searchPage() {
    final query = _search.text.trim();
    if (query.isEmpty) return _browseMusic();
    final words = query.toLowerCase().split(RegExp(r'\s+'));
    bool matches(String value) {
      final normalized = value.toLowerCase();
      return words.every(normalized.contains);
    }

    final saved = <String, Song>{};
    for (final song
        in _offlineSongs
            .followedBy(_likedSongs.values)
            .followedBy(_personalPlaylists.expand((p) => p.songs))) {
      if (!saved.containsKey(song.id) &&
          matches('${song.title} ${song.artist} ${song.album}')) {
        saved[song.id] = song;
      }
    }
    final playlists = _personalPlaylists
        .where((p) => matches(p.title))
        .toList();
    return _fullSearchSubmitted
        ? _matchesPage(query, saved.values.toList(), playlists)
        : _typeAhead(query, saved, playlists);
  }

  Widget _searchList(String key, List<Widget> items) => ListView(
    key: ValueKey(key),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
    children: items,
  );

  Widget _browseMusic() {
    final hot = _effectiveTrendingSongs;
    final picks = _effectiveSuggestedSongs;
    final browse = _isHindi
        ? [
            ('Bollywood', hot[0]),
            ('Romance', picks[1]),
            ('Party', hot[2]),
            ('Chill', hot[5]),
          ]
        : [
            ('Pop hits', hot[2]),
            ('Dance', picks[1]),
            ('Chill', hot[3]),
            ('Electronic', picks[0]),
          ];
    return _searchList('browse', [
      if (_recentSearches.isNotEmpty) ...[
        _heading(
          'Recent searches',
          link: 'Clear all',
          onTap: () async {
            await UserStorage.clearRecentSearches();
            await _loadRecentSearches();
          },
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [for (final term in _recentSearches) _recentChip(term)],
          ),
        ),
      ],
      _heading('Browse music'),
      for (var i = 0; i < browse.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(child: _categoryTile(browse[i], i)),
              const SizedBox(width: 10),
              Expanded(child: _categoryTile(browse[i + 1], i + 1)),
            ],
          ),
        ),
      _heading('Trending Searches'),
      for (final (index, song) in hot.indexed)
        _searchItem(
          title: song.title,
          subtitle: song.artist,
          art: _cover(
            song.artwork,
            48,
            48,
            radius: math.min(12, _style.radius),
          ),
          rank: index + 1,
          open: () => _runSearch(song.title),
          more: () => _trackOptions(song),
          trailing: _action(
            'Search for ${song.title}',
            PhosphorIconsRegular.arrowUpRight,
            () => _runSearch(song.title),
            color: _subtextColor,
            size: 19,
          ),
        ),
      _heading('Artist mixes'),
      _coversRow(_effectiveFeaturedPlaylists, round: true),
    ]);
  }

  Widget _recentChip(String term) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Material(
      color: _cardBg,
      shape: StadiumBorder(side: BorderSide(color: _borderColor)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _runSearch(term),
        child: Row(
          children: [
            const SizedBox(width: 13),
            Icon(
              PhosphorIconsRegular.clockCounterClockwise,
              size: 16,
              color: _subtextColor,
            ),
            const SizedBox(width: 7),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: _line(term, size: 13),
            ),
            _action(
              'Remove $term',
              PhosphorIconsRegular.x,
              () async {
                await UserStorage.removeRecentSearch(term);
                await _loadRecentSearches();
              },
              color: _subtextColor,
              size: 14,
              box: 38,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _categoryTile((String, Song) item, int index) {
    final (label, track) = item;
    const tones = [
      Color(0xffbcaff5),
      Color(0xffffab8c),
      Color(0xff98d6ba),
      Color(0xffa2c8fa),
    ];
    const ink = Color(0xff15141a);
    final tone = Color.lerp(tones[index], _palette.accent, .12)!;
    final radius = BorderRadius.circular(_style.radius.clamp(9, 24));
    return Material(
      borderRadius: radius,
      color: tone,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _runSearch(_isHindi ? 'Hindi $label songs' : label),
        child: SizedBox(
          height: 96,
          child: Stack(
            children: [
              Positioned(
                right: -13,
                bottom: -28,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: SweepGradient(
                      colors: [
                        ink,
                        Color(0xff454448),
                        ink,
                        Color(0xff555358),
                        ink,
                      ],
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: 92,
                    child: Center(
                      child: CircleAvatar(radius: 16, backgroundColor: tone),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 14,
                bottom: -13,
                child: Transform.rotate(
                  angle: .22,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black38,
                          blurRadius: 9,
                          offset: Offset(2, 3),
                        ),
                      ],
                    ),
                    child: _cover(track.artwork, 68, 68, radius: 5),
                  ),
                ),
              ),
              Positioned(
                left: 14,
                top: 11,
                right: 10,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _line(
                      label,
                      size: 18,
                      color: ink,
                      heading: true,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const Positioned(
                left: 13,
                bottom: 12,
                child: Icon(
                  PhosphorIconsBold.arrowUpRight,
                  size: 19,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchItem({
    required String title,
    required String subtitle,
    required Widget art,
    required VoidCallback open,
    int? rank,
    VoidCallback? more,
    Widget? trailing,
  }) => InkWell(
    onTap: open,
    onLongPress: more,
    borderRadius: BorderRadius.circular(_style.radius),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          if (rank != null)
            SizedBox(
              width: 32,
              child: _line(
                rank.toString().padLeft(2, '0'),
                size: 13,
                weight: FontWeight.w700,
                color: _subtextColor,
              ),
            ),
          art,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(title, size: 15, weight: FontWeight.w600),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  _line(subtitle, size: 12, color: _subtextColor),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );

  Widget _typeAhead(
    String query,
    Map<String, Song> saved,
    List<Playlist> playlists,
  ) {
    final suggestions = _searchSuggestions
        .where((s) => !s.isSong || !saved.containsKey(s.id))
        .toList();
    final local = saved.values.toList();
    return _searchList('suggestions:$query', [
      _searchItem(
        title: 'Search for “$query”',
        subtitle: 'Songs, artists, albums and playlists',
        art: CircleAvatar(
          radius: 23,
          backgroundColor: _palette.accent,
          foregroundColor: _palette.onAccent,
          child: const Icon(PhosphorIconsRegular.magnifyingGlass),
        ),
        open: () => _runSearch(query),
        trailing: Icon(
          PhosphorIconsRegular.arrowRight,
          color: _subtextColor,
          size: 19,
        ),
      ),
      if (local.isNotEmpty || playlists.isNotEmpty) ...[
        _heading('Your library'),
        for (final p in playlists.take(2)) _collectionMatch(p),
        for (final song in local.take(3)) _localMatch(song, local),
      ],
      if (_loadingSuggestions) _searchProgress(),
      if (suggestions.isNotEmpty) ...[
        _heading('Suggestions'),
        for (final suggestion in suggestions) _suggestion(suggestion),
      ] else if (!_loadingSuggestions && saved.isEmpty && playlists.isEmpty)
        _searchHint(
          'No quick matches',
          'Search for the full title or try a different spelling.',
        ),
    ]);
  }

  Widget _localMatch(Song song, List<Song> songs) => _trackRow(
    song,
    songs,
    play: () {
      _searchFocusNode.unfocus();
      unawaited(_rememberSearch(song.title));
      if (song.id.startsWith('offline_') && _current?.id != song.id) {
        _playPlaylistSong(songs, songs.indexOf(song));
      } else {
        _startSong(song);
      }
    },
  );

  Widget _suggestion(SearchSuggestion suggestion) {
    final s = suggestion;
    final song = s.isSong
        ? Song(id: s.id, title: s.title, artist: s.subtitle, artwork: s.image)
        : null;
    final type = s.isSong
        ? 'Song'
        : s.isArtist
        ? 'Artist'
        : s.isAlbum
        ? 'Album'
        : s.isPlaylist
        ? 'Playlist'
        : '';
    void open() {
      _searchFocusNode.unfocus();
      if (type.isEmpty) {
        _runSearch(s.title);
        return;
      }
      unawaited(_rememberSearch(s.title));
      if (song != null) {
        _startSong(song);
      } else {
        _openPlaylist(
          Playlist(
            id: s.id,
            title: s.title,
            artwork: s.image,
            type: type.toUpperCase(),
          ),
        );
      }
    }

    return _searchItem(
      title: s.title,
      subtitle: [
        type,
        if (s.subtitle.toLowerCase() != type.toLowerCase()) s.subtitle,
      ].where((v) => v.isNotEmpty).join('  ·  '),
      art: _cover(
        s.image,
        48,
        48,
        circle: s.isArtist,
        radius: math.min(_style.radius, 12),
      ),
      open: open,
      more: song == null ? null : () => _trackOptions(song),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _action(
            'Use ${s.title}',
            PhosphorIconsRegular.arrowUpLeft,
            () => _editQuery(s.title),
            color: _subtextColor,
            size: 19,
          ),
          if (song != null)
            _action(
              'More options',
              PhosphorIconsBold.dotsThree,
              () => _trackOptions(song),
            ),
        ],
      ),
    );
  }

  Widget _filterBar() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Row(
      children: [
        for (final filter in _SearchFilter.values)
          Padding(
            padding: const EdgeInsets.only(right: 7),
            child: Semantics(
              selected: _filter == filter,
              button: true,
              child: Material(
                shape: const StadiumBorder(),
                color: _filter == filter ? _palette.accent : _cardBg,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _selectFilter(filter),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: _line(
                      filter.title,
                      size: 13,
                      weight: FontWeight.w600,
                      color: _filter == filter ? _palette.onAccent : _textColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _matchesPage(String query, List<Song> saved, List<Playlist> personal) {
    final all = _filter == _SearchFilter.all;
    final library = _filter == _SearchFilter.library;
    final exactArtist = all
        ? _artistResults
              .where((a) => a.name.trim().toLowerCase() == query.toLowerCase())
              .firstOrNull
        : null;
    final groups = {
      _SearchFilter.artists: [
        for (final a in _artistResults)
          if (a.id != exactArtist?.id) a.toPlaylist(),
      ],
      _SearchFilter.albums: [for (final a in _albumResults) a.toPlaylist()],
      _SearchFilter.playlists: _playlistResults,
    };
    // The same recording can appear on many compilations. Keep the original
    // ordering and all alternate releases in the Songs filter.
    (String, String) recording(Song s) =>
        (s.title.trim().toLowerCase(), s.artist.trim().toLowerCase());
    final seen = saved.take(3).map(recording).toSet();
    final tracks = all
        ? _results.where((s) => seen.add(recording(s))).take(5).toList()
        : _results;
    Widget title(_SearchFilter type, int total, int limit) => _heading(
      type.title,
      link: all && total > limit ? 'See all ($total)' : null,
      onTap: () => _selectFilter(type),
    );
    final items = <Widget>[
      if (exactArtist != null) _artistMatch(exactArtist),
      if ((all || library) && (personal.isNotEmpty || saved.isNotEmpty)) ...[
        if (all)
          _heading(
            'Your library',
            link: personal.length > 2 || saved.length > 3 ? 'See all' : null,
            onTap: () => _selectFilter(_SearchFilter.library),
          ),
        for (final p in personal.take(all ? 2 : personal.length))
          _collectionMatch(p),
        if (all)
          for (final s in saved.take(3)) _localMatch(s, saved),
      ],
      if ((all || _filter == _SearchFilter.songs) && tracks.isNotEmpty) ...[
        if (all) title(_SearchFilter.songs, _results.length, tracks.length),
        for (final s in tracks) _trackRow(s, _results),
      ],
      for (final entry in groups.entries)
        if ((all || entry.key == _filter) && entry.value.isNotEmpty)
          if (all) ...[
            title(
              entry.key,
              entry.key == _SearchFilter.artists
                  ? _artistResults.length
                  : entry.value.length,
              3,
            ),
            _coversRow(entry.value, round: entry.key == _SearchFilter.artists),
          ] else
            for (final item in entry.value) _collectionMatch(item),
    ];
    if (!library && _searchError && !_searching) {
      items.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Icon(PhosphorIconsRegular.wifiSlash, color: _subtextColor),
              const SizedBox(width: 10),
              Expanded(
                child: _line(
                  items.isEmpty
                      ? 'Couldn’t load online results.'
                      : 'Some results are unavailable.',
                  color: _subtextColor,
                  lines: 2,
                ),
              ),
              TextButton(
                onPressed: () => _runSearch(query, retry: true),
                child: _line('Retry', color: _palette.accent),
              ),
            ],
          ),
        ),
      );
    }
    if (items.isEmpty && (library || !_searching)) {
      items.add(
        _searchHint(
          'No matches for “$query”',
          all
              ? 'Try an artist name or a shorter title.'
              : 'Try another filter or change the search.',
        ),
      );
    }
    return Column(
      children: [
        _filterBar(),
        if (_searching && !library) _searchProgress(),
        Expanded(
          child: ListView.builder(
            key: ValueKey('results:$query:$_filter'),
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: items.length + (library ? saved.length : 0),
            itemBuilder: (_, i) => i < items.length
                ? items[i]
                : _localMatch(saved[i - items.length], saved),
          ),
        ),
      ],
    );
  }

  Widget _artistMatch(Artist artist) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 4),
    child: Material(
      color: Color.lerp(_cardBg, _palette.accent, .10),
      borderRadius: BorderRadius.circular(_style.radius.clamp(12, 26)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          _searchFocusNode.unfocus();
          _openPlaylist(artist.toPlaylist());
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              _cover(artist.image, 70, 70, circle: true),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _line(
                      'ARTIST',
                      size: 11,
                      weight: FontWeight.w700,
                      spacing: 1.4,
                      color: _subtextColor,
                    ),
                    const SizedBox(height: 3),
                    _line(artist.name, heading: true, size: 22, lines: 2),
                  ],
                ),
              ),
              Icon(
                PhosphorIconsRegular.arrowUpRight,
                color: _textColor,
                size: 21,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _collectionMatch(Playlist p) => _searchItem(
    title: p.title,
    subtitle: p.isPersonal
        ? 'Playlist  ·  ${p.songs.length} ${p.songs.length == 1 ? 'song' : 'songs'}'
        : p.description,
    art: p.isPersonal
        ? _personalArt(p, 50)
        : _cover(
            p.artwork,
            50,
            50,
            circle: p.type == 'ARTIST',
            radius: math.min(12, _style.radius),
          ),
    open: () {
      _searchFocusNode.unfocus();
      _openPlaylist(p);
    },
    trailing: Icon(
      PhosphorIconsRegular.caretRight,
      color: _subtextColor,
      size: 16,
    ),
  );

  Widget _coversRow(List<Playlist> rows, {required bool round}) {
    final size = round ? 90.0 : 118.0;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: InkWell(
                onTap: () {
                  _searchFocusNode.unfocus();
                  _openPlaylist(row);
                },
                child: SizedBox(
                  width: size,
                  child: Column(
                    children: [
                      _cover(row.artwork, size, size, circle: round),
                      const SizedBox(height: 7),
                      _line(
                        row.title,
                        size: 13,
                        weight: FontWeight.w600,
                        lines: 2,
                        align: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _searchProgress() => LinearProgressIndicator(
    color: _palette.accent,
    backgroundColor: _borderColor,
    minHeight: 2,
  );

  Widget _searchHint(String title, String message) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 36),
    child: Column(
      children: [
        Icon(
          PhosphorIconsRegular.magnifyingGlass,
          size: 34,
          color: _subtextColor,
        ),
        const SizedBox(height: 12),
        _line(
          title,
          heading: true,
          size: 19,
          lines: 2,
          align: TextAlign.center,
        ),
        const SizedBox(height: 6),
        _line(message, color: _subtextColor, lines: 3, align: TextAlign.center),
      ],
    ),
  );
}
