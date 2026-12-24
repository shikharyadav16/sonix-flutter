part of 'main.dart';

enum _VoiceStep { starting, listening, finding, results, retry, typing }

class JarvisListeningOverlay extends StatefulWidget {
  const JarvisListeningOverlay({
    super.key,
    required this.recent,
    required this.hasHistory,
    required this.wakeWord,
    required this.search,
    required this.add,
  });
  final List<Song> recent;
  final bool hasHistory, wakeWord;
  final Future<List<Song>> Function(String) search;
  final ValueChanged<Song> add;

  @override
  State<JarvisListeningOverlay> createState() => _VoiceState();
}

class _VoiceState extends State<JarvisListeningOverlay>
    with SingleTickerProviderStateMixin {
  final _jarvis = JarvisService.instance;
  final _subs = <StreamSubscription<dynamic>>[];
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3500),
  )..repeat();
  _VoiceStep _step = _VoiceStep.starting;
  double _level = 0;
  String _words = '';
  String _error = '';
  List<Song> _matches = [];
  Timer? _deadline;
  int _session = 0;
  bool _closing = false;
  bool get _active => mounted && !_closing;
  bool get _listening => _active && _step == _VoiceStep.listening;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _subs.addAll([
      _jarvis.onSpeechPartial.listen((s) {
        if (_listening) setState(() => _words = s);
      }),
      _jarvis.onSpeechReady.listen((_) {
        if (!_listening) return;
        setState(() => _ready = true);
        _deadline?.cancel();
        _deadline = Timer(
          const Duration(seconds: AppConstants.jarvisMaxSpeechDurationSeconds),
          _finishListening,
        );
      }),
      _jarvis.onSpeechRms.listen((rms) {
        if (_listening) setState(() => _level = ((rms + 2) / 12).clamp(0, 1));
      }),
      _jarvis.onSpeechResult.listen((s) {
        if (_listening) _find(s.trim().isEmpty ? _words : s);
      }),
      _jarvis.onSpeechError.listen((error) {
        if (!_listening) return;
        if (_words.trim().isNotEmpty) {
          _find(_words);
        } else {
          _retry(error);
        }
      }),
    ]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _begin(greet: widget.wakeWord);
    });
  }

  @override
  void dispose() {
    _closing = true;
    _deadline?.cancel();
    for (final sub in _subs) {
      sub.cancel();
    }
    _spin.dispose();
    super.dispose();
  }

  Future<void> _begin({bool greet = false}) async {
    final id = ++_session;
    _deadline?.cancel();
    setState(() {
      _words = '';
      _error = '';
      _level = 0;
      _ready = false;
      _step = _VoiceStep.starting;
    });
    if (defaultTargetPlatform != TargetPlatform.android) {
      _type();
      return;
    }
    final access =
        await _jarvis.hasMicrophonePermission() ||
        await _jarvis.requestMicrophonePermission();
    if (!_active || id != _session) return;
    if (!access) {
      _retry('Allow microphone access in Android settings, or type a song.');
      return;
    }
    if (greet) {
      await _jarvis.playRandomGreetingSound().timeout(
        const Duration(seconds: 5),
        onTimeout: _jarvis.stopGreetingAudio,
      );
    }
    if (!_active || id != _session) return;
    setState(() => _step = _VoiceStep.listening);
    _deadline = Timer(const Duration(seconds: 6), () {
      if (_listening && !_ready) {
        _retry('The microphone did not start. Try again or type a song.');
      }
    });
    final started = await _jarvis.startSpeechRecognition();
    if (id == _session && _listening && !started) {
      _retry(
        'Speech recognition is unavailable. Check your Android voice input service.',
      );
    }
  }

  void _finishListening() {
    if (!_listening) return;
    _deadline?.cancel();
    _jarvis.stopSpeechRecognition();
    _deadline = Timer(const Duration(seconds: 2), () {
      if (_listening) _find(_words);
    });
  }

  void _retry(String reason) {
    if (!_active) return;
    _session++;
    _deadline?.cancel();
    _jarvis.cancelSpeechRecognition();
    setState(() {
      _step = _VoiceStep.retry;
      _error = switch (reason) {
        'No speech input' ||
        'No speech match' => 'I didn’t catch that. Tap the mic to try again.',
        'Network error' ||
        'Network timeout' => 'Check your connection and try again.',
        'RecognitionService busy' =>
          'The microphone is busy. Tap to try again.',
        _ => reason,
      };
      _level = 0;
    });
    // A failed hands-free command should not leave playback and the wake
    // listener paused until the user physically dismisses this route.
    if (widget.wakeWord) {
      _deadline = Timer(const Duration(seconds: 10), () {
        if (_active &&
            _step == _VoiceStep.retry &&
            ModalRoute.of(context)?.isCurrent == true) {
          _exit();
        }
      });
    }
  }

  void _type() {
    _session++;
    _deadline?.cancel();
    _jarvis.cancelSpeechRecognition();
    _jarvis.stopAllJarvisAudio();
    setState(() => _step = _VoiceStep.typing);
  }

  void _exit([Song? song]) {
    if (!_active) return;
    _closing = true;
    _deadline?.cancel();
    Navigator.pop(context, song);
  }

  Future<void> _find(String value) async {
    if (!_active ||
        (_step != _VoiceStep.listening && _step != _VoiceStep.typing)) {
      return;
    }
    final spoken = _step == _VoiceStep.listening;
    final query = value.trim();
    if (query.isEmpty) {
      _retry('No speech input');
      return;
    }
    final id = ++_session;
    _deadline?.cancel();
    FocusScope.of(context).unfocus();
    setState(() {
      _step = _VoiceStep.finding;
      _level = 0;
      _words = query;
    });
    await _jarvis.cancelSpeechRecognition();
    if (!_active || id != _session) return;
    if (widget.wakeWord && spoken) _jarvis.playRandomRequestSound();
    try {
      final results = await widget.search(query);
      if (!_active || id != _session) return;
      if (results.isEmpty) {
        _retry('No matches. Try the title and artist together.');
        return;
      }
      setState(() {
        _matches = results;
        _step = _VoiceStep.results;
      });
      // Keep the hands-free flow while allowing another match or cancel.
      if (spoken) {
        _deadline = Timer(const Duration(milliseconds: 2200), () {
          if (_active &&
              _step == _VoiceStep.results &&
              ModalRoute.of(context)?.isCurrent == true) {
            _exit(_matches.first);
          }
        });
      }
    } catch (_) {
      if (_active && id == _session) {
        _retry(
          'Couldn’t reach the music catalog. Check your connection and try again.',
        );
      }
    } finally {
      if (_active && id == _session) _jarvis.stopRequestSound();
    }
  }

  Widget _art(Song song, double size) {
    final placeholder = Container(
      width: size,
      height: size,
      color: const Color(0xff26274a),
      child: const Icon(PhosphorIconsFill.vinylRecord, color: Colors.white70),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .2),
      child: song.artwork.isEmpty
          ? placeholder
          : Image.network(
              song.artwork,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }

  Widget _songs(String title, Iterable<Song> songs) => Container(
    padding: const EdgeInsets.fromLTRB(14, 15, 14, 10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: Colors.white12),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x99232440), Color(0x771e205a)],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        for (final song in songs)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _art(song, 46),
            title: Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              song.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Colors.white60),
            ),
            trailing: const Icon(
              PhosphorIconsFill.play,
              size: 16,
              color: Colors.white70,
            ),
            onTap: () => _exit(song),
          ),
      ],
    ),
  );

  Widget _results(double size) {
    final song = _matches.first;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 28),
      children: [
        Center(
          child: TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 950),
            tween: Tween(begin: 0, end: 1),
            curve: Curves.easeOutCubic,
            builder: (_, v, child) => CustomPaint(
              foregroundPainter: _SparklePainter(v),
              child: Opacity(
                opacity: v,
                child: Transform.scale(scale: .72 + .28 * v, child: child),
              ),
            ),
            child: _art(song, size * .64),
          ),
        ),
        const SizedBox(height: 30),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 26,
                      letterSpacing: -.75,
                    ),
                  ),
                  Text(
                    song.artist,
                    style: const TextStyle(color: Colors.white70, fontSize: 15),
                  ),
                ],
              ),
            ),
            IconButton.filled(
              tooltip: 'Play',
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
                minimumSize: const Size.square(56),
              ),
              onPressed: () => _exit(song),
              icon: const Icon(PhosphorIconsFill.play),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () {
              _deadline?.cancel();
              widget.add(song);
            },
            icon: const Icon(PhosphorIconsRegular.plus, size: 18),
            label: const Text('Add to Playlist'),
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white12,
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (_matches.length > 1) _songs('More matches', _matches.skip(1)),
        TextButton.icon(
          onPressed: _begin,
          icon: const Icon(PhosphorIconsRegular.microphone),
          label: const Text('Listen again'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = switch (_step) {
      _VoiceStep.starting => 'Jarvis',
      _VoiceStep.listening => _ready ? 'Listening' : 'Starting microphone',
      _VoiceStep.finding => 'Searching songs',
      _VoiceStep.retry => 'Try again',
      _VoiceStep.typing => 'Find a song',
      _VoiceStep.results => 'Song found',
    };
    final size = math.min(440.0, MediaQuery.sizeOf(context).width);
    final listening = _step == _VoiceStep.listening && _ready;
    return PopScope<Song>(
      onPopInvokedWithResult: (pop, _) {
        if (pop) {
          _closing = true;
          _deadline?.cancel();
        }
      },
      child: Theme(
        data: ThemeData(
          brightness: Brightness.dark,
          fontFamily: 'DMSans',
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xff7186ff),
            brightness: Brightness.dark,
          ),
        ),
        child: Scaffold(
          backgroundColor: const Color(0xff03040e),
          body: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(.86, -1.1),
                radius: .9,
                colors: [
                  Color(0xff2e349b),
                  Color(0xff080a24),
                  Color(0xff02030c),
                ],
              ),
            ),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(.1, 1.26),
                  radius: .86,
                  colors: [Color(0xb83b3edb), Colors.transparent],
                ),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Type a song',
                            onPressed: _type,
                            icon: const Icon(PhosphorIconsRegular.keyboard),
                          ),
                          Expanded(
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                status,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close Jarvis',
                            onPressed: () => _exit(),
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white10,
                            ),
                            icon: const Icon(PhosphorIconsRegular.x, size: 18),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _step == _VoiceStep.results
                          ? _results(size)
                          : LayoutBuilder(
                              builder: (_, constraints) => SingleChildScrollView(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: constraints.maxHeight,
                                  ),
                                  child: Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 550,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        width: size * (listening ? .89 : .61),
                                        height: size * (listening ? .89 : .61),
                                        child: CustomPaint(
                                          painter: _VoiceRing(
                                            _spin,
                                            _level,
                                            _step == _VoiceStep.finding,
                                          ),
                                          child: Center(
                                            child: IconButton(
                                              tooltip: _step == _VoiceStep.retry
                                                  ? 'Try again'
                                                  : 'Finish listening',
                                              icon: Icon(
                                                _step == _VoiceStep.finding
                                                    ? PhosphorIconsRegular
                                                          .magnifyingGlass
                                                    : PhosphorIconsFill
                                                          .microphone,
                                                size: 38,
                                                color: Colors.white,
                                              ),
                                              onPressed:
                                                  _step == _VoiceStep.retry ||
                                                      _step == _VoiceStep.typing
                                                  ? _begin
                                                  : listening
                                                  ? _finishListening
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (_step == _VoiceStep.typing)
                                        TextField(
                                          autofocus: true,
                                          textInputAction:
                                              TextInputAction.search,
                                          onSubmitted: _find,
                                          decoration: const InputDecoration(
                                            hintText: 'Song or artist',
                                            prefixIcon: Icon(
                                              PhosphorIconsRegular
                                                  .magnifyingGlass,
                                            ),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.all(
                                                Radius.circular(16),
                                              ),
                                            ),
                                          ),
                                        )
                                      else
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          child: Text(
                                            _step == _VoiceStep.retry
                                                ? _error
                                                : _words.isNotEmpty
                                                ? _words
                                                : 'Say a song title or artist',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color:
                                                  _words.isEmpty ||
                                                      _step == _VoiceStep.retry
                                                  ? Colors.white70
                                                  : Colors.white,
                                              fontSize:
                                                  _words.isEmpty ||
                                                      _step == _VoiceStep.retry
                                                  ? 17
                                                  : 24,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      if (_step == _VoiceStep.retry)
                                        TextButton(
                                          onPressed: _type,
                                          child: const Text('Type instead'),
                                        ),
                                      if (!listening &&
                                          _step != _VoiceStep.typing &&
                                          widget.recent.isNotEmpty)
                                        _songs(
                                          widget.hasHistory
                                              ? 'Recently played'
                                              : 'Trending now',
                                          widget.recent.take(1),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VoiceRing extends CustomPainter {
  _VoiceRing(this.spin, this.level, this.finding) : super(repaint: spin);
  final Animation<double> spin;
  final double level;
  final bool finding;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final phase = spin.value * math.pi * 2;
    final r =
        size.shortestSide * (.355 + .043 * level + .008 * math.sin(phase * 2));
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r * 1.5,
      Paint()
        ..shader = RadialGradient(
          colors: const [
            Color(0xff000008),
            Color(0xff06052a),
            Color(0x55413afa),
            Colors.transparent,
          ],
          stops: const [0, .55, .7, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r * 1.5)),
    );
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(phase * (finding ? 2 : 1));
    canvas.translate(-c.dx, -c.dy);
    final spectrum = const SweepGradient(
      colors: [
        Color(0xff04dbd1),
        Color(0xff4876ef),
        Color(0xffef36ff),
        Color(0xff26c7fa),
        Color(0xff0ba183),
        Color(0xff4c31ed),
        Color(0xff04dbd1),
      ],
    ).createShader(rect);
    final wave = Path();
    for (var i = 0; i <= 120; i++) {
      final a = math.pi * 2 * i / 120;
      final rad =
          r *
          (1 +
              (.025 + .075 * level) * math.sin(3 * a + phase) +
              .025 * math.cos(5 * a - phase));
      final p = c + Offset.fromDirection(a, rad);
      if (i == 0) {
        wave.moveTo(p.dx, p.dy);
      } else {
        wave.lineTo(p.dx, p.dy);
      }
    }
    wave.close();
    for (final factor in [.21, .085, .03]) {
      canvas.drawPath(
        wave,
        Paint()
          ..style = PaintingStyle.stroke
          ..shader = spectrum
          ..strokeWidth = r * factor
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * factor * .8),
      );
    }
    canvas.restore();
    canvas.drawCircle(
      c,
      r * .945,
      Paint()
        ..shader = const RadialGradient(
          colors: [Colors.black, Color(0xff020310), Color(0x00020310)],
          stops: [0, .88, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_VoiceRing old) =>
      old.level != level || old.finding != finding || old.spin != spin;
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(this.value);
  final double value;
  @override
  void paint(Canvas canvas, Size size) {
    if (value >= 1) return;
    final random = math.Random(29);
    final paint = Paint()
      ..color = Color.lerp(
        Colors.white,
        Colors.lightBlueAccent,
        value,
      )!.withValues(alpha: 1 - value);
    for (int i = 0; i < 360; i++) {
      final a = random.nextDouble() * math.pi * 2;
      final p =
          size.center(Offset.zero) +
          Offset.fromDirection(
            a,
            size.width * (.07 + value * (.26 + .42 * random.nextDouble())),
          );
      canvas.drawCircle(p, random.nextDouble() * 2.9, paint);
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => value != old.value;
}
