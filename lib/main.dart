import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/constants.dart';
import 'core/feedback_service.dart';
import 'core/theme.dart';
import 'logic/game_providers.dart';
import 'screens/home/home_screen.dart';
import 'screens/splash/loading_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await migrateLevelsProgress(prefs);

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const ArrowBlitzApp(),
    ),
  );
}

class ArrowBlitzApp extends ConsumerWidget {
  const ArrowBlitzApp({super.key, this.skipSplash = false});

  final bool skipSplash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Initialize FeedbackService so global UI button click sounds are wired.
    ref.watch(feedbackProvider);
    final darkMode = ref.watch(settingsProvider.select((s) => s.darkMode));

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
      home: skipSplash ? const HomeScreen() : const LoadingScreen(),
    );
  }
}
