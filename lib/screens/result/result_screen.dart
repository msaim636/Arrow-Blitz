import 'dart:math' as math;

import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/game_providers.dart';
import '../../models/game_state.dart';
import '../../models/level.dart';
import '../../widgets/board_painter.dart';

/// Shared result screen for Level Complete (blue screen + confetti + preview)
/// and Game Over.
class ResultScreen extends ConsumerWidget {
  const ResultScreen({
    super.key,
    required this.isWin,
    required this.mode,
    required this.score,
    required this.bestScore,
    required this.onPrimaryAction,
    this.previewLevel,
  });

  final bool isWin;
  final GameMode mode;
  final int score;
  final int bestScore;
  final Level? previewLevel;
  final void Function(BuildContext context, WidgetRef ref) onPrimaryAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (isWin && mode == GameMode.levels) {
      return _buildLevelCompleteScreen(context, ref);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    void returnHome() =>
        Navigator.of(context).popUntil((route) => route.isFirst);

    if (mode == GameMode.rapid) {
      return Scaffold(
        body: ArrowBlitzTimesUp(
          boardsCleared: score,
          best: math.max(score, bestScore),
          onRetry: () => onPrimaryAction(context, ref),
          onHome: returnHome,
          night: isDark,
        ),
      );
    }

    return Scaffold(
      body: ArrowBlitzOutOfLives(
        level: score,
        maxLives: LevelsController.maxLives,
        onRetry: () => onPrimaryAction(context, ref),
        onHome: returnHome,
        night: isDark,
      ),
    );
  }

  Widget _buildLevelCompleteScreen(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1D9BF0),
              Color(0xFF0284C7),
            ],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _ConfettiPainter()),
              ),
            ),
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Level Completed!',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Level $score',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 28),
                      if (previewLevel != null)
                        Container(
                          width: 220,
                          height: 220,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: CustomPaint(
                            painter: BoardPainter(level: previewLevel!),
                          ),
                        ),
                      const SizedBox(height: 36),
                      SizedBox(
                        width: 220,
                        child: FilledButton(
                          onPressed: () => onPrimaryAction(context, ref),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF0284C7),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28),
                            ),
                          ),
                          child: const Text(
                            'Next',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: 220,
                        child: TextButton(
                          onPressed: () => Navigator.of(context).popUntil(
                            (route) => route.isFirst,
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28),
                            ),
                          ),
                          child: const Text(
                            'Home',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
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
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter();

  static const List<Color> _colors = [
    Color(0xFFFDE047),
    Color(0xFF4ADE80),
    Color(0xFFF472B6),
    Color(0xFFFB923C),
    Color(0xFFFFFFFF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(42);
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < 48; i++) {
      paint.color = _colors[i % _colors.length].withValues(alpha: 0.9);
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height * 0.75;
      final angle = rng.nextDouble() * math.pi;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.drawRect(const Rect.fromLTWH(-5, -2.5, 10, 5), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
