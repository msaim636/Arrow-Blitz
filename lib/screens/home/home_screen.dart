import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/game_providers.dart';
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
  bool _navigatingLevels = false;
  bool _navigatingRapid = false;
  bool _navigatingTutorial = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _precached) return;
      _precached = true;
      precacheArrowBlitzMenu(context).catchError((_) {});
    });
  }

  Future<void> _openLevels(bool tutorialCompleted) async {
    if (_navigatingLevels || !mounted) return;
    _navigatingLevels = true;
    try {
      await Navigator.of(context).push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 140),
          reverseTransitionDuration: const Duration(milliseconds: 110),
          pageBuilder: (_, _, _) => tutorialCompleted
              ? const LevelSelectScreen()
              : const TutorialScreen(),
          transitionsBuilder: (_, animation, _, child) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: child,
          ),
        ),
      );
    } finally {
      _navigatingLevels = false;
    }
  }

  Future<void> _openRapid() async {
    if (_navigatingRapid || !mounted) return;
    _navigatingRapid = true;
    try {
      ref.read(rapidProvider.notifier).startRapid();
      await Navigator.of(context).push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 140),
          reverseTransitionDuration: const Duration(milliseconds: 110),
          pageBuilder: (_, _, _) => const RapidScreen(),
          transitionsBuilder: (_, animation, _, child) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: child,
          ),
        ),
      );
    } finally {
      _navigatingRapid = false;
    }
  }

  Future<void> _replayTutorial(bool darkMode) async {
    if (_navigatingTutorial || !mounted) return;
    _navigatingTutorial = true;
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (routeContext) {
            void close() => Navigator.of(routeContext).pop();
            return Scaffold(
              body: ArrowBlitzTutorial(
                night: darkMode,
                onSkip: close,
                onComplete: close,
              ),
            );
          },
        ),
      );
    } finally {
      _navigatingTutorial = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final unlockedLevel =
        ref.watch(progressProvider.select((p) => p.unlockedLevel));
    final rapidBestScore =
        ref.watch(progressProvider.select((p) => p.rapidBestScore));
    final tutorialCompleted =
        ref.watch(progressProvider.select((p) => p.tutorialCompleted));
    final soundEnabled =
        ref.watch(settingsProvider.select((s) => s.soundEnabled));
    final vibrationEnabled =
        ref.watch(settingsProvider.select((s) => s.vibrationEnabled));
    final darkMode = ref.watch(settingsProvider.select((s) => s.darkMode));
    final settingsController = ref.read(settingsProvider.notifier);

    return Scaffold(
      body: ArrowBlitzHome(
        key: const ValueKey('arrowblitz-home'),
        night: darkMode,
        modesBuilder: (context, goHome) => ArrowBlitzModes(
          onBack: goHome,
          onLevels: () => _openLevels(tutorialCompleted),
          onRapid: _openRapid,
          rapidBest: rapidBestScore,
          totalLevels: ShapePack.count,
          unlockedLevels: unlockedLevel.clamp(0, ShapePack.count),
          rapidSeconds: RapidController.initialSeconds,
          night: darkMode,
        ),
        profileBuilder: (context, goHome) => ArrowBlitzMe(
          onBack: goHome,
          playerName: 'Player',
          currentLevel: unlockedLevel.clamp(1, ShapePack.count),
          totalLevels: ShapePack.count,
          rapidBest: rapidBestScore,
          sound: soundEnabled,
          vibration: vibrationEnabled,
          darkMode: darkMode,
          onSound: settingsController.toggleSound,
          onVibration: settingsController.toggleVibration,
          onDarkMode: settingsController.toggleDarkMode,
          onReplayTutorial: () => _replayTutorial(darkMode),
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
