import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/game_providers.dart';
import '../levels/levels_screen.dart';

/// First-time interactive tutorial hosting [ArrowBlitzTutorial] and connecting
/// completion/skip to saved onboarding state and Level 1.
class TutorialScreen extends ConsumerWidget {
  const TutorialScreen({super.key});

  void _finishToLevel1(BuildContext context, WidgetRef ref) {
    ref.read(progressProvider.notifier).completeTutorial();
    ref.read(levelsProvider.notifier).startLevel(1);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const LevelsScreen()),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = ref.watch(settingsProvider.select((s) => s.darkMode));

    return Scaffold(
      body: ArrowBlitzTutorial(
        night: isDark,
        onComplete: () => _finishToLevel1(context, ref),
        onSkip: () => _finishToLevel1(context, ref),
      ),
    );
  }
}
