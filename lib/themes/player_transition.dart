part of '../main.dart';

extension _PlayerTransition on _SonixHomeState {
  // Measure the two endpoints in their own untransformed coordinate spaces.
  // This also accounts for the safe area, dock, album frames and scroll offset.
  Rect? _boundsIn(GlobalKey key, GlobalKey parent) {
    final box = key.currentContext?.findRenderObject();
    final root = parent.currentContext?.findRenderObject();
    if (box is! RenderBox ||
        root is! RenderBox ||
        !box.hasSize ||
        !box.attached ||
        !root.attached) {
      return null;
    }
    return MatrixUtils.transformRect(
      box.getTransformTo(root),
      Offset.zero & box.size,
    );
  }

  void _startPlayerDrag() {
    _draggingPlayer = true;
    _dragFromPlayer = _playerProgress.value >= .5;
    _playerDragDistance = 0;
    _playerProgress.stop();
    _mountPlayer();
  }

  void _movePlayer(double dy) {
    final travel =
        _boundsIn(_miniBoundsKey, _playerStageKey)?.top ??
        MediaQuery.sizeOf(context).height;
    _playerDragDistance += dy;
    _playerProgress.value -= dy / math.max(1.0, travel);
  }

  void _finishPlayerDrag(double velocity) {
    if (_dragFromPlayer &&
        !_fullScreenLyrics &&
        _playerProgress.value >= .995 &&
        (_playerDragDistance < -60 || velocity < -350)) {
      _settlePlayer(true);
      _expandQueue();
      return;
    }
    final expand = velocity.abs() > 350
        ? velocity < 0
        : _playerProgress.value >= (_dragFromPlayer ? .65 : .35);
    _settlePlayer(expand);
  }

  Widget _dragSurface(Widget child) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onVerticalDragStart: (_) => _startPlayerDrag(),
    onVerticalDragUpdate: (details) => _movePlayer(details.delta.dy),
    onVerticalDragEnd: (details) =>
        _finishPlayerDrag(details.primaryVelocity ?? 0),
    onVerticalDragCancel: () {
      if (_draggingPlayer && !_dragFromScroll) _settlePlayer(_dragFromPlayer);
    },
    child: child,
  );

  // A tall player can scroll its contents. Hand a downward pull at the top
  // edge to the panel, keeping the lyrics and queue scroll views independent.
  Widget _playerScroll({required Widget child}) =>
      NotificationListener<ScrollNotification>(
        onNotification: (event) {
          if (event.depth != 0 || event.metrics.axis != Axis.vertical) {
            return false;
          }
          if (event is OverscrollNotification &&
              event.dragDetails != null &&
              event.overscroll < 0) {
            if (!_dragFromScroll) {
              _startPlayerDrag();
              _dragFromScroll = true;
            }
            _movePlayer(-event.overscroll);
          } else if (_dragFromScroll &&
              event is ScrollUpdateNotification &&
              event.dragDetails != null) {
            _movePlayer(event.dragDetails!.delta.dy);
          } else if (_dragFromScroll && event is ScrollEndNotification) {
            _finishPlayerDrag(event.dragDetails?.primaryVelocity ?? 0);
          }
          return false;
        },
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: child,
        ),
      );

  Widget _draggableMini(Song song) => _dragSurface(
    FadeTransition(
      key: _miniBoundsKey,
      opacity: Tween(begin: 1.0, end: 0.0)
          .chain(CurveTween(curve: const Interval(0, .14)))
          .animate(_playerProgress),
      child: _miniPlayer(song),
    ),
  );

  double _artRadius(bool mini) {
    final s = _style;
    if (s == PlayerStyle.orbit ||
        s == PlayerStyle.press ||
        (mini
            ? s == PlayerStyle.catalog
            : s == PlayerStyle.prism || s == PlayerStyle.stereo)) {
      return double.infinity;
    }
    if (mini) return s.edition ? 8 : math.min(s.radius, 15);
    return switch (s) {
      PlayerStyle.grove => 38,
      PlayerStyle.flux => 30,
      PlayerStyle.pulse => 36,
      PlayerStyle.bloom || PlayerStyle.backstage => 0,
      PlayerStyle.live ||
      PlayerStyle.noir ||
      PlayerStyle.sunset => _isLight ? 22 : 0,
      _ => s.radius,
    };
  }

  Widget _playerTransition(Song song) => _dragSurface(
    AnimatedBuilder(
      animation: _playerProgress,
      child: RepaintBoundary(key: _playerBoundsKey, child: _styledPlayer()),
      builder: (_, player) {
        final t = _playerProgress.value;
        final mini = _boundsIn(_miniBoundsKey, _playerStageKey);
        final source = _boundsIn(_miniArtKey, _playerStageKey);
        final target = _boundsIn(_playerArtKey, _playerBoundsKey);
        final travel = mini?.top ?? MediaQuery.sizeOf(context).height;
        final top = travel * (1 - t);
        final inset = math.max(0.0, 1 - t * 2.2);
        final height = MediaQuery.sizeOf(context).height;
        final bottom = (height - (mini?.bottom ?? height)) * inset;
        final controls = const Interval(
          .65,
          .97,
          curve: Curves.easeInOut,
        ).transform(t);
        return Stack(
          fit: StackFit.expand,
          children: [
            if (t > 0 && t < 1)
              Positioned(
                top: top,
                bottom: bottom,
                left: (mini?.left ?? 0) * inset,
                right: (mini?.left ?? 0) * inset,
                child: Opacity(
                  opacity: (t / .16).clamp(0, 1),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        _style.radius * inset,
                      ),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color.lerp(_cardBg, _bg, t)!,
                          Color.lerp(_cardBg, _bg, math.min(1.0, t * 2))!,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            // Keep the full layout mounted and at its final size during a drag.
            // Reflowing the controls into the shrinking panel would cause jumps.
            Positioned.fill(
              key: const ValueKey('expanded-panel'),
              child: Transform.translate(
                offset: Offset(0, top),
                child: IgnorePointer(
                  ignoring: t < 1,
                  child: Opacity(opacity: controls, child: player),
                ),
              ),
            ),
            if (t > 0 && t < .99 && source != null && mini != null)
              _movingCover(song, source, mini, target, top, height - bottom, t),
          ],
        );
      },
    ),
  );

  Widget _movingCover(
    Song song,
    Rect from,
    Rect mini,
    Rect? measured,
    double top,
    double bottom,
    double t,
  ) {
    final hasArt =
        measured != null &&
        !_fullScreenLyrics &&
        measured.top >= 0 &&
        measured.left >= -1;
    final to = hasArt
        ? measured
        : Rect.fromLTWH(24, 96, mini.width * .8, mini.width * .8);
    final grow = const Interval(0, .84, curve: Curves.easeOutSine).transform(t);
    final y = ui.lerpDouble(from.top - mini.top, to.top, math.min(1, t / .79))!;
    // Portrait artwork grows out of a square thumbnail. Keep the whole
    // image inside the rising panel, clear of the navigation controls.
    final width = ui.lerpDouble(from.width, to.width, grow)!;
    final height = to.height > to.width
        ? width +
              (to.height - to.width) *
                  const Interval(.38, .86, curve: Curves.easeInOut).transform(t)
        : ui.lerpDouble(from.height, to.height, grow)!;
    final available = math.max(1.0, bottom - top - y);
    final rect = Rect.fromLTWH(
      ui.lerpDouble(from.left, to.left, grow)!,
      top + y,
      width,
      math.min(height, available),
    );
    final radius =
        ui.lerpDouble(
          math.min(_artRadius(true), from.shortestSide / 2) / from.shortestSide,
          math.min(_artRadius(false), to.shortestSide / 2) / to.shortestSide,
          grow,
        )! *
        rect.shortestSide;
    return Positioned.fromRect(
      rect: rect,
      child: IgnorePointer(
        child: Opacity(
          key: const ValueKey('moving-cover'),
          opacity:
              1 - Interval(hasArt ? .84 : .52, hasArt ? .99 : .75).transform(t),
          child: _cover(song.artwork, rect.width, rect.height, radius: radius),
        ),
      ),
    );
  }
}
