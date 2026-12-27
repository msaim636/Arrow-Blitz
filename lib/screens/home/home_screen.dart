import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/game_providers.dart';
import '../../logic/generator.dart';
import '../levels/level_select_screen.dart';
import '../rapid/rapid_screen.dart';
import '../tutorial/tutorial_screen.dart';

/// Main application menu hosting [ArrowBlitzHome], [ArrowBlitzModes], and
/// [ArrowBlitzMe] connected to saved progress, settings, and gameplay routes.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      precacheArrowBlitz(context);
    }
  }

  void _openLevels(ProgressState progress) {
    if (!progress.tutorialCompleted) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const TutorialScreen(),
        ),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const LevelSelectScreen(),
        ),
      );
    }
  }

  void _openRapid() {
    ref.read(rapidProvider.notifier).startRapid();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const RapidScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final settings = ref.watch(settingsProvider);
    final settingsController = ref.read(settingsProvider.notifier);

    return Scaffold(
      body: ArrowBlitzHome(
        key: const ValueKey('arrowblitz-home'),
        night: settings.darkMode,
        modesBuilder: (context, goHome) => ArrowBlitzModes(
          onBack: goHome,
          onLevels: () => _openLevels(progress),
          onRapid: _openRapid,
          rapidBest: progress.rapidBestScore,
          totalLevels: LevelGenerator.totalLevels,
          unlockedLevels:
              progress.unlockedLevel.clamp(0, LevelGenerator.totalLevels),
          rapidSeconds: RapidController.initialSeconds,
          night: settings.darkMode,
        ),
        profileBuilder: (context, goHome) => ArrowBlitzMe(
          onBack: goHome,
          playerName: 'Player',
          currentLevel:
              progress.unlockedLevel.clamp(1, LevelGenerator.totalLevels),
          totalLevels: LevelGenerator.totalLevels,
          rapidBest: progress.rapidBestScore,
          sound: settings.soundEnabled,
          vibration: settings.vibrationEnabled,
          darkMode: settings.darkMode,
          onSound: settingsController.toggleSound,
          onVibration: settingsController.toggleVibration,
          onDarkMode: settingsController.toggleDarkMode,
          onReplayTutorial: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (routeContext) {
                  void close() => Navigator.of(routeContext).pop();
                  return Scaffold(
                    body: ArrowBlitzTutorial(
                      night: settings.darkMode,
                      onSkip: close,
                      onComplete: close,
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class SettingsSheet extends ConsumerWidget {
  const SettingsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Settings',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sound'),
              secondary: const Icon(Icons.volume_up_outlined),
              value: settings.soundEnabled,
              onChanged: controller.toggleSound,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Vibration'),
              secondary: const Icon(Icons.vibration_outlined),
              value: settings.vibrationEnabled,
              onChanged: controller.toggleVibration,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dark Mode'),
              secondary: const Icon(Icons.dark_mode_outlined),
              value: settings.darkMode,
              onChanged: controller.toggleDarkMode,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.touch_app_outlined),
              title: const Text('Replay Tutorial'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (routeContext) {
                      void close() => Navigator.of(routeContext).pop();
                      return Scaffold(
                        body: ArrowBlitzTutorial(
                          night: settings.darkMode,
                          onSkip: close,
                          onComplete: close,
                        ),
                      );
                    },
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
