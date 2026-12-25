import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

import 'auth_service.dart';
import 'user_storage.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onComplete});

  final ValueChanged<UserProfile> onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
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

  // Bundled local font families (instant, zero network flicker)
  static const String _displayFont = 'Montserrat';
  static const String _heroFont = 'Outfit';
  static const String _uiFont = 'PlusJakartaSans';
  static const String _buttonFont = 'DMSans';

  Timer? _slideshowTimer;
  int _currentIndex = 0;
  bool _precached = false;

  bool _isSubmitting = false;
  String _selectedLanguage = 'English';
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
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
    super.dispose();
  }

  Future<void> _signInWithGoogle() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final profile = await AuthService.instance.signInWithGoogle(
        language: _selectedLanguage,
      );
      if (!mounted) return;
      if (profile == null) {
        setState(() => _isSubmitting = false);
        return;
      }
      widget.onComplete(profile);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Could not sign in with Google. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xff080808);
    const sheetBg = Color(0xff101115);
    const pillIdleBg = Color(0xff181920);
    const muted = Color(0xff9296a1);
    const outlineButtonBorder = Color(0xffc7cfd9);
    const accentGlow = Color(0xff6366f1);
    const sheetRadius = 36.0;
    const sheetOverlap = 34.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: ink,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final totalH = constraints.maxHeight;
            final heroHeight = (totalH * 0.49).clamp(240.0, 460.0);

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
                          errorBuilder: (_, _, _) => Container(color: ink),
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
                      const Positioned(
                        left: 28,
                        right: 28,
                        bottom: sheetOverlap + 26,
                        child: Text(
                          'Listen to your favorite\nartists non-stop.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: _heroFont,
                            fontSize: 18.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                            height: 1.28,
                            color: Colors.white,
                            shadows: [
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
                // 2. Bottom overlapping rounded dark sheet
                // -----------------------------------------------------------
                Positioned(
                  top: heroHeight,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    decoration: const BoxDecoration(
                      color: sheetBg,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(sheetRadius),
                      ),
                      border: Border(
                        top: BorderSide(color: Color(0x1affffff), width: 1),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x99000000),
                          blurRadius: 28,
                          offset: Offset(0, -8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(sheetRadius),
                      ),
                      child: Stack(
                        children: [
                          // Subtle ambient glow inside top edge of sheet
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
                                      accentGlow.withValues(alpha: .14),
                                      accentGlow.withValues(alpha: 0),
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
                                child: const _DecorativeMusicNote(
                                  size: 132,
                                  color: Color(0x1c818cf8),
                                ),
                              ),
                            ),
                          ),

                          // Scrollable sheet content
                          SafeArea(
                            top: false,
                            child: LayoutBuilder(
                              builder: (context, sheetConstraints) =>
                                  SingleChildScrollView(
                                    padding: const EdgeInsets.fromLTRB(
                                      28,
                                      30,
                                      28,
                                      24,
                                    ),
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        minHeight:
                                            (sheetConstraints.maxHeight - 54)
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
                                              const Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    PhosphorIconsFill.musicNote,
                                                    size: 13,
                                                    color: muted,
                                                  ),
                                                  SizedBox(width: 6),
                                                  Text(
                                                    'SONIX MUSIC',
                                                    style: TextStyle(
                                                      fontFamily: _uiFont,
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: 2.6,
                                                      color: muted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 10),

                                              // Bold geometric display heading
                                              const Text(
                                                'SIGN IN',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  fontFamily: _displayFont,
                                                  fontSize: 28,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: 1.8,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              const Text(
                                                'Choose your music language and continue with Google.',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  fontFamily: _uiFont,
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w500,
                                                  color: muted,
                                                  height: 1.4,
                                                ),
                                              ),
                                              const SizedBox(height: 26),

                                              // Error banner if sign-in fails
                                              if (_errorMessage != null) ...[
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 14,
                                                        vertical: 11,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.redAccent
                                                        .withValues(alpha: .14),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                    border: Border.all(
                                                      color: Colors.redAccent
                                                          .withValues(
                                                            alpha: .32,
                                                          ),
                                                    ),
                                                  ),
                                                  child: Row(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      const Padding(
                                                        padding:
                                                            EdgeInsets.only(
                                                              top: 1,
                                                            ),
                                                        child: Icon(
                                                          PhosphorIconsRegular
                                                              .warningCircle,
                                                          color:
                                                              Colors.redAccent,
                                                          size: 18,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 10),
                                                      Expanded(
                                                        child: Text(
                                                          _errorMessage!,
                                                          style:
                                                              const TextStyle(
                                                                fontFamily:
                                                                    _uiFont,
                                                                color: Colors
                                                                    .redAccent,
                                                                fontSize: 12,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                height: 1.35,
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(height: 18),
                                              ],

                                              // Music language selector
                                              const Text(
                                                'Music Language',
                                                style: TextStyle(
                                                  fontFamily: _uiFont,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: muted,
                                                  letterSpacing: 0.4,
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              Row(
                                                children: [
                                                  for (final lang in [
                                                    'English',
                                                    'Hindi',
                                                  ]) ...[
                                                    Expanded(
                                                      child: GestureDetector(
                                                        onTap: _isSubmitting
                                                            ? null
                                                            : () => setState(
                                                                () =>
                                                                    _selectedLanguage =
                                                                        lang,
                                                              ),
                                                        child: AnimatedContainer(
                                                          duration:
                                                              const Duration(
                                                                milliseconds:
                                                                    180,
                                                              ),
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                vertical: 13.5,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color:
                                                                _selectedLanguage ==
                                                                    lang
                                                                ? Colors.white
                                                                      .withValues(
                                                                        alpha:
                                                                            .11,
                                                                      )
                                                                : pillIdleBg,
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  16,
                                                                ),
                                                            border: Border.all(
                                                              color:
                                                                  _selectedLanguage ==
                                                                      lang
                                                                  ? outlineButtonBorder
                                                                  : const Color(
                                                                      0x1affffff,
                                                                    ),
                                                              width:
                                                                  _selectedLanguage ==
                                                                      lang
                                                                  ? 1.3
                                                                  : 1.0,
                                                            ),
                                                          ),
                                                          child: Center(
                                                            child: Row(
                                                              mainAxisSize:
                                                                  MainAxisSize
                                                                      .min,
                                                              children: [
                                                                Icon(
                                                                  PhosphorIconsRegular
                                                                      .translate,
                                                                  size: 16,
                                                                  color:
                                                                      _selectedLanguage ==
                                                                          lang
                                                                      ? Colors
                                                                            .white
                                                                      : muted,
                                                                ),
                                                                const SizedBox(
                                                                  width: 8,
                                                                ),
                                                                Text(
                                                                  lang,
                                                                  style: TextStyle(
                                                                    fontFamily:
                                                                        _buttonFont,
                                                                    fontSize:
                                                                        14.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    color:
                                                                        _selectedLanguage ==
                                                                            lang
                                                                        ? Colors
                                                                              .white
                                                                        : muted,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    if (lang == 'English')
                                                      const SizedBox(width: 12),
                                                  ],
                                                ],
                                              ),
                                            ],
                                          ),

                                          // Outlined pill Google button (no white fill, border matches reference)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 28,
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                OutlinedButton(
                                                  onPressed: _isSubmitting
                                                      ? null
                                                      : _signInWithGoogle,
                                                  style:
                                                      OutlinedButton.styleFrom(
                                                        backgroundColor:
                                                            Colors.transparent,
                                                        foregroundColor:
                                                            const Color(
                                                              0xfff1f5f9,
                                                            ),
                                                        disabledForegroundColor:
                                                            const Color(
                                                              0xff94a3b8,
                                                            ),
                                                        minimumSize:
                                                            const Size.fromHeight(
                                                              56,
                                                            ),
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 22,
                                                            ),
                                                        side: BorderSide(
                                                          color: _isSubmitting
                                                              ? outlineButtonBorder
                                                                    .withValues(
                                                                      alpha: .5,
                                                                    )
                                                              : outlineButtonBorder,
                                                          width: 1.4,
                                                        ),
                                                        shape:
                                                            const StadiumBorder(),
                                                      ).copyWith(
                                                        overlayColor:
                                                            WidgetStatePropertyAll(
                                                              Colors.white
                                                                  .withValues(
                                                                    alpha: .08,
                                                                  ),
                                                            ),
                                                      ),
                                                  child: _isSubmitting
                                                      ? const SizedBox(
                                                          width: 22,
                                                          height: 22,
                                                          child:
                                                              CircularProgressIndicator(
                                                                strokeWidth:
                                                                    2.2,
                                                                color: Colors
                                                                    .white,
                                                              ),
                                                        )
                                                      : const Stack(
                                                          alignment:
                                                              Alignment.center,
                                                          children: [
                                                            Align(
                                                              alignment:
                                                                  Alignment
                                                                      .centerLeft,
                                                              child:
                                                                  _GoogleLogo(
                                                                    size: 22,
                                                                  ),
                                                            ),
                                                            Text(
                                                              'Continue with Google',
                                                              style: TextStyle(
                                                                fontFamily:
                                                                    _buttonFont,
                                                                fontSize: 15.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                letterSpacing:
                                                                    0.2,
                                                                color: Color(
                                                                  0xfff1f5f9,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                ),
                                                const SizedBox(height: 14),
                                                const Text(
                                                  'Google sign-in is required to access your Sonix account.',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontFamily: _buttonFont,
                                                    color: Color(0xff6b6f7a),
                                                    fontSize: 11.5,
                                                  ),
                                                ),
                                              ],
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
      ),
    );
  }
}

/// Outlined double-beamed eighth-note watermark matching the reference silhouette.
class _DecorativeMusicNote extends StatelessWidget {
  const _DecorativeMusicNote({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _DecorativeMusicNotePainter(color: color)),
    );
  }
}

class _DecorativeMusicNotePainter extends CustomPainter {
  const _DecorativeMusicNotePainter({required this.color});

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
  bool shouldRepaint(covariant _DecorativeMusicNotePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Crisp vector-rendered multicolor Google "G" mark.
class _GoogleLogo extends StatelessWidget {
  const _GoogleLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = Offset(s / 2, s / 2);
    final radius = s * 0.39;
    final stroke = s * 0.195;

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    final rect = Rect.fromCircle(center: center, radius: radius);

    // Blue right arc
    canvas.drawArc(rect, -0.32, 1.12, false, arcPaint(const Color(0xff4285F4)));
    // Green bottom arc
    canvas.drawArc(rect, 0.78, 1.56, false, arcPaint(const Color(0xff34A853)));
    // Yellow left arc
    canvas.drawArc(rect, 2.34, 1.12, false, arcPaint(const Color(0xffFBBC05)));
    // Red top arc
    canvas.drawArc(rect, 3.46, 2.12, false, arcPaint(const Color(0xffEA4335)));

    // Blue horizontal crossbar
    final barPaint = Paint()
      ..color = const Color(0xff4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx,
        center.dy - stroke / 2,
        radius + stroke / 2,
        stroke,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
