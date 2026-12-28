import 'dart:async';
import 'dart:math' as math;

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/feedback_service.dart';
import '../../logic/game_providers.dart';
import '../../models/arrow.dart';
import '../../models/game_state.dart';
import '../../widgets/timer_bar.dart';
import '../result/result_screen.dart';

/// Rapid gameplay screen matching the sky-theme [ArrowBlitzGame] board UI:
/// sky backdrop, 3D glossy HUD & board card, countdown timer, board count,
/// pause, and floating +10 / -10 feedback from tap location.
class RapidScreen extends ConsumerStatefulWidget {
  const RapidScreen({super.key});

  @override
  ConsumerState<RapidScreen> createState() => _RapidScreenState();
}

class _RapidScreenState extends ConsumerState<RapidScreen>
    with TickerProviderStateMixin {
  final GlobalKey _stackKey = GlobalKey();
  final List<_FloatingDelta> _deltas = [];
  bool _navigatedToResult = false;
  Timer? _transitionTimer;

  ShapeController? _board;
  int _boardKeySeed = -1;
  List<Arrow> _boardArrows = const [];
  Map<int, Color> _bonusColors = const {};

  void _ensureBoard(GameState gameState) {
    final seed = gameState.boardCount * 100000 + gameState.levelNumber;
    if (_board != null && _boardKeySeed == seed) return;
    _boardKeySeed = seed;
    final level = gameState.initialLevel ?? gameState.level;
    final paths = <List<int>>[];
    final mappedArrows = <Arrow>[];
    final colors = <int, Color>{};
    for (var i = 0; i < level.arrows.length; i++) {
      final arrow = level.arrows[i];
      if (arrow.cells.length < 2) continue;
      final pathIndex = paths.length;
      paths.add([
        for (final c in arrow.cells) c.row * level.columns + c.col,
      ]);
      mappedArrows.add(arrow);
      if (arrow.isBonus) {
        colors[pathIndex] = Color(arrow.colorValue);
      }
    }
    _board?.dispose();
    _board = ShapeController(
      ShapeLevel.fromBoard(
        id: gameState.boardCount + 1,
        w: level.columns,
        h: level.rows,
        paths: paths,
      ),
    );
    _boardArrows = mappedArrows;
    _bonusColors = colors;
  }

  @override
  void dispose() {
    _transitionTimer?.cancel();
    _board?.dispose();
    for (final d in _deltas) {
      d.controller.dispose();
    }
    super.dispose();
  }

  void _spawnDelta(String text, Color color, Offset globalPosition) {
    final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(globalPosition);

    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    final entry = _FloatingDelta(
      text: text,
      color: color,
      origin: local,
      controller: controller,
    );
    setState(() {
      _deltas.add(entry);
    });

    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() {
          _deltas.remove(entry);
        });
        controller.dispose();
      }
    });

    controller.forward();
  }

  void _scheduleGameOver(GameState gameState) {
    if (_navigatedToResult) return;
    _navigatedToResult = true;

    _transitionTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      final bestScore = ref.read(progressProvider).rapidBestScore;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(
            isWin: false,
            mode: GameMode.rapid,
            score: gameState.boardCount,
            bestScore: bestScore,
            onPrimaryAction: (resultContext, resultRef) {
              resultRef.read(rapidProvider.notifier).startRapid();
              Navigator.of(resultContext).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => const RapidScreen(),
                ),
              );
            },
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(rapidProvider);
    _ensureBoard(gameState);
    final board = _board!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boardColor = isDark ? AppColors.darkSurface : Colors.white;

    ref.listen<GameState>(rapidProvider, (prev, next) {
      if (next.isGameOver) {
        _scheduleGameOver(next);
      }
    });

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          ref.read(rapidProvider.notifier).stopTimer();
        }
      },
      child: Scaffold(
        body: Stack(
          key: _stackKey,
          fit: StackFit.expand,
          children: [
            // Cached sky backdrop matching ArrowBlitzGame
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
                              Color(0xff96eaff),
                              Color(0xffeffaff),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        left: (w - sceneWidth) * 0.5,
                        width: sceneWidth,
                        height: h * 1.60,
                        child: const Image(
                          image: AssetImage(
                            'assets/meadow.png',
                            package: 'arrowblitz_ui',
                          ),
                          excludeFromSemantics: true,
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                      if (isDark) const ColoredBox(color: Color(0xb4082050)),
                    ],
                  );
                },
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 14),
                child: Column(
                  children: [
                    // Glossy 3D top HUD bar
                    Row(
                      children: [
                        _SkyRoundButton(
                          icon: Icons.arrow_back_ios_new_rounded,
                          tooltip: 'Back',
                          onTap: () {
                            ref.read(feedbackProvider).onButtonTap();
                            ref.read(rapidProvider.notifier).stopTimer();
                            Navigator.of(context).pop();
                          },
                        ),
                        const Spacer(),
                        _SkySurface(
                          radius: 22,
                          lift: 3,
                          border: 1.8,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            child: TimerBar(
                              timeSeconds: gameState.timeSeconds,
                              boardCount: gameState.boardCount,
                            ),
                          ),
                        ),
                        const Spacer(),
                        _SkyRoundButton(
                          icon: gameState.isPaused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                          tooltip: gameState.isPaused ? 'Resume' : 'Pause',
                          onTap: () {
                            ref.read(feedbackProvider).onButtonTap();
                            ref.read(rapidProvider.notifier).togglePause();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // 3D glossy board card matching ArrowBlitzGame
                    Expanded(
                      child: _SkySurface(
                        radius: 23,
                        lift: 4,
                        border: 2.4,
                        surfaceColor: boardColor,
                        isDark: isDark,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Center(
                              child: gameState.isPaused
                                  ? Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Paused',
                                          style: Theme.of(context)
                                              .textTheme
                                              .headlineMedium,
                                        ),
                                        const SizedBox(height: 16),
                                        FilledButton(
                                          onPressed: () {
                                            ref
                                                .read(feedbackProvider)
                                                .onButtonTap();
                                            ref
                                                .read(rapidProvider.notifier)
                                                .togglePause();
                                          },
                                          style: FilledButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xff0879e8),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 32,
                                              vertical: 14,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(24),
                                            ),
                                          ),
                                          child: const Text('Resume'),
                                        ),
                                      ],
                                    )
                                  : ShapeBoard(
                                      key: ObjectKey(board),
                                      controller: board,
                                      night: isDark,
                                      enabled: !gameState.isPaused &&
                                          !gameState.isGameOver &&
                                          !board.cleared,
                                      showControls: false,
                                      arrowColors: _bonusColors,
                                      onCue: (cue) => ref
                                          .read(feedbackProvider)
                                          .playShapeCue(cue),
                                      onRemovedAt: (index, tapPos) {
                                        if (index < 0 ||
                                            index >= _boardArrows.length) {
                                          return;
                                        }
                                        final arrow = _boardArrows[index];
                                        if (arrow.isBonus) {
                                          _spawnDelta(
                                            '+10',
                                            const Color(0xFF10B981),
                                            tapPos,
                                          );
                                        }
                                        ref
                                            .read(rapidProvider.notifier)
                                            .handleArrowExit(arrow);
                                      },
                                      onBlockedAt: (index, tapPos) {
                                        _spawnDelta(
                                          '-10',
                                          AppColors.wrongTap,
                                          tapPos,
                                        );
                                        final arrow = (index >= 0 &&
                                                index < _boardArrows.length)
                                            ? _boardArrows[index]
                                            : null;
                                        ref
                                            .read(rapidProvider.notifier)
                                            .handleWrongTap(arrow);
                                      },
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            for (final delta in _deltas)
              AnimatedBuilder(
                animation: delta.controller,
                builder: (context, _) {
                  final t = Curves.easeOut.transform(delta.controller.value);
                  return Positioned(
                    left: delta.origin.dx - 24,
                    top: delta.origin.dy - 24 - (t * 48),
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: (1.0 - t).clamp(0.0, 1.0),
                        child: SizedBox(
                          width: 48,
                          child: Text(
                            delta.text,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: delta.color,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _FloatingDelta {
  const _FloatingDelta({
    required this.text,
    required this.color,
    required this.origin,
    required this.controller,
  });

  final String text;
  final Color color;
  final Offset origin;
  final AnimationController controller;
}

class _SkySurface extends StatelessWidget {
  const _SkySurface({
    required this.child,
    this.radius = 24,
    this.lift = 4,
    this.border = 1.8,
    this.surfaceColor,
    this.isDark = false,
  });

  final Widget child;
  final double radius;
  final double lift;
  final double border;
  final Color? surfaceColor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final top = isDark ? const Color(0xff235288) : const Color(0xffffffff);
    final base = isDark ? const Color(0xff193963) : const Color(0xffecf8ff);
    final under = isDark ? const Color(0xff102651) : const Color(0xffa0d9fc);
    final edge = isDark ? const Color(0xff6398ce) : const Color(0xfffdffff);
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
            colors: [surfaceColor ?? top, surfaceColor ?? base],
          ),
        ),
        child: child,
      ),
    );
  }
}

class _SkyRoundButton extends StatelessWidget {
  const _SkyRoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: SizedBox.square(
          dimension: 42,
          child: _SkySurface(
            radius: 21,
            lift: 3,
            border: 1.6,
            child: Icon(
              icon,
              size: 20,
              color: const Color(0xff0962c9),
            ),
          ),
        ),
      ),
    );
  }
}
