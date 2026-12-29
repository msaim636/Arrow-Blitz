import 'dart:async';
import 'dart:math' as math;

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/feedback_service.dart';
import '../../game/arrow_blitz_flame.dart';
import '../../game/flame_board_view.dart';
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

class _RapidScreenState extends ConsumerState<RapidScreen> {
  late final AppLifecycleListener _lifecycle;
  bool _navigatedToResult = false;
  bool _exiting = false;
  Timer? _transitionTimer;

  ShapeController? _board;
  ArrowBlitzFlameGame? _flameGame;
  Object? _boardIdentity;
  List<Arrow> _boardArrows = const [];
  Map<int, Color> _bonusColors = const {};

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onInactive: _pauseForBackground,
      onHide: _pauseForBackground,
      onPause: _pauseForBackground,
    );
  }

  void _pauseForBackground() {
    if (!mounted || _exiting || _navigatedToResult) return;
    final state = ref.read(rapidProvider);
    if (!state.isGameOver && !state.isPaused) {
      ref.read(rapidProvider.notifier).togglePause();
    }
  }

  void _ensureBoard(GameState gameState) {
    final level = gameState.initialLevel;
    if (level == null || identical(_boardIdentity, level)) return;
    _boardIdentity = level;
    final paths = <List<int>>[];
    final mappedArrows = <Arrow>[];
    final colors = <int, Color>{};
    for (var i = 0; i < level.arrows.length; i++) {
      final arrow = level.arrows[i];
      if (arrow.cells.length < 2) continue;
      final pathIndex = paths.length;
      paths.add([for (final c in arrow.cells) c.row * level.columns + c.col]);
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
    _lifecycle.dispose();
    _transitionTimer?.cancel();
    _board?.dispose();
    super.dispose();
  }

  void _spawnDelta(String text, Color color, Offset globalPosition) {
    final game = _flameGame;
    if (game == null || !game.isAttached) return;
    final local = game.renderBox.globalToLocal(globalPosition);
    game.spawnPopup(text, color, local);
  }

  void _scheduleGameOver(GameState gameState) {
    if (_navigatedToResult) return;
    _navigatedToResult = true;

    _transitionTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted || _exiting || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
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
                MaterialPageRoute<void>(builder: (_) => const RapidScreen()),
              );
            },
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Only the initial level identity changes on actual board swaps.
    // Ordinary taps, timer updates and bonuses leave the game widget intact.
    final gameState = ref.watch(
      rapidProvider.select(
        (s) => (
          isPaused: s.isPaused,
          isGameOver: s.isGameOver,
          initialLevel: s.initialLevel,
          isLoading: s.isLoading,
        ),
      ),
    );
    _ensureBoard(ref.read(rapidProvider));
    final board = _board;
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
          _exiting = true;
          _transitionTimer?.cancel();
          ref.read(rapidProvider.notifier).stopTimer();
        }
      },
      child: Scaffold(
        body: Stack(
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
                          filterQuality: FilterQuality.medium,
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
                            if (_exiting) return;
                            _exiting = true;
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
                            child: Consumer(
                              builder: (context, ref, _) {
                                final timeSeconds = ref.watch(
                                  rapidProvider.select((s) => s.timeSeconds),
                                );
                                final boardCount = ref.watch(
                                  rapidProvider.select((s) => s.boardCount),
                                );
                                return TimerBar(
                                  timeSeconds: timeSeconds,
                                  boardCount: boardCount,
                                );
                              },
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
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (board != null)
                                  RepaintBoundary(
                                    child: FlameBoardView(
                                    controller: board,
                                    game: _flameGame ??= ArrowBlitzFlameGame(
                                      controller: board,
                                      night: isDark,
                                      autoExitRed: true,
                                      queueSafeFollowUp: false,
                                      arrowColors: _bonusColors,
                                    ),
                                    night: isDark,
                                    paused:
                                        gameState.isPaused ||
                                        gameState.isLoading,
                                    enabled: !gameState.isGameOver,
                                    showControls: false,
                                    queueSafeFollowUp: false,
                                    arrowColors: _bonusColors,
                                    onCue: (cue) => ref
                                        .read(feedbackProvider)
                                        .playShapeCue(cue),
                                    onRemovedAt: (index, tapPos) {
                                      if (_exiting ||
                                          !identical(board, _board)) {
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
                                      if (_exiting ||
                                          !identical(board, _board)) {
                                        return;
                                      }
                                      _spawnDelta(
                                        '-10',
                                        AppColors.wrongTap,
                                        tapPos,
                                      );
                                      ref
                                          .read(rapidProvider.notifier)
                                          .handleWrongTap(_boardArrows[index]);
                                    },
                                    ),
                                  ),
                                if (gameState.isLoading || gameState.isPaused)
                                  ColoredBox(
                                    color: boardColor,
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
                                                        .read(
                                                          rapidProvider
                                                              .notifier,
                                                        )
                                                        .togglePause();
                                                  },
                                                  style: FilledButton.styleFrom(
                                                    backgroundColor:
                                                        const Color(0xff0879e8),
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 32,
                                                          vertical: 14,
                                                        ),
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            24,
                                                          ),
                                                    ),
                                                  ),
                                                  child: const Text('Resume'),
                                                ),
                                              ],
                                            )
                                          : const CircularProgressIndicator(),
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
            // Floating +10 / -10 popups now render directly inside Flame.
          ],
        ),
      ),
    );
  }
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

class _SkyRoundButton extends StatefulWidget {
  const _SkyRoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_SkyRoundButton> createState() => _SkyRoundButtonState();
}

class _SkyRoundButtonState extends State<_SkyRoundButton> {
  int? _pointer;

  void _release(int pointer) {
    if (mounted && _pointer == pointer) setState(() => _pointer = null);
  }

  @override
  Widget build(BuildContext context) {
    final down = _pointer != null;
    return Tooltip(
      message: widget.tooltip,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (_pointer != null || e.buttons != 1) return;
          setState(() => _pointer = e.pointer);
        },
        onPointerUp: (e) => _release(e.pointer),
        onPointerCancel: (e) => _release(e.pointer),
        child: AnimatedScale(
          scale: down ? 0.93 : 1.0,
          duration: down ? Duration.zero : const Duration(milliseconds: 75),
          curve: Curves.easeOut,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(22),
            child: SizedBox.square(
              dimension: 42,
              child: _SkySurface(
                radius: 21,
                lift: 3,
                border: 1.6,
                child: Icon(
                  widget.icon,
                  size: 20,
                  color: const Color(0xff0962c9),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
