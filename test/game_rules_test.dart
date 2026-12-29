import 'package:arrow_blitz/logic/game_providers.dart';
import 'package:arrow_blitz/logic/path_check.dart';
import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await ShapePack.load();
  });
  group('LevelsController rules', () {
    test('starts with 3 lives and decrements on wrong tap until game over', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final controller = container.read(levelsProvider.notifier);
      expect(container.read(levelsProvider).lives, 3);
      expect(container.read(levelsProvider).isGameOver, isFalse);

      controller.handleWrongTap();
      expect(container.read(levelsProvider).lives, 2);

      controller.handleWrongTap();
      expect(container.read(levelsProvider).lives, 1);

      controller.handleWrongTap();
      expect(container.read(levelsProvider).lives, 0);
      expect(container.read(levelsProvider).isGameOver, isTrue);
    });

    test('showHint highlights an arrow that can exit', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final controller = container.read(levelsProvider.notifier);
      controller.startLevel(1);
      controller.showHint();

      final state = container.read(levelsProvider);
      expect(state.highlightedArrowId, isNotNull);
      final highlighted = state.level.arrows.firstWhere(
        (a) => a.id == state.highlightedArrowId,
      );
      expect(PathCheck.canExit(highlighted, state.level), isTrue);
    });

    test('clearing all arrows unlocks and persists the next level', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final controller = container.read(levelsProvider.notifier);
      controller.startLevel(1);

      // Solve the board by repeatedly exiting solvable arrows.
      while (!container.read(levelsProvider).isBoardComplete) {
        final state = container.read(levelsProvider);
        final solvable = state.level.arrows.firstWhere(
          (a) => PathCheck.canExit(a, state.level),
        );
        controller.handleArrowExit(solvable);
      }

      expect(container.read(levelsProvider).isBoardComplete, isTrue);
      expect(container.read(progressProvider).unlockedLevel, 2);
      expect(prefs.getInt(StorageKeys.unlockedLevel), 2);
    });

    test('blocked arrow stays red and auto-exits sequentially after obstacle clears', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final controller = container.read(levelsProvider.notifier);
      controller.startLevel(3);

      final state = container.read(levelsProvider);
      final blocked = state.level.arrows.firstWhere(
        (a) => !PathCheck.canExit(a, state.level),
      );

      if (!PathCheck.canExit(blocked, state.level)) {
        controller.handleWrongTap(blocked);
        expect(
          container.read(levelsProvider).redArrowIds.contains(blocked.id),
          isTrue,
        );

        // Exit all other solvable arrows; blocked should NOT exit in the same frame.
        while (true) {
          final current = container.read(levelsProvider);
          if (PathCheck.canExit(blocked, current.level)) {
            break;
          }
          final solvable = current.level.arrows.firstWhere(
            (a) => PathCheck.canExit(a, current.level),
          );
          controller.handleArrowExit(solvable);
        }

        // Immediately after blocker exits, red arrow is still on board waiting its turn.
        expect(
          container
              .read(levelsProvider)
              .level
              .arrows
              .any((a) => a.id == blocked.id),
          isTrue,
        );

        // After the obstacle finishes exiting (stepAutoExit), red arrow exits.
        controller.stepAutoExit();
        expect(
          container
              .read(levelsProvider)
              .level
              .arrows
              .any((a) => a.id == blocked.id),
          isFalse,
        );
        expect(
          container.read(levelsProvider).redArrowIds.contains(blocked.id),
          isFalse,
        );
      }
    });
  });

  group('RapidController rules', () {
    test('starts at 60s, ticks down, and subtracts 10s on wrong tap', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final controller = container.read(rapidProvider.notifier);
      controller.startRapid(seed: 10, startTimer: false);

      expect(container.read(rapidProvider).timeSeconds, 60);
      expect(container.read(rapidProvider).boardCount, 0);

      controller.tick();
      expect(container.read(rapidProvider).timeSeconds, 59);

      controller.handleWrongTap();
      expect(container.read(rapidProvider).timeSeconds, 49);
    });

    test('bonus arrow exit adds +10s, normal arrow exit adds +0s', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final controller = container.read(rapidProvider.notifier);
      controller.startRapid(seed: 42, startTimer: false);

      final initialState = container.read(rapidProvider);
      final bonusArrow = initialState.level.arrows.firstWhere((a) => a.isBonus);
      final normalArrow = initialState.level.arrows.firstWhere(
        (a) => !a.isBonus,
      );

      controller.handleArrowExit(normalArrow);
      expect(container.read(rapidProvider).timeSeconds, 60);

      controller.handleArrowExit(bonusArrow);
      expect(container.read(rapidProvider).timeSeconds, 70);
    });

    test('clearing board increments boardCount, carries time, and saves best score at 0s', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final controller = container.read(rapidProvider.notifier);
      controller.startRapid(seed: 7, startTimer: false);
      controller.tick(); // 59s remaining

      // Clear all arrows on the first board.
      while (container.read(rapidProvider).boardCount == 0) {
        final state = container.read(rapidProvider);
        final solvable = state.level.arrows.firstWhere(
          (a) => PathCheck.canExit(a, state.level),
        );
        controller.handleArrowExit(solvable);
      }

      final afterClear = container.read(rapidProvider);
      expect(afterClear.boardCount, 1);
      expect(afterClear.timeSeconds, greaterThanOrEqualTo(59));
      expect(afterClear.level.arrows, isNotEmpty);

      // Drain remaining time to 0 via wrong taps.
      while (!container.read(rapidProvider).isGameOver) {
        controller.handleWrongTap();
      }

      expect(container.read(rapidProvider).timeSeconds, 0);
      expect(container.read(progressProvider).rapidBestScore, 1);
      expect(prefs.getInt(StorageKeys.rapidBestScore), 1);
    });
  });
}
