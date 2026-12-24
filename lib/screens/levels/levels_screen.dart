import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/feedback_service.dart';
import '../../logic/game_providers.dart';
import '../../logic/patterns.dart';
import '../../models/game_state.dart';
import '../../widgets/board_painter.dart';
import '../../widgets/hearts.dart';
import '../home/home_screen.dart';
import '../result/result_screen.dart';

/// Levels gameplay screen matching the reference layout:
/// - Top bar: back, "Level N", settings
/// - Sub-bar pill: remaining arrow count, 3 hearts, difficulty
/// - Center: zoomable BoardView
/// - Bottom: Hint button with count badge + grid-lines (#) toggle
class LevelsScreen extends ConsumerStatefulWidget {
  const LevelsScreen({super.key});

  @override
  ConsumerState<LevelsScreen> createState() => _LevelsScreenState();
}

class _LevelsScreenState extends ConsumerState<LevelsScreen> {
  bool _navigatedToResult = false;
  Timer? _transitionTimer;

  @override
  void dispose() {
    _transitionTimer?.cancel();
    super.dispose();
  }

  void _scheduleResultNavigation(GameState gameState) {
    if (_navigatedToResult) return;
    _navigatedToResult = true;

    _transitionTimer = Timer(const Duration(milliseconds: 360), () {
      if (!mounted) return;
      final isWin = gameState.isBoardComplete;
      final levelNum = gameState.levelNumber;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(
            isWin: isWin,
            mode: GameMode.levels,
            score: levelNum,
            bestScore: ref.read(progressProvider).unlockedLevel,
            previewLevel: gameState.initialLevel,
            onPrimaryAction: (resultContext, resultRef) {
              final nextLevel = isWin ? levelNum + 1 : levelNum;
              resultRef.read(levelsProvider.notifier).startLevel(nextLevel);
              Navigator.of(resultContext).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => const LevelsScreen(),
                ),
              );
            },
          ),
        ),
      );
    });
  }

  void _showSettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const SettingsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(levelsProvider);

    ref.listen<GameState>(levelsProvider, (_, next) {
      if (next.isBoardComplete) {
        ref.read(feedbackProvider).onBoardComplete();
        _scheduleResultNavigation(next);
      } else if (next.isGameOver) {
        _scheduleResultNavigation(next);
      }
    });

    final surfaceColor = Theme.of(context).colorScheme.surface;
    final onSurfaceColor = Theme.of(context).colorScheme.onSurface;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            children: [
              // Top bar: Back, Level N, Settings
              Row(
                children: [
                  _CircleButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    tooltip: 'Back',
                    surfaceColor: surfaceColor,
                    iconColor: onSurfaceColor,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  Text(
                    'Level ${gameState.levelNumber} · ${mixedPatternForLevel(gameState.levelNumber).name}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  _CircleButton(
                    icon: Icons.settings_outlined,
                    tooltip: 'Settings',
                    surfaceColor: surfaceColor,
                    iconColor: onSurfaceColor,
                    onTap: () => _showSettings(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Sub-bar pill: Remaining arrows, 3 hearts, Difficulty
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.near_me_rounded,
                      size: 16,
                      color: onSurfaceColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${gameState.level.arrows.length}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: onSurfaceColor,
                      ),
                    ),
                    const SizedBox(width: 16),
                    HeartsBar(lives: gameState.lives),
                    const SizedBox(width: 16),
                    Text(
                      gameState.difficulty,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: onSurfaceColor.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: gameState.isLoading
                      ? const CircularProgressIndicator()
                      : BoardView(
                          level: gameState.level,
                          highlightedArrowId: gameState.highlightedArrowId,
                          redArrowIds: gameState.redArrowIds,
                          showGridLines: gameState.showGridLines,
                          onArrowExit: (arrow, _) {
                            ref.read(feedbackProvider).onValidTap();
                            ref
                                .read(levelsProvider.notifier)
                                .handleArrowExit(arrow);
                          },
                          onArrowBlocked: (arrow, _) {
                            ref.read(feedbackProvider).onBlockedTap();
                            ref
                                .read(levelsProvider.notifier)
                                .handleWrongTap(arrow);
                          },
                        ),
                ),
              ),
              // Bottom controls: Hint with count badge + Grid-lines (#) toggle
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        InkWell(
                          onTap: gameState.hintsRemaining > 0
                              ? () =>
                                  ref.read(levelsProvider.notifier).showHint()
                              : null,
                          borderRadius: BorderRadius.circular(28),
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: surfaceColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: gameState.hintsRemaining > 0
                                    ? const Color(0xFF1D9BF0)
                                    : AppColors.emptyDot,
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              Icons.lightbulb_outline_rounded,
                              color: gameState.hintsRemaining > 0
                                  ? onSurfaceColor
                                  : onSurfaceColor.withValues(alpha: 0.35),
                              size: 26,
                            ),
                          ),
                        ),
                        Positioned(
                          top: -4,
                          right: -4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: const BoxDecoration(
                              color: Color(0xFF1D9BF0),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${gameState.hintsRemaining}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 20),
                    InkWell(
                      onTap: () =>
                          ref.read(levelsProvider.notifier).toggleGridLines(),
                      borderRadius: BorderRadius.circular(28),
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: gameState.showGridLines
                              ? const Color(0xFF1D9BF0).withValues(alpha: 0.15)
                              : surfaceColor,
                          shape: BoxShape.circle,
                          border: gameState.showGridLines
                              ? Border.all(
                                  color: const Color(0xFF1D9BF0),
                                  width: 2,
                                )
                              : null,
                        ),
                        child: Icon(
                          Icons.tag_rounded,
                          color: gameState.showGridLines
                              ? const Color(0xFF1D9BF0)
                              : onSurfaceColor,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.surfaceColor,
    required this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color surfaceColor;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
          child: Icon(icon, size: 19, color: iconColor),
        ),
      ),
    );
  }
}
