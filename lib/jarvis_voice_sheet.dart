import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'constants.dart';

/// Interactive modal sheet displaying Jarvis Voice Assistant state,
/// live listening animation, and voice command processing.
class JarvisVoiceSheet extends StatefulWidget {
  final Function(String command)? onCommand;
  final VoidCallback? onPause;
  final VoidCallback? onResume;
  final VoidCallback? onSkipNext;
  final VoidCallback? onSkipPrevious;

  const JarvisVoiceSheet({
    super.key,
    this.onCommand,
    this.onPause,
    this.onResume,
    this.onSkipNext,
    this.onSkipPrevious,
  });

  static Future<void> show(
    BuildContext context, {
    Function(String command)? onCommand,
    VoidCallback? onPause,
    VoidCallback? onResume,
    VoidCallback? onSkipNext,
    VoidCallback? onSkipPrevious,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (ctx) => JarvisVoiceSheet(
        onCommand: onCommand,
        onPause: onPause,
        onResume: onResume,
        onSkipNext: onSkipNext,
        onSkipPrevious: onSkipPrevious,
      ),
    );
  }

  @override
  State<JarvisVoiceSheet> createState() => _JarvisVoiceSheetState();
}

class _JarvisVoiceSheetState extends State<JarvisVoiceSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  final TextEditingController _textCtrl = TextEditingController();
  String _recognizedText = '';
  bool _isProcessing = false;

  final List<String> _quickCommands = [
    'Play trending songs',
    'Play Arijit Singh',
    'Pause music',
    'Resume playback',
    'Next song',
    'Previous song',
  ];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  void _executeCommand(String text) {
    final query = text.trim();
    if (query.isEmpty) return;

    setState(() {
      _recognizedText = query;
      _isProcessing = true;
    });

    final lower = query.toLowerCase();
    if (lower == 'pause' || lower.contains('pause music')) {
      widget.onPause?.call();
      Navigator.of(context).pop();
      return;
    } else if (lower == 'resume' || lower == 'play' || lower.contains('resume music')) {
      widget.onResume?.call();
      Navigator.of(context).pop();
      return;
    } else if (lower.contains('next') || lower.contains('skip')) {
      widget.onSkipNext?.call();
      Navigator.of(context).pop();
      return;
    } else if (lower.contains('previous') || lower.contains('back')) {
      widget.onSkipPrevious?.call();
      Navigator.of(context).pop();
      return;
    }

    String searchQuery = query;
    if (lower.startsWith('play ')) {
      searchQuery = query.substring(5).trim();
    }

    widget.onCommand?.call(searchQuery);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xff141419) : const Color(0xfff8fafc);
    final textColor = isDark ? Colors.white : const Color(0xff0f172a);
    final subtextColor = isDark ? AppConstants.colorMuted : const Color(0xff64748b);
    final accentColor = const Color(0xff3b82f6);

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .35),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.only(
        top: 16,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: .15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accentColor.withValues(alpha: .3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xff10b981),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Jarvis Listening',
                      style: GoogleFonts.manrope(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accentColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Animated Orb Visualizer
          AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (context, child) {
              final scale = 1.0 + (_pulseCtrl.value * 0.15);
              final glowAlpha = 0.2 + (_pulseCtrl.value * 0.25);
              return Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 100 * scale,
                    height: 100 * scale,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accentColor.withValues(alpha: glowAlpha),
                    ),
                  ),
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          accentColor,
                          const Color(0xff6366f1),
                          const Color(0xff8b5cf6),
                        ],
                        transform: GradientRotation(_pulseCtrl.value * math.pi),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accentColor.withValues(alpha: .5),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(
                      PhosphorIconsFill.microphone,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),

          // Prompt message
          Text(
            _isProcessing
                ? 'Processing "$_recognizedText"...'
                : 'Say a voice command or search for music',
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Jarvis woke up and is ready for your command',
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(
              fontSize: 13,
              color: subtextColor,
            ),
          ),
          const SizedBox(height: 20),

          // Input field for manual or transcribed speech
          Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: .06) : const Color(0xffe2e8f0),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? Colors.white12 : Colors.black12,
              ),
            ),
            child: TextField(
              controller: _textCtrl,
              style: GoogleFonts.manrope(
                fontSize: 14,
                color: textColor,
              ),
              decoration: InputDecoration(
                hintText: 'Type or speak a command (e.g. Play Believer)...',
                hintStyle: GoogleFonts.manrope(
                  fontSize: 13,
                  color: subtextColor,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                border: InputBorder.none,
                suffixIcon: IconButton(
                  icon: const Icon(PhosphorIconsRegular.paperPlaneRight),
                  color: accentColor,
                  onPressed: () => _executeCommand(_textCtrl.text),
                ),
              ),
              onSubmitted: _executeCommand,
            ),
          ),
          const SizedBox(height: 16),

          // Quick action chips
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Quick Voice Commands',
              style: GoogleFonts.manrope(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: subtextColor,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickCommands.map((cmd) {
              return InkWell(
                onTap: () => _executeCommand(cmd),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: .06)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDark ? Colors.white10 : Colors.black12,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        cmd.startsWith('Play')
                            ? PhosphorIconsRegular.play
                            : (cmd.startsWith('Pause')
                                ? PhosphorIconsRegular.pause
                                : PhosphorIconsRegular.speakerHigh),
                        size: 14,
                        color: accentColor,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        cmd,
                        style: GoogleFonts.manrope(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
