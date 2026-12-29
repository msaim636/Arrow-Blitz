import 'package:arrow_blitz/game/flame_board_view.dart';
import 'package:arrow_blitz/logic/game_providers.dart';
import 'package:arrow_blitz/main.dart';
import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sky_level_map/sky_level_map.dart';

void main() {
  testWidgets('Home screen renders ArrowBlitzHome, Modes, and Profile', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const ArrowBlitzApp(skipSplash: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ArrowBlitzHome), findsOneWidget);
    expect(find.byKey(const ValueKey('ab-play')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ab-play')));
    await tester.pumpAndSettle();
    expect(find.byType(ArrowBlitzModes), findsOneWidget);
    expect(find.byKey(const ValueKey('ab-levels')), findsOneWidget);
    expect(find.byKey(const ValueKey('ab-rapid')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ab-tab-profile')));
    await tester.pumpAndSettle();
    expect(find.byType(ArrowBlitzMe), findsOneWidget);
  });

  testWidgets('Levels tile opens SkyLevelMap and Retry transitions cleanly', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({'tutorial_completed': true});
    final prefs = await SharedPreferences.getInstance();

    late ProviderContainer container;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: Builder(
          builder: (context) {
            container = ProviderScope.containerOf(context);
            return const ArrowBlitzApp(skipSplash: true);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('ab-play')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ab-levels')));
    await tester.pumpAndSettle();
    expect(find.byType(SkyLevelMap), findsOneWidget);

    await tester.runAsync(() => ShapePack.load());
    await tester.tap(find.byKey(const ValueKey('sky-play')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    expect(find.byType(ArrowBlitzGame), findsOneWidget);
    expect(find.byType(FlameBoardView), findsOneWidget);
    expect(find.textContaining('Level 1'), findsWidgets);

    // Trigger 3 wrong taps to reach Game Over.
    final controller = container.read(levelsProvider.notifier);
    controller.handleWrongTap();
    controller.handleWrongTap();
    controller.handleWrongTap();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.byType(ArrowBlitzOutOfLives), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ab-result-retry')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(ArrowBlitzGame), findsOneWidget);
  });

  testWidgets('First launch shows TutorialScreen and Skip enters Level 1', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const ArrowBlitzApp(skipSplash: true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('ab-play')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ab-levels')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() => ShapePack.load());
    expect(find.byType(ArrowBlitzTutorial), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ab-tutorial-skip')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();

    expect(find.byType(ArrowBlitzGame), findsOneWidget);
    expect(find.byType(FlameBoardView), findsOneWidget);
  });
}
