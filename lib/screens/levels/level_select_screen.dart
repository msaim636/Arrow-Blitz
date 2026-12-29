import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sky_level_map/sky_level_map.dart';

import '../../core/feedback_service.dart';
import '../../logic/game_providers.dart';
import 'levels_screen.dart';

/// Levels map screen hosting the supplied [SkyLevelMap] widget connected to
/// saved progress and gameplay.
class LevelSelectScreen extends ConsumerStatefulWidget {
  const LevelSelectScreen({super.key});

  @override
  ConsumerState<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends ConsumerState<LevelSelectScreen> {
  bool _isLaunching = false;

  Future<void> _startLevel(int levelNumber) async {
    if (_isLaunching || !mounted) return;
    _isLaunching = true;
    try {
      ref.read(levelsProvider.notifier).startLevel(levelNumber);
      await Navigator.of(context).push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 140),
          reverseTransitionDuration: const Duration(milliseconds: 110),
          pageBuilder: (_, _, _) => const LevelsScreen(),
          transitionsBuilder: (_, animation, _, child) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: child,
          ),
        ),
      );
    } finally {
      _isLaunching = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final currentLevel = progress.unlockedLevel.clamp(1, ShapePack.count);

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: SkyLevelMap(
              currentLevel: currentLevel,
              totalLevels: ShapePack.count,
              showNavigation: false,
              onPlay: _startLevel,
            ),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 14,
            child: Material(
              color: Colors.white.withValues(alpha: 0.88),
              shape: const CircleBorder(),
              elevation: 4,
              shadowColor: const Color(0xFF0A3B7A).withValues(alpha: 0.2),
              child: InkWell(
                onTap: () {
                  ref.read(feedbackProvider).onButtonTap();
                  Navigator.of(context).pop();
                },
                customBorder: const CircleBorder(),
                child: const SizedBox(
                  width: 42,
                  height: 42,
                  child: Icon(
                    Icons.chevron_left_rounded,
                    size: 28,
                    color: Color(0xFF133B70),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
