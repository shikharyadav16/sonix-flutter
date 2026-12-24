part of '../main.dart';

extension _StylePlayer on _SonixHomeState {
  void _expandQueue() => _queueAnim.animateTo(1, curve: Curves.easeOutCubic);
  void _flipLyrics() => _fullScreenPageCtrl.animateToPage(
    _fullScreenLyrics ? 0 : 1,
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
  );

  Widget _styledPlayer() {
    final s = _style;
    final song = _current!;
    final height = MediaQuery.sizeOf(context).height * .83;
    final dynamicColor =
        song.artwork.isNotEmpty &&
        (s == PlayerStyle.mono ||
            s == PlayerStyle.prism ||
            s == PlayerStyle.catalog ||
            s == PlayerStyle.mulberry ||
            s == PlayerStyle.noir);
    return Material(
      color: _bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (dynamicColor)
            FutureBuilder<List<Color>>(
              future: _paletteFor(song),
              builder: (_, snapshot) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.lerp(
                        _paletteOrDefault(snapshot).first,
                        _bg,
                        _isLight ? .76 : .26,
                      )!,
                      _bg,
                    ],
                    stops: const [0, .65],
                  ),
                ),
              ),
            )
          else if (s.backdrop(_isLight) != null)
            DecoratedBox(
              decoration: BoxDecoration(gradient: s.backdrop(_isLight)),
            ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(15, 6, 15, 0),
                      child: Row(
                        children: [
                          _action(
                            'Minimize',
                            s == PlayerStyle.grove
                                ? PhosphorIconsRegular.caretLeft
                                : PhosphorIconsRegular.caretDown,
                            _closePlayer,
                            outline: s.glass,
                            fill: dynamicColor ? _borderColor : null,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _line(
                              _fullScreenLyrics
                                  ? 'Lyrics'
                                  : s == PlayerStyle.encore
                                  ? 'Playing Now'
                                  : s == PlayerStyle.grove &&
                                        song.album.isNotEmpty
                                  ? song.album
                                  : 'Now Playing',
                              heading: true,
                              size: s == PlayerStyle.encore ? 20 : 16,
                              align: TextAlign.center,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _action(
                            'More options',
                            s == PlayerStyle.orbit
                                ? PhosphorIconsRegular.dotsThreeVertical
                                : PhosphorIconsBold.dotsThree,
                            () => _trackOptions(song),
                            outline: s.glass,
                            fill: dynamicColor ? _borderColor : null,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: PageView(
                        controller: _fullScreenPageCtrl,
                        onPageChanged: _changePlayerPage,
                        children: [
                          _playerContent(song),
                          Column(
                            children: [
                              Expanded(child: _lyricsBody()),
                              _timeline(),
                              _transport(compact: true),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 9),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (_fullScreenLyrics ||
                              (s != PlayerStyle.grove &&
                                  s != PlayerStyle.orbit &&
                                  s != PlayerStyle.violet))
                            _heart(song),
                          TextButton.icon(
                            onPressed: _flipLyrics,
                            style: TextButton.styleFrom(
                              foregroundColor: _textColor,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            icon: Icon(
                              _fullScreenLyrics
                                  ? PhosphorIconsRegular.disc
                                  : PhosphorIconsRegular.textAa,
                              size: 19,
                            ),
                            label: Text(
                              _fullScreenLyrics ? 'Player' : 'Lyrics',
                            ),
                          ),
                          _action(
                            'Equalizer',
                            PhosphorIconsRegular.slidersHorizontal,
                            _openEqualizerSheet,
                          ),
                          TextButton.icon(
                            onPressed: _expandQueue,
                            style: TextButton.styleFrom(
                              foregroundColor: _textColor,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            icon: const Icon(
                              PhosphorIconsRegular.queue,
                              size: 19,
                            ),
                            label: const Text('Up next'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _queueAnim,
            builder: (_, child) {
              final v = _queueAnim.value;
              if (v == 0) return const SizedBox.shrink();
              return Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: () =>
                          _queueAnim.animateTo(0, curve: Curves.easeOutCubic),
                      onVerticalDragUpdate: (d) =>
                          _onQueueDragUpdate(d, 0, height),
                      onVerticalDragEnd: _onQueueDragEnd,
                      child: ColoredBox(
                        color: Colors.black.withValues(alpha: .45 * v),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -height * (1 - v),
                    left: 0,
                    right: 0,
                    height: height,
                    child: _buildUpNextSheet(
                      track: song,
                      artworkColor: _palette.accent,
                      animVal: 1,
                      collapsedHeight: 0,
                      maxHeight: height,
                      bottomPadding: MediaQuery.paddingOf(context).bottom,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _playerContent(Song song) => LayoutBuilder(
    builder: (_, bounds) {
      final s = _style;
      if (s.edition) return _editionPlayer(song, bounds);
      final disc = s == PlayerStyle.orbit;
      final edge =
          s == PlayerStyle.bloom ||
          s == PlayerStyle.pulse ||
          s == PlayerStyle.backstage;
      final size = math.min(
        bounds.maxWidth -
            (edge
                ? 0
                : s == PlayerStyle.grove
                ? 22
                : 46),
        math.max(
          190.0,
          bounds.maxHeight *
              (disc
                  ? .65
                  : s == PlayerStyle.prism
                  ? .48
                  : .59),
        ),
      );
      final snippet =
          (s == PlayerStyle.bloom ||
              s == PlayerStyle.prism ||
              s == PlayerStyle.violet) &&
          _parsedLyrics.isNotEmpty;
      final content = Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          if (disc) _trackTitle(song),
          if (disc)
            _record(song, size)
          else if (s == PlayerStyle.pulse || s == PlayerStyle.backstage)
            SizedBox(
              width: bounds.maxWidth,
              height: size,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _cover(
                    song.artwork,
                    bounds.maxWidth,
                    size,
                    key: _playerArtKey,
                    radius: s == PlayerStyle.pulse ? 36 : 0,
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: s == PlayerStyle.pulse
                        ? Container(
                            margin: const EdgeInsets.all(4),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            decoration: BoxDecoration(
                              color: _bg,
                              borderRadius: BorderRadius.circular(34),
                            ),
                            child: _trackTitle(song),
                          )
                        : _frost(
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: _trackTitle(song),
                            ),
                            radius: 0,
                            color: Colors.black54,
                            border: false,
                          ),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: EdgeInsets.all(
                s == PlayerStyle.linen
                    ? 22
                    : s == PlayerStyle.violet
                    ? 6
                    : 0,
              ),
              decoration: BoxDecoration(
                color: s == PlayerStyle.linen
                    ? (_isLight ? const Color(0xfff4ebe2) : _cardBg)
                    : s == PlayerStyle.violet
                    ? _cardBg
                    : null,
                borderRadius: BorderRadius.circular(s.radius),
              ),
              child: _cover(
                song.artwork,
                size,
                size,
                key: _playerArtKey,
                radius: edge
                    ? 0
                    : s == PlayerStyle.grove
                    ? 38
                    : s.radius,
                circle: s == PlayerStyle.prism,
              ),
            ),
          if (!disc && s != PlayerStyle.pulse && s != PlayerStyle.backstage)
            _trackTitle(song),
          if (snippet && s == PlayerStyle.prism) _lyricPreview(),
          if (!disc) _timeline(),
          _transport(),
          if (snippet && s != PlayerStyle.prism) _lyricPreview(),
          if (s == PlayerStyle.backstage)
            for (final (i, next) in _upcomingQueue.take(3).indexed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _trackRow(
                  next,
                  _upcomingQueue,
                  play: () => _playFromQueue(i),
                ),
              ),
        ],
      );
      return _playerScroll(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: bounds.maxHeight),
          child: content,
        ),
      );
    },
  );

  Widget _trackTitle(Song song) {
    final s = _style;
    final left =
        s == PlayerStyle.orbit ||
        s == PlayerStyle.violet ||
        s == PlayerStyle.grove ||
        s == PlayerStyle.pulse;
    final big = s == PlayerStyle.orbit || s == PlayerStyle.mono;
    final title = _line(
      song.title,
      size: big
          ? 34
          : s == PlayerStyle.pulse
          ? 29
          : 24,
      lines: 2,
      heading: true,
      weight: s == PlayerStyle.orbit ? FontWeight.w400 : s.weight,
      align: left ? TextAlign.start : TextAlign.center,
    );
    final artist = _line(
      song.artist,
      size: s == PlayerStyle.mono ? 20 : 16,
      color: _subtextColor,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: left
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: s == PlayerStyle.mono
                  ? [artist, title]
                  : [title, const SizedBox(height: 4), artist],
            ),
          ),
          if (left && s != PlayerStyle.pulse) _heart(song),
        ],
      ),
    );
  }

  Widget _lyricPreview() => InkWell(
    onTap: _flipLyrics,
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: _style == PlayerStyle.prism ? null : _cardBg,
        gradient: _style == PlayerStyle.violet ? _violetGradient : null,
        borderRadius: BorderRadius.circular(18),
      ),
      child: StreamBuilder<Duration>(
        stream: _audio.positionStream,
        initialData: _audio.position,
        builder: (_, snap) {
          final now = (snap.data ?? Duration.zero).inMilliseconds;
          final active = _parsedLyrics.lastIndexWhere(
            (l) => l.time * 1000 <= now,
          );
          return Column(
            children: [
              for (int i = active - 1; i <= active + 1; i++)
                if (i >= 0 && i < _parsedLyrics.length)
                  Center(
                    child: _line(
                      _parsedLyrics[i].text,
                      size: i == active ? 16 : 13,
                      color: _style == PlayerStyle.violet
                          ? (i == active ? Colors.white : Colors.white70)
                          : (i == active ? _textColor : _subtextColor),
                    ),
                  ),
            ],
          );
        },
      ),
    ),
  );

  Widget _transport({bool compact = false}) {
    final s = _style;
    final violet = s == PlayerStyle.violet;
    final glow = s == PlayerStyle.bloom || s == PlayerStyle.encore;
    final round =
        s == PlayerStyle.grove ||
        s == PlayerStyle.bloom ||
        s == PlayerStyle.prism;
    final plain = s == PlayerStyle.orbit;
    final center = compact
        ? 48.0
        : glow || s == PlayerStyle.pulse
        ? 72.0
        : 62.0;
    final fill = plain || glow
        ? null
        : s == PlayerStyle.grove
        ? _borderColor
        : s == PlayerStyle.backstage
        ? Colors.white
        : _palette.accent;
    final ring = s == PlayerStyle.encore
        ? Colors.amber
        : const Color(0xffbd78ff);
    final active = s == PlayerStyle.mono || s == PlayerStyle.linen
        ? const Color(0xff33a880)
        : _palette.accent;
    Widget skip(bool next) {
      final outline = s == PlayerStyle.grove || s == PlayerStyle.mono;
      final doubleArrow = s == PlayerStyle.encore || s == PlayerStyle.pulse;
      return _action(
        next ? 'Next' : 'Previous',
        outline
            ? next
                  ? PhosphorIconsRegular.skipForward
                  : PhosphorIconsRegular.skipBack
            : doubleArrow
            ? next
                  ? PhosphorIconsFill.fastForward
                  : PhosphorIconsFill.rewind
            : next
            ? PhosphorIconsFill.skipForward
            : PhosphorIconsFill.skipBack,
        next ? _next : _previous,
        fill: violet
            ? const Color(0xff8b36ad)
            : round
            ? _cardBg
            : null,
        color: violet ? Colors.white : null,
        outline: s == PlayerStyle.grove,
        size: doubleArrow ? 27 : 21,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _action(
            'Shuffle',
            PhosphorIconsRegular.shuffle,
            _toggleShuffle,
            color: _isShuffle ? active : _subtextColor,
            outline: violet,
          ),
          skip(false),
          Container(
            width: center,
            height: center,
            padding: EdgeInsets.all(glow ? 3 : 0),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: fill,
              border: s == PlayerStyle.grove
                  ? Border.all(color: _borderColor)
                  : null,
              gradient: violet
                  ? _violetGradient
                  : s == PlayerStyle.encore
                  ? _goldGradient
                  : glow
                  ? const SweepGradient(
                      colors: [
                        Color(0xff8046c8),
                        Color(0xfffe81dd),
                        Color(0xff71ebf0),
                        Color(0xff8046c8),
                      ],
                    )
                  : null,
              boxShadow: glow
                  ? [
                      BoxShadow(
                        color: ring.withValues(alpha: .5),
                        blurRadius: 19,
                        spreadRadius: 2,
                      ),
                    ]
                  : null,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: glow ? _bg : null,
                shape: BoxShape.circle,
              ),
              child: _buildPlayPauseButton(
                iconSize: compact ? 22 : 29,
                spinnerSize: 23,
                strokeWidth: 2,
                solid: true,
                color: violet
                    ? Colors.white
                    : plain || glow || s == PlayerStyle.grove
                    ? _textColor
                    : s == PlayerStyle.backstage
                    ? const Color(0xff6871d3)
                    : _palette.onAccent,
              ),
            ),
          ),
          skip(true),
          _action(
            'Repeat: ${_repeatMode.name}',
            _repeatMode == PlaybackRepeatMode.one
                ? PhosphorIconsRegular.repeatOnce
                : PhosphorIconsRegular.repeat,
            _toggleRepeatMode,
            color: _repeatMode == PlaybackRepeatMode.off
                ? _subtextColor
                : active,
            outline: violet,
          ),
        ],
      ),
    );
  }

  Widget _playhead(Widget Function(Duration, Duration, double) draw) =>
      StreamBuilder<Duration?>(
        stream: _audio.durationStream,
        initialData: _currentTrackDuration,
        builder: (_, total) => StreamBuilder<Duration>(
          stream: _audio.positionStream,
          initialData: _audio.position,
          builder: (_, value) {
            final duration =
                total.data ?? _currentTrackDuration ?? Duration.zero;
            final position = value.data ?? Duration.zero;
            final progress = duration.inMilliseconds <= 0
                ? 0.0
                : (position.inMilliseconds / duration.inMilliseconds).clamp(
                    0.0,
                    1.0,
                  );
            return draw(position, duration, progress);
          },
        ),
      );

  Widget _timeline() => _playhead((position, total, fraction) {
    final s = _style;
    final wave = s == PlayerStyle.encore;
    final accent = s == PlayerStyle.pulse && !_isLight
        ? const Color(0xffd7b2eb)
        : _palette.accent;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 23),
      child: Column(
        children: [
          CustomPaint(
            painter: wave ? _WavePainter(fraction, accent) : null,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: wave ? 0 : 3,
                activeTrackColor: accent,
                inactiveTrackColor: _borderColor,
                thumbColor: accent,
                overlayColor: accent.withValues(alpha: .12),
                thumbShape: RoundSliderThumbShape(
                  enabledThumbRadius: wave ? 0 : 5,
                ),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              ),
              child: Slider(
                padding: EdgeInsets.symmetric(vertical: wave ? 25 : 15),
                value: fraction,
                onChanged: total.inMilliseconds > 0
                    ? (v) => _audio.seek(total * v)
                    : null,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _line(_time(position), size: 12, color: _subtextColor),
              _line(_time(total), size: 12, color: _subtextColor),
            ],
          ),
        ],
      ),
    );
  });

  Widget _record(Song song, double size) {
    const start = math.pi / 2;
    const sweep = math.pi * 2;
    final disc = _cover(
      song.artwork,
      size * .62,
      size * .62,
      circle: true,
      key: _playerArtKey,
    );
    final next = _upcomingQueue.firstOrNull;
    final prior =
        _playbackHistoryIndex > 0 &&
            _playbackHistoryIndex <= _playbackHistory.length
        ? _playbackHistory[_playbackHistoryIndex - 1]
        : null;
    return SizedBox(
      width: double.infinity,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (prior != null)
            Positioned(
              left: -size * .18,
              child: GestureDetector(
                onTap: _previous,
                child: _cover(
                  prior.artwork,
                  size * .38,
                  size * .38,
                  circle: true,
                ),
              ),
            ),
          if (next != null)
            Positioned(
              right: -size * .18,
              child: GestureDetector(
                onTap: _next,
                child: _cover(
                  next.artwork,
                  size * .38,
                  size * .38,
                  circle: true,
                ),
              ),
            ),
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white54),
              gradient: const SweepGradient(
                colors: [
                  Color(0xdd393443),
                  Color(0xff13131a),
                  Color(0xcc564969),
                  Color(0xff242029),
                  Color(0xdd393443),
                ],
              ),
            ),
            child: _playhead((position, total, fraction) {
              void scrub(Offset point) {
                if (total <= Duration.zero) return;
                final a =
                    ((point - Offset(size / 2, size / 2)).direction - start) %
                    (math.pi * 2);
                _audio.seek(total * (a / sweep).clamp(0.0, 1.0));
              }

              return Semantics(
                label: 'Seek',
                value: _time(position),
                increasedValue: _time(total * math.min(1.0, fraction + .05)),
                decreasedValue: _time(total * math.max(0.0, fraction - .05)),
                onIncrease: () =>
                    _audio.seek(total * math.min(1.0, fraction + .05)),
                onDecrease: () =>
                    _audio.seek(total * math.max(0.0, fraction - .05)),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) => scrub(d.localPosition),
                      onPanUpdate: (d) => scrub(d.localPosition),
                      child: SizedBox.square(
                        dimension: size,
                        child: Center(
                          child: Transform.rotate(
                            angle: math.pi,
                            child: SizedBox.square(
                              dimension: size * .82,
                              child: CircularProgressIndicator(
                                value: fraction,
                                backgroundColor: Colors.white24,
                                color: const Color(0xffaed6ff),
                                strokeWidth: 2.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    disc,
                    Align(
                      alignment: const Alignment(0, .87),
                      child: Container(
                        color: const Color(0xff191921),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: _line(
                          _time(position),
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// A stylized waveform. The elapsed time and the hit target come from the slider.
class _WavePainter extends CustomPainter {
  const _WavePainter(this.fraction, this.color);
  final double fraction;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (double x = 2; x < size.width; x += 6) {
      final amplitude =
          3 + math.sin(x * 4.1).abs() * 10 + math.cos(x * .12).abs() * 6;
      pen.color = x <= size.width * fraction
          ? color
          : color.withValues(alpha: .25);
      canvas.drawLine(
        Offset(x, size.height / 2 - amplitude),
        Offset(x, size.height / 2 + amplitude),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      fraction != old.fraction || color != old.color;
}
