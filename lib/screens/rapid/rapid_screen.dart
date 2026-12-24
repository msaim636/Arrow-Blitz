import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/feedback_service.dart';
import '../../logic/game_providers.dart';
import '../../models/game_state.dart';
import '../../widgets/board_painter.dart';
import '../../widgets/timer_bar.dart';
import '../result/result_screen.dart';

/// Rapid gameplay screen: countdown timer, board count, pause, and floating
/// +10 / -5 feedback from tap location.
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

  @override
  void dispose() {
    _transitionTimer?.cancel();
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

    ref.listen<GameState>(rapidProvider, (prev, next) {
      if (prev != null && next.boardCount > prev.boardCount) {
        ref.read(feedbackProvider).onBoardComplete();
      }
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
        body: SafeArea(
          child: Stack(
            key: _stackKey,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _CircleControlButton(
                          icon: Icons.arrow_back_ios_new_rounded,
                          tooltip: 'Back',
                          onTap: () {
                            ref.read(rapidProvider.notifier).stopTimer();
                            Navigator.of(context).pop();
                          },
                        ),
                        const Spacer(),
                        TimerBar(
                          timeSeconds: gameState.timeSeconds,
                          boardCount: gameState.boardCount,
                        ),
                        const Spacer(),
                        _CircleControlButton(
                          icon: gameState.isPaused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                          tooltip: gameState.isPaused ? 'Resume' : 'Pause',
                          onTap: () =>
                              ref.read(rapidProvider.notifier).togglePause(),
                        ),
                      ],
                    ),
                    Expanded(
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
                                    onPressed: () => ref
                                        .read(rapidProvider.notifier)
                                        .togglePause(),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.arrowLine,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 32,
                                        vertical: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(24),
                                      ),
                                    ),
                                    child: const Text('Resume'),
                                  ),
                                ],
                              )
                            : BoardView(
                                level: gameState.level,
                                redArrowIds: gameState.redArrowIds,
                                onArrowExit: (arrow, tapPos) {
                                  ref.read(feedbackProvider).onValidTap();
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
                                onArrowBlocked: (arrow, tapPos) {
                                  ref.read(feedbackProvider).onBlockedTap();
                                  _spawnDelta(
                                    '-5',
                                    AppColors.wrongTap,
                                    tapPos,
                                  );
                                  ref
                                      .read(rapidProvider.notifier)
                                      .handleWrongTap(arrow);
                                },
                              ),
                      ),
                    ),
                  ],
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

class _CircleControlButton extends StatelessWidget {
  const _CircleControlButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaceColor = Theme.of(context).colorScheme.surface;
    final onSurfaceColor = Theme.of(context).colorScheme.onSurface;

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: surfaceColor,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: onSurfaceColor),
        ),
      ),
    );
  }
}
