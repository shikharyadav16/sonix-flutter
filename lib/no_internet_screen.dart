import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

/// Visual counterpart to [OnboardingScreen] and [UpdateRequiredScreen] shown
/// whenever there is no internet connection. Intentionally contains NO buttons
/// — recovery happens automatically once connectivity returns.
class NoInternetScreen extends StatefulWidget {
  const NoInternetScreen({
    super.key,
    this.embedded = false,
  });

  /// When true, renders cleanly inside an existing [Scaffold] body (e.g.
  /// replacing Home / Search / Liked Songs while keeping the bottom navigation
  /// dock visible so Offline Songs, Equalizer, and Settings remain reachable).
  final bool embedded;

  @override
  State<NoInternetScreen> createState() => _NoInternetScreenState();
}

class _NoInternetScreenState extends State<NoInternetScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _heroImages = [
    'assets/onboarding/c0.jpg',
    'assets/onboarding/c1.jpg',
    'assets/onboarding/c3.jpg',
    'assets/onboarding/c4.jpg',
    'assets/onboarding/c5.jpg',
    'assets/onboarding/c11.jpg',
    'assets/onboarding/c14.jpg',
    'assets/onboarding/c23.jpg',
    'assets/onboarding/c25.jpg',
    'assets/onboarding/c28.jpg',
    'assets/onboarding/c30.jpg',
  ];

  static const Duration _slideInterval = Duration(seconds: 3);
  static const Duration _dissolveDuration = Duration(milliseconds: 800);

  static const String _displayFont = 'Montserrat';
  static const String _heroFont = 'Outfit';
  static const String _uiFont = 'PlusJakartaSans';
  static const String _labelFont = 'DMSans';

  Timer? _slideshowTimer;
  late final AnimationController _pulseCtrl;
  int _currentIndex = 0;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _slideshowTimer = Timer.periodic(_slideInterval, (_) {
      if (!mounted) return;
      setState(() {
        _currentIndex = (_currentIndex + 1) % _heroImages.length;
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    for (final path in _heroImages) {
      unawaited(precacheImage(AssetImage(path), context));
    }
  }

  @override
  void dispose() {
    _slideshowTimer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    final ink = isLight ? const Color(0xfff1f5f9) : const Color(0xff080808);
    final sheetBg = isLight ? Colors.white : const Color(0xff101115);
    final sheetBorder = isLight
        ? const Color(0x14000000)
        : const Color(0x1affffff);
    final titleColor = isLight ? const Color(0xff111827) : Colors.white;
    final muted = isLight ? const Color(0xff5f6b7a) : const Color(0xff9296a1);
    final accent = isLight ? const Color(0xff4f46e5) : const Color(0xff6366f1);
    final noteColor = isLight
        ? const Color(0x1a4f46e5)
        : const Color(0x1c818cf8);
    final badgeBg = isLight
        ? const Color(0x0f4f46e5)
        : const Color(0x1f6366f1);
    final badgeBorder = isLight
        ? const Color(0x2b4f46e5)
        : const Color(0x40818cf8);
    final badgeText = isLight
        ? const Color(0xff4338ca)
        : const Color(0xffa5b4fc);
    final subtleNote = isLight
        ? const Color(0xff64748b)
        : const Color(0xff6b6f7a);

    const sheetRadius = 36.0;
    const sheetOverlap = 34.0;

    final body = ColoredBox(
      color: ink,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final totalH = constraints.maxHeight;
          final heroHeight = widget.embedded
              ? (totalH * 0.43).clamp(150.0, 360.0)
              : (totalH * 0.49).clamp(240.0, 460.0);

          return Stack(
            children: [
              // -----------------------------------------------------------
              // 1. Upper full-bleed cross-dissolving cover showcase
              // -----------------------------------------------------------
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: heroHeight + sheetOverlap,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedSwitcher(
                      duration: _dissolveDuration,
                      switchInCurve: Curves.easeInOut,
                      switchOutCurve: Curves.easeInOut,
                      layoutBuilder: (currentChild, previousChildren) =>
                          Stack(
                            fit: StackFit.expand,
                            children: [
                              ...previousChildren,
                              ?currentChild,
                            ],
                          ),
                      transitionBuilder: (child, animation) =>
                          FadeTransition(opacity: animation, child: child),
                      child: Image.asset(
                        _heroImages[_currentIndex],
                        key: ValueKey<String>(_heroImages[_currentIndex]),
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -0.25),
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) =>
                            Container(color: const Color(0xff080808)),
                      ),
                    ),

                    // Subtle top vignette for status bar readability
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.center,
                          colors: [
                            Color(0x88080808),
                            Color(0x00080808),
                          ],
                        ),
                      ),
                    ),

                    // Bottom scrim so the caption pops over every cover photo
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.32, 0.78, 1.0],
                          colors: [
                            Color(0x00080808),
                            Color(0xAD080808),
                            Color(0xEB080808),
                          ],
                        ),
                      ),
                    ),

                    // Centered hero caption above the curved seam
                    Positioned(
                      left: 28,
                      right: 28,
                      bottom: sheetOverlap + 24,
                      child: Text(
                        "You're not connected\nto the internet.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: _heroFont,
                          fontSize: widget.embedded ? 17.5 : 18.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                          height: 1.28,
                          color: Colors.white,
                          shadows: const [
                            Shadow(
                              color: Color(0xAA000000),
                              blurRadius: 14,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // -----------------------------------------------------------
              // 2. Bottom overlapping rounded sheet (light & dark adaptive)
              // -----------------------------------------------------------
              Positioned(
                top: heroHeight,
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: sheetBg,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(sheetRadius),
                    ),
                    border: Border(
                      top: BorderSide(color: sheetBorder, width: 1),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isLight
                            ? const Color(0x24000000)
                            : const Color(0x99000000),
                        blurRadius: 28,
                        offset: const Offset(0, -8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(sheetRadius),
                    ),
                    child: Stack(
                      children: [
                        // Subtle ambient glow inside top-left edge of sheet
                        Positioned(
                          top: -90,
                          left: -60,
                          width: 240,
                          height: 200,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    accent.withValues(
                                      alpha: isLight ? .10 : .14,
                                    ),
                                    accent.withValues(alpha: 0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Decorative outlined musical note on right edge
                        Positioned(
                          top: 26,
                          right: -24,
                          child: IgnorePointer(
                            child: Transform.rotate(
                              angle: -0.14,
                              child: _NoInternetMusicNote(
                                size: 132,
                                color: noteColor,
                              ),
                            ),
                          ),
                        ),

                        // Buttonless offline message
                        SafeArea(
                          top: false,
                          bottom: !widget.embedded,
                          child: LayoutBuilder(
                            builder: (context, sheetConstraints) =>
                                SingleChildScrollView(
                                  padding: EdgeInsets.fromLTRB(
                                    28,
                                    widget.embedded ? 26 : 30,
                                    28,
                                    widget.embedded ? 22 : 28,
                                  ),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight:
                                          (sheetConstraints.maxHeight -
                                                  (widget.embedded ? 48 : 58))
                                              .clamp(0.0, double.infinity),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            // Brand eyebrow
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  PhosphorIconsFill.musicNote,
                                                  size: 13,
                                                  color: muted,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'SONIX MUSIC',
                                                  style: TextStyle(
                                                    fontFamily: _uiFont,
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 2.6,
                                                    color: muted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),

                                            // Display heading
                                            Text(
                                              'NO INTERNET',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontFamily: _displayFont,
                                                fontSize: widget.embedded
                                                    ? 23.5
                                                    : 26,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 1.6,
                                                color: titleColor,
                                              ),
                                            ),
                                            const SizedBox(height: 10),

                                            // Explanatory subtitle
                                            Text(
                                              "Something went wrong. Try refreshing the page or checking your internet connection. We'll see you in a moment!",
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontFamily: _uiFont,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w500,
                                                color: muted,
                                                height: 1.45,
                                              ),
                                            ),
                                            const SizedBox(height: 22),

                                            // Non-interactive status pill (NOT a button)
                                            Center(
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 16,
                                                      vertical: 9,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: badgeBg,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        999,
                                                      ),
                                                  border: Border.all(
                                                    color: badgeBorder,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    FadeTransition(
                                                      opacity: Tween<double>(
                                                        begin: 0.4,
                                                        end: 1.0,
                                                      ).animate(_pulseCtrl),
                                                      child: Icon(
                                                        PhosphorIconsBold
                                                            .wifiSlash,
                                                        size: 16,
                                                        color: badgeText,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      'Waiting for connection...',
                                                      style: TextStyle(
                                                        fontFamily: _labelFont,
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        letterSpacing: 0.2,
                                                        color: badgeText,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),

                                        // Subtle non-interactive footnote
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 24,
                                          ),
                                          child: Text(
                                            widget.embedded
                                                ? 'Offline Songs, Equalizer, and Settings are still available.'
                                                : 'Connect to the internet to continue to Sonix Music.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontFamily: _labelFont,
                                              color: subtleNote,
                                              fontSize: 11.5,
                                            ),
                                          ),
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
            ],
          );
        },
      ),
    );

    if (widget.embedded) return body;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: ink,
          body: body,
        ),
      ),
    );
  }
}

/// Outlined double-beamed eighth-note watermark matching the signup and update screens.
class _NoInternetMusicNote extends StatelessWidget {
  const _NoInternetMusicNote({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _NoInternetMusicNotePainter(color: color)),
    );
  }
}

class _NoInternetMusicNotePainter extends CustomPainter {
  const _NoInternetMusicNotePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.042
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final beamLeftTop = Offset(s * 0.36, s * 0.20);
    final beamRightTop = Offset(s * 0.86, s * 0.11);
    final beamLeftBot = Offset(s * 0.36, s * 0.31);
    final beamRightBot = Offset(s * 0.86, s * 0.22);

    final beam = Path()
      ..moveTo(beamLeftTop.dx, beamLeftTop.dy)
      ..lineTo(beamRightTop.dx, beamRightTop.dy)
      ..lineTo(beamRightBot.dx, beamRightBot.dy)
      ..lineTo(beamLeftBot.dx, beamLeftBot.dy)
      ..close();
    canvas.drawPath(beam, paint);

    canvas.drawLine(beamLeftBot, Offset(s * 0.36, s * 0.72), paint);
    canvas.drawLine(beamRightBot, Offset(s * 0.86, s * 0.63), paint);

    void drawNoteHead(Offset center) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(-math.pi / 9);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: s * 0.24,
          height: s * 0.17,
        ),
        paint,
      );
      canvas.restore();
    }

    drawNoteHead(Offset(s * 0.25, s * 0.73));
    drawNoteHead(Offset(s * 0.75, s * 0.64));
  }

  @override
  bool shouldRepaint(covariant _NoInternetMusicNotePainter oldDelegate) =>
      oldDelegate.color != color;
}
