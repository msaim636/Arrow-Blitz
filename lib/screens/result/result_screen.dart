import 'dart:math' as math;

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback_service.dart';
import '../../logic/game_providers.dart';
import '../../models/game_state.dart';
import '../../models/level.dart';

/// Shared result screen for Level Complete (sky theme + trophy + confetti +
/// board preview) and Game Over ([ArrowBlitzTimesUp] / [ArrowBlitzOutOfLives]).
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isFinalLevel = score >= ShapePack.count;
    void returnHome() =>
        Navigator.of(context).popUntil((route) => route.isFirst);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Cached sky backdrop matching ArrowBlitz UI
          RepaintBoundary(
            child: LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth;
                final h = c.maxHeight;
                final sceneWidth = math.min(w, h * 0.75);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xff32adfa),
                            Color(0xff8be2ff),
                            Color(0xffedf9ff),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 0,
                      left: (w - sceneWidth) * 0.5,
                      width: sceneWidth,
                      height: h,
                      child: const Image(
                        image: AssetImage(
                          'assets/clouds.png',
                          package: 'arrowblitz_ui',
                        ),
                        excludeFromSemantics: true,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                    if (isDark) const ColoredBox(color: Color(0xb4082050)),
                  ],
                );
              },
            ),
          ),

          // Confetti pieces floating around the edges
          const Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: _ConfettiPainter()),
              ),
            ),
          ),

          // Main content
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final unit = math.min(
                  1.3,
                  math.min(
                    constraints.maxWidth / 390,
                    constraints.maxHeight / 800,
                  ),
                );
                final cardSide = (280 * unit).clamp(180.0, 320.0);

                return Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: 20 * unit,
                      vertical: 16 * unit,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Golden Trophy with 3 floating stars
                        SizedBox(
                          width: 170 * unit,
                          height: 112 * unit,
                          child: const CustomPaint(painter: _TrophyPainter()),
                        ),
                        SizedBox(height: 6 * unit),

                        // 3D "Level Completed!" Title
                        _SkyTitleText(
                          text: 'Level Completed!',
                          fontSize: 40 * unit,
                        ),
                        SizedBox(height: 10 * unit),

                        // "Level N" White 3D Pill
                        _GlossyPillSurface(
                          radius: 20 * unit,
                          lift: 3 * unit,
                          border: 1.8 * unit,
                          isBlue: false,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 26 * unit,
                              vertical: 7 * unit,
                            ),
                            child: Text(
                              'Level $score',
                              style: TextStyle(
                                fontFamily: 'SkyBody',
                                package: 'arrowblitz_ui',
                                fontWeight: FontWeight.w800,
                                fontSize: 18 * unit,
                                color: const Color(0xff0b376b),
                                height: 1.15,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 22 * unit),

                        // Completed Shape Preview Card
                        if (previewLevel != null) ...[
                          _GlossyPillSurface(
                            radius: 28 * unit,
                            lift: 6 * unit,
                            border: 2.5 * unit,
                            isBlue: false,
                            overrideColor:
                                isDark ? const Color(0xff132a4d) : Colors.white,
                            child: SizedBox(
                              width: cardSide,
                              height: cardSide,
                              child: Padding(
                                padding: EdgeInsets.all(20 * unit),
                                child: Center(
                                  child: AspectRatio(
                                    aspectRatio: previewLevel!.columns /
                                        previewLevel!.rows,
                                    child: CustomPaint(
                                      painter: _PreviewPainter(
                                        level: previewLevel!,
                                        color: isDark
                                            ? const Color(0xfff6fbff)
                                            : const Color(0xff0b2a59),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 28 * unit),
                        ],

                        // Primary "Next →" Blue 3D Pill Button
                        _GlossyActionButton(
                          width: 256 * unit,
                          height: 64 * unit,
                          radius: 32 * unit,
                          isBlue: true,
                          onTap: () {
                            ref.read(feedbackProvider).onButtonTap();
                            onPrimaryAction(context, ref);
                          },
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isFinalLevel ? 'Done' : 'Next',
                                style: TextStyle(
                                  fontFamily: 'SkyTitle',
                                  package: 'arrowblitz_ui',
                                  fontSize: 30 * unit,
                                  color: Colors.white,
                                  letterSpacing: 0.4,
                                  shadows: [
                                    Shadow(
                                      color: const Color(0x55003087),
                                      offset: Offset(0, 2 * unit),
                                      blurRadius: 2 * unit,
                                    ),
                                  ],
                                ),
                              ),
                              if (!isFinalLevel) ...[
                                SizedBox(width: 8 * unit),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  color: Colors.white,
                                  size: 30 * unit,
                                ),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(height: 16 * unit),

                        // Secondary "Home" White 3D Pill Button
                        _GlossyActionButton(
                          width: 176 * unit,
                          height: 48 * unit,
                          radius: 24 * unit,
                          isBlue: false,
                          onTap: () {
                            ref.read(feedbackProvider).onButtonTap();
                            returnHome();
                          },
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.home_rounded,
                                color: const Color(0xff0879e8),
                                size: 22 * unit,
                              ),
                              SizedBox(width: 7 * unit),
                              Text(
                                'Home',
                                style: TextStyle(
                                  fontFamily: 'SkyBody',
                                  package: 'arrowblitz_ui',
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18 * unit,
                                  color: const Color(0xff0b376b),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SkyTitleText extends StatelessWidget {
  const _SkyTitleText({required this.text, required this.fontSize});

  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      inherit: false,
      fontFamily: 'SkyTitle',
      package: 'arrowblitz_ui',
      fontSize: fontSize,
      height: 1.12,
      letterSpacing: -fontSize * 0.015,
    );

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: fontSize * 0.14,
          vertical: fontSize * 0.10,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // Deep navy extrusion shadow
            Transform.translate(
              offset: Offset(0, fontSize * 0.065),
              child: Text(
                text,
                maxLines: 1,
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: baseStyle.copyWith(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeJoin = StrokeJoin.round
                    ..strokeWidth = fontSize * 0.14
                    ..color = const Color(0xff053786),
                  shadows: [
                    Shadow(
                      color: const Color(0x52075c9d),
                      blurRadius: fontSize * 0.10,
                      offset: Offset(0, fontSize * 0.08),
                    ),
                  ],
                ),
              ),
            ),
            // Blue inner outline
            Text(
              text,
              maxLines: 1,
              softWrap: false,
              textScaler: TextScaler.noScaling,
              style: baseStyle.copyWith(
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeJoin = StrokeJoin.round
                  ..strokeWidth = fontSize * 0.12
                  ..color = const Color(0xff0965c6),
              ),
            ),
            // Bright white-to-ice-blue gradient fill
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white,
                  Color(0xfffcffff),
                  Color(0xffbcebff),
                ],
                stops: [0.18, 0.56, 0.90],
              ).createShader(rect),
              child: Text(
                text,
                maxLines: 1,
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: baseStyle.copyWith(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlossyPillSurface extends StatelessWidget {
  const _GlossyPillSurface({
    required this.child,
    required this.radius,
    required this.lift,
    required this.border,
    required this.isBlue,
    this.overrideColor,
  });

  final Widget child;
  final double radius;
  final double lift;
  final double border;
  final bool isBlue;
  final Color? overrideColor;

  @override
  Widget build(BuildContext context) {
    final top = isBlue ? const Color(0xff32a6ff) : const Color(0xffffffff);
    final base = isBlue ? const Color(0xff0462ed) : const Color(0xffecf8ff);
    final under = isBlue ? const Color(0xff064cbd) : const Color(0xffa0d9fc);
    final edge = isBlue ? const Color(0xffd1f5ff) : const Color(0xfffdffff);
    final shape = BorderRadius.circular(radius);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: under,
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: const Color(0x380660b0),
            blurRadius: lift * 2.5 + 2,
            offset: Offset(0, lift * 1.53 + 2),
          ),
          BoxShadow(color: under, offset: Offset(0, lift)),
        ],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          border: border > 0 ? Border.all(color: edge, width: border) : null,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [overrideColor ?? top, overrideColor ?? base],
          ),
        ),
        child: child,
      ),
    );
  }
}

class _GlossyActionButton extends StatefulWidget {
  const _GlossyActionButton({
    required this.width,
    required this.height,
    required this.radius,
    required this.isBlue,
    required this.onTap,
    required this.child,
  });

  final double width;
  final double height;
  final double radius;
  final bool isBlue;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_GlossyActionButton> createState() => _GlossyActionButtonState();
}

class _GlossyActionButtonState extends State<_GlossyActionButton> {
  int? _pointer;

  void _release(int pointer) {
    if (mounted && _pointer == pointer) setState(() => _pointer = null);
  }

  @override
  Widget build(BuildContext context) {
    final down = _pointer != null;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_pointer != null || e.buttons != 1) return;
        setState(() => _pointer = e.pointer);
      },
      onPointerUp: (e) => _release(e.pointer),
      onPointerCancel: (e) => _release(e.pointer),
      child: AnimatedScale(
        scale: down ? 0.96 : 1.0,
        duration: down || reduced
            ? Duration.zero
            : const Duration(milliseconds: 75),
        curve: Curves.easeOut,
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(widget.radius),
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              onTapCancel: () {
                final id = _pointer;
                if (id != null) _release(id);
              },
              onTap: widget.onTap,
              child: _GlossyPillSurface(
                radius: widget.radius,
                lift: widget.isBlue ? 4.5 : 3.2,
                border: widget.isBlue ? 2.2 : 1.8,
                isBlue: widget.isBlue,
                child: Center(child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrophyPainter extends CustomPainter {
  const _TrophyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 170.0;
    final sy = size.height / 112.0;
    canvas.save();
    canvas.scale(sx, sy);

    const cx = 85.0;

    // Floating side & top stars
    _drawRoundedStar(canvas, const Offset(cx, 12), 10.5, -0.05);
    _drawRoundedStar(canvas, const Offset(37, 74), 10.0, -0.22);
    _drawRoundedStar(canvas, const Offset(133, 76), 10.0, 0.22);

    // Trophy handles
    final handlePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xffffe259), Color(0xfff59e0b)],
      ).createShader(const Rect.fromLTWH(40, 26, 90, 44));

    final leftHandle = Path()
      ..moveTo(57, 36)
      ..cubicTo(39, 34, 41, 64, 62, 62);
    final rightHandle = Path()
      ..moveTo(113, 36)
      ..cubicTo(131, 34, 129, 64, 108, 62);
    canvas.drawPath(leftHandle, handlePaint);
    canvas.drawPath(rightHandle, handlePaint);

    // Stem
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(cx - 8, 72, 16, 17),
        const Radius.circular(4),
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xfff59e0b), Color(0xffffd13b)],
        ).createShader(const Rect.fromLTWH(cx - 8, 72, 16, 17)),
    );

    // Blue pedestal base
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(cx - 21, 88, 42, 14),
        const Radius.circular(7),
      ),
      Paint()..color = const Color(0xff0b4ec2),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(cx - 19, 86, 38, 10),
        const Radius.circular(5),
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff3b9eff), Color(0xff0c62e8)],
        ).createShader(const Rect.fromLTWH(cx - 19, 86, 38, 10)),
    );

    // Gold base collar
    canvas.drawOval(
      const Rect.fromLTWH(cx - 16, 82, 32, 9),
      Paint()..color = const Color(0xfffbbf24),
    );

    // Cup body shadow
    final cupPath = Path()
      ..moveTo(56, 28)
      ..lineTo(114, 28)
      ..quadraticBezierTo(114, 72, cx, 77)
      ..quadraticBezierTo(56, 72, 56, 28)
      ..close();
    canvas.drawShadow(cupPath, const Color(0x440b376b), 8, false);

    // Cup body gradient
    canvas.drawPath(
      cupPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xfffff07c),
            Color(0xffffcb2b),
            Color(0xfff59e0b),
          ],
          stops: [0.0, 0.55, 1.0],
        ).createShader(const Rect.fromLTWH(56, 28, 58, 50)),
    );

    // Cup top rim
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(53, 25, 64, 9),
        const Radius.circular(4.5),
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xfffff59d), Color(0xfffbbf24)],
        ).createShader(const Rect.fromLTWH(53, 25, 64, 9)),
    );

    // Soft vertical specular gloss inside left side of cup
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(64, 35, 8, 28),
        const Radius.circular(4),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.34),
    );

    // Center raised golden star emblem
    _drawRoundedStar(canvas, const Offset(cx, 52), 14.0, 0.0, withRim: true);

    canvas.restore();
  }

  void _drawRoundedStar(
    Canvas canvas,
    Offset center,
    double outerR,
    double rotation, {
    bool withRim = false,
  }) {
    final innerR = outerR * 0.48;
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? outerR : innerR;
      final angle = rotation - math.pi / 2 + i * math.pi / 5;
      final p = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();

    if (withRim) {
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xffd97706)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeJoin = StrokeJoin.round,
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0xfffff37a), Color(0xfff59e0b)],
        ).createShader(Rect.fromCircle(center: center, radius: outerR))
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter();

  static const List<Color> _colors = [
    Color(0xFFFDE047),
    Color(0xFF4ADE80),
    Color(0xFFF472B6),
    Color(0xFFFFFFFF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(19);
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < 34; i++) {
      final leftSide = i.isEven;
      final x = leftSide
          ? size.width * (0.04 + rng.nextDouble() * 0.24)
          : size.width * (0.72 + rng.nextDouble() * 0.24);
      final y = size.height * (0.06 + rng.nextDouble() * 0.62);
      final angle = (rng.nextDouble() - 0.5) * math.pi;

      paint.color = _colors[i % _colors.length].withValues(alpha: 0.92);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-6, -2.8, 12, 5.6),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PreviewPainter extends CustomPainter {
  const _PreviewPainter({required this.level, required this.color});

  final Level level;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = math.min(size.width / level.columns, size.height / level.rows);
    final ox = (size.width - cell * level.columns) / 2;
    final oy = (size.height - cell * level.rows) / 2;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * 0.24
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;

    for (final arrow in level.arrows) {
      if (arrow.cells.length < 2) continue;
      final path = Path();
      for (var i = 0; i < arrow.cells.length; i++) {
        final c = arrow.cells[i];
        final x = ox + (c.col + 0.5) * cell;
        final y = oy + (c.row + 0.5) * cell;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, stroke);
      final head = arrow.cells.last;
      final prev = arrow.cells[arrow.cells.length - 2];
      final dx = (head.col - prev.col).toDouble();
      final dy = (head.row - prev.row).toDouble();
      final hx = ox + (head.col + 0.5) * cell;
      final hy = oy + (head.row + 0.5) * cell;
      final tip = Path()
        ..moveTo(hx + dx * cell * 0.35, hy + dy * cell * 0.35)
        ..lineTo(
          hx - dx * cell * 0.22 - dy * cell * 0.28,
          hy - dy * cell * 0.22 + dx * cell * 0.28,
        )
        ..lineTo(
          hx - dx * cell * 0.22 + dy * cell * 0.28,
          hy - dy * cell * 0.22 - dx * cell * 0.28,
        )
        ..close();
      canvas.drawPath(tip, fill);
    }
  }

  @override
  bool shouldRepaint(_PreviewPainter oldDelegate) =>
      oldDelegate.level != level || oldDelegate.color != color;
}
