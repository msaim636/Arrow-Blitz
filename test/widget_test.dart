import 'package:arrow_blitz/logic/game_providers.dart';
import 'package:arrow_blitz/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Home screen renders Levels, Rapid, and Rapid Best score', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const ArrowBlitzApp(),
      ),
    );

    expect(find.text('ArrowBlitz'), findsOneWidget);
    expect(find.text('Levels'), findsOneWidget);
    expect(find.text('Rapid'), findsOneWidget);
    expect(find.text('Rapid Best: 0'), findsOneWidget);
  });

  testWidgets('Levels game over Retry transitions cleanly without disposed ref', (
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
            return const ArrowBlitzApp();
          },
        ),
      ),
    );

    await tester.tap(find.text('Levels'));
    await tester.pumpAndSettle();
    expect(find.text('All Levels (250)'), findsOneWidget);

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Level 1'), findsOneWidget);

    // Trigger 3 wrong taps to reach Game Over.
    final controller = container.read(levelsProvider.notifier);
    controller.handleWrongTap();
    controller.handleWrongTap();
    controller.handleWrongTap();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Out of Lives'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Level 1'), findsOneWidget);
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
        child: const ArrowBlitzApp(),
      ),
    );

    await tester.tap(find.text('Levels'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('How to Play'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Level 1'), findsOneWidget);
  });
}
