import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../logic/game_providers.dart';
import '../../logic/generator.dart';
import '../../logic/patterns.dart';
import 'levels_screen.dart';

/// Unified level selector displaying all 250 levels in one grid.
///
/// Respects [AppConstants.unlockAllLevels]: when `true`, all 250 levels are
/// unlocked for testing.
class LevelSelectScreen extends ConsumerWidget {
  const LevelSelectScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final surfaceColor = Theme.of(context).colorScheme.surface;
    final onSurfaceColor = Theme.of(context).colorScheme.onSurface;
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            children: [
              Row(
                children: [
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(22),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 19,
                        color: onSurfaceColor,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'All Levels (${LevelGenerator.totalLevels})',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  const SizedBox(width: 44),
                ],
              ),
              if (AppConstants.unlockAllLevels) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text(
                    'Test Mode: All 250 Levels Unlocked',
                    style: TextStyle(
                      color: Color(0xFF10B981),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 96,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.88,
                  ),
                  itemCount: LevelGenerator.totalLevels,
                  itemBuilder: (context, index) {
                    final levelNumber = index + 1;
                    final spec = mixedPatternForLevel(levelNumber);
                    final isUnlocked = AppConstants.unlockAllLevels ||
                        levelNumber <= progress.unlockedLevel;
                    final isCompleted = levelNumber < progress.unlockedLevel;
                    final isCurrent = levelNumber == progress.unlockedLevel;

                    return InkWell(
                      onTap: isUnlocked
                          ? () {
                              ref
                                  .read(levelsProvider.notifier)
                                  .startLevel(levelNumber);
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const LevelsScreen(),
                                ),
                              );
                            }
                          : null,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? primaryColor
                              : surfaceColor,
                          borderRadius: BorderRadius.circular(16),
                          border: isCompleted && !isCurrent
                              ? Border.all(
                                  color: const Color(0xFF10B981)
                                      .withValues(alpha: 0.5),
                                  width: 1.5,
                                )
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isUnlocked ? spec.icon : Icons.lock_outline_rounded,
                              size: 20,
                              color: isCurrent
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : isUnlocked
                                      ? onSurfaceColor
                                      : onSurfaceColor.withValues(alpha: 0.35),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$levelNumber',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: isCurrent
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : isUnlocked
                                        ? onSurfaceColor
                                        : onSurfaceColor.withValues(alpha: 0.4),
                              ),
                            ),
                            Text(
                              spec.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: (isCurrent
                                        ? Theme.of(context).colorScheme.onPrimary
                                        : onSurfaceColor)
                                    .withValues(alpha: isUnlocked ? 0.7 : 0.3),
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
        ),
      ),
    );
  }
}
