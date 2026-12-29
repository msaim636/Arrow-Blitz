import 'dart:async';
import 'dart:math' as math;

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback_service.dart';
import '../home/home_screen.dart';

/// Exact sky-theme ArrowBlitz loading screen matching the supplied design:
/// clouds sky backdrop with sunbeams, centered rounded app-icon card,
/// 3D ArrowBlitz wordmark, glossy yellow/blue progress bar, and "Loading...".
/// Preloads the 300-level campaign, AudioPools, and UI images in parallel.
class LoadingScreen extends ConsumerStatefulWidget {
  const LoadingScreen({super.key});

  @override
  ConsumerState<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends ConsumerState<LoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _barController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1450),
  );

  final ValueNotifier<double> _progress = ValueNotifier<double>(0.08);
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _barController.addListener(() {
      if (!mounted) return;
      final animated = _barController.value;
      if (animated > _progress.value) {
        _progress.value = animated;
      }
    });
    _barController.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_bootstrap());
    });
  }

  @override
  void dispose() {
    _barController.dispose();
    _progress.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    // Kick off optional audio warm-up without blocking first interaction.
    unawaited(ref.read(feedbackProvider).warmUp().catchError((_) {}));
    final tasks = <Future<void>>[
      ShapePack.load().then((_) {}).catchError((_) {}),
      if (mounted) precacheArrowBlitzMenu(context).catchError((_) {}),
    ];
    await Future.wait(tasks);
    if (!mounted || _navigated) return;
    _progress.value = 1.0;
    _barController.stop();
    _navigated = true;
    await Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, _, _) => const HomeScreen(),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Sky + clouds backdrop
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF1497F7),
                  Color(0xFF53C9FF),
                  Color(0xFFB3EEFF),
                ],
              ),
            ),
          ),
          const RepaintBoundary(
            child: Image(
              image: AssetImage('assets/clouds.png', package: 'arrowblitz_ui'),
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
          ),
          if (isDark) const ColoredBox(color: Color(0x88082050)),
          // Soft top-left sun glow
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.95, -0.95),
                  radius: 0.9,
                  colors: [
                    const Color(0xFFFFF4B8).withValues(alpha: 0.72),
                    const Color(0xFFFFF4B8).withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final unit = math.min(
                  1.3,
                  math.min(box.maxWidth / 390, box.maxHeight / 780),
                );
                final iconSize = 158 * unit;
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Spacer(flex: 3),
                      // Centered rounded white app-icon card
                      Container(
                        width: iconSize,
                        height: iconSize,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(38 * unit),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0055B5)
                                  .withValues(alpha: 0.28),
                              offset: Offset(0, 12 * unit),
                              blurRadius: 24 * unit,
                            ),
                            BoxShadow(
                              color: const Color(0xFF9ED4FF)
                                  .withValues(alpha: 0.8),
                              offset: Offset(0, 5 * unit),
                              blurRadius: 0,
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        padding: EdgeInsets.all(8 * unit),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(30 * unit),
                          child: Image.asset(
                            'assets/icon/app_icon.png',
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ),
                      SizedBox(height: 28 * unit),
                      // 3D ArrowBlitz wordmark (white "Arrow" + gold "Blitz")
                      _OutlinedLogo(unit: unit),
                      const Spacer(flex: 2),
                      // Glossy white-lipped blue/gold loading bar
                      ValueListenableBuilder<double>(
                        valueListenable: _progress,
                        builder: (context, value, _) => _GlossyLoadingBar(
                          progress: value.clamp(0.0, 1.0),
                          width: 266 * unit,
                          height: 26 * unit,
                        ),
                      ),
                      SizedBox(height: 14 * unit),
                      // 3D "Loading..." label
                      _OutlinedText(
                        text: 'Loading...',
                        fontSize: 27 * unit,
                        fillColor: Colors.white,
                        strokeColor: const Color(0xFF054DA7),
                        strokeWidth: 5.5 * unit,
                      ),
                      const Spacer(flex: 2),
                    ],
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

class _OutlinedLogo extends StatelessWidget {
  const _OutlinedLogo({required this.unit});

  final double unit;

  @override
  Widget build(BuildContext context) {
    final fontSize = 54 * unit;
    final strokeW = 10 * unit;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _OutlinedText(
          text: 'Arrow',
          fontSize: fontSize,
          fillColor: Colors.white,
          strokeColor: const Color(0xFF04469F),
          strokeWidth: strokeW,
        ),
        _OutlinedText(
          text: 'Blitz',
          fontSize: fontSize,
          fillColor: const Color(0xFFFFD428),
          strokeColor: const Color(0xFF04469F),
          strokeWidth: strokeW,
        ),
      ],
    );
  }
}

class _OutlinedText extends StatelessWidget {
  const _OutlinedText({
    required this.text,
    required this.fontSize,
    required this.fillColor,
    required this.strokeColor,
    required this.strokeWidth,
  });

  final String text;
  final double fontSize;
  final Color fillColor;
  final Color strokeColor;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontFamily: 'SkyTitle',
      package: 'arrowblitz_ui',
      fontSize: fontSize,
      letterSpacing: 0.4,
      height: 1.05,
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        Transform.translate(
          offset: Offset(0, fontSize * 0.065),
          child: Text(
            text,
            style: baseStyle.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = strokeWidth
                ..strokeJoin = StrokeJoin.round
                ..color = const Color(0xFF023175),
            ),
          ),
        ),
        Text(
          text,
          style: baseStyle.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth
              ..strokeJoin = StrokeJoin.round
              ..color = strokeColor,
          ),
        ),
        Text(
          text,
          style: baseStyle.copyWith(color: fillColor),
        ),
      ],
    );
  }
}

class _GlossyLoadingBar extends StatelessWidget {
  const _GlossyLoadingBar({
    required this.progress,
    required this.width,
    required this.height,
  });

  final double progress;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height / 2);
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0055B5).withValues(alpha: 0.25),
            offset: const Offset(0, 4),
            blurRadius: 10,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((height - 6) / 2),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF0352A8), Color(0xFF0A6FD6)],
                ),
              ),
            ),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: progress.clamp(0.05, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular((height - 6) / 2),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFFFEE58),
                      Color(0xFFFFCC19),
                      Color(0xFFFF9F00),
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
