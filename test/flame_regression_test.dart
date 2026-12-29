import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:arrow_blitz/game/arrow_blitz_flame.dart';
import 'package:arrow_blitz/game/flame_board_view.dart';
import 'package:arrow_blitz/logic/game_providers.dart';
import 'package:arrow_blitz/logic/generator.dart';
import 'package:arrow_blitz/screens/rapid/rapid_screen.dart';
import 'package:arrow_blitz/screens/levels/levels_screen.dart';
import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _frame = Duration(milliseconds: 16);

Offset _head(WidgetTester t, ShapeController board, int k) {
  final box = t.renderObject<RenderBox>(
    find.byKey(const ValueKey('flame-grid')),
  );
  final s = box.size;
  final b = board.level;
  final unit = b.boardScale * math.min(s.width / (b.w + .9), s.height / (b.h + .9));
  final p = b.paths[k].last;
  return box.localToGlobal(
    s.center(Offset.zero) +
        Offset(p % b.w + .5 - b.w / 2, p ~/ b.w + .5 - b.h / 2) * unit,
  );
}

ShapeController _board() {
  final board = ShapeController(
    ShapeLevel.fromBoard(
      id: 1,
      w: 4,
      h: 2,
      paths: [
        [0, 1],
        [2, 3],
        [4, 5],
      ],
    ),
  );
  addTearDown(board.dispose);
  return board;
}

Future<ProviderContainer> _container() async {
  SharedPreferences.setMockInitialValues({
    StorageKeys.soundEnabled: false,
    StorageKeys.vibrationEnabled: false,
  });
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  testWidgets('One move only re-records one batch on a dense campaign board', (
    t,
  ) async {
    final pack = (await t.runAsync(ShapePack.load))!;
    final board = ShapeController(pack.level(286));
    addTearDown(board.dispose);
    final game = ArrowBlitzFlameGame(controller: board);
    await t.pumpWidget(
      MaterialApp(
        home: FlameBoardView(
          game: game,
          controller: board,
          showControls: false,
        ),
      ),
    );
    await t.pumpAndSettle(_frame);
    final initialCount = board.level.paths.length;
    expect(board.remaining, initialCount);
    expect(game.paused, isTrue);
    expect(game.debugGeometryBuilds, board.remaining);
    final initial = game.debugBatchRecordings;
    expect(initial, greaterThan(1));
    await t.tapAt(_head(t, board, board.moves.first));
    await t.pump(_frame);
    expect(board.remaining, initialCount - 1);
    expect(game.debugBatchRecordings, initial + 1);
    for (var i = 0; i < 15; i++) {
      await t.pump(_frame);
    }
    expect(game.debugBatchRecordings, initial + 1);
    expect(game.debugGeometryBuilds, initialCount);
    await t.pumpAndSettle(_frame);
    expect(game.paused, isTrue);
    expect(board.requestHint(), isTrue);
    await t.pump(_frame);
    expect(game.debugBatchRecordings, initial + 2);
    expect(game.paused, isTrue);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Pause freezes the slide, then Flame handles a freed red arrow once',
    (t) async {
      final board = _board();
      final game = ArrowBlitzFlameGame(controller: board, autoExitRed: true);
      final exits = <int>[];
      var blocked = 0;
      Widget host(bool paused) => MaterialApp(
        home: FlameBoardView(
          controller: board,
          game: game,
          paused: paused,
          showControls: false,
          queueSafeFollowUp: false,
          onRemoved: exits.add,
          onBlocked: (_) => blocked++,
        ),
      );
      await t.pumpWidget(host(false));
      await t.pumpAndSettle(_frame);
      await t.tapAt(_head(t, board, 0));
      await t.pumpAndSettle(_frame);
      expect(blocked, 1);
      expect(board.isRed(0), isTrue);
      await t.tapAt(_head(t, board, 1));
      await t.pump(_frame);
      await t.pumpWidget(host(true));
      expect(game.paused, isTrue);
      await t.tapAt(_head(t, board, 2));
      await t.pump(const Duration(seconds: 2));
      expect(exits, [1]);
      expect(board.remaining, 2);
      await t.pumpWidget(host(false));
      await t.pumpAndSettle(_frame);
      expect(exits, [1, 0]);
      expect(board.hasRed, isFalse);
      expect(board.remaining, 1);
      expect(game.paused, isTrue);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'A short final exit retains its own position and wins exactly once',
    (t) async {
      final board = ShapeController(
        ShapeLevel.fromBoard(
          id: 1,
          w: 10,
          h: 2,
          paths: [
            [0, 1],
            [18, 19],
          ],
        ),
      );
      addTearDown(board.dispose);
      final removed = <int, Offset>{};
      var wins = 0;
      await t.pumpWidget(
        MaterialApp(
          home: FlameBoardView(
            controller: board,
            showControls: false,
            onRemovedAt: (k, position) => removed[k] = position,
            onCleared: () => wins++,
          ),
        ),
      );
      await t.pumpAndSettle(_frame);
      final last = _head(t, board, 1);
      await t.tapAt(_head(t, board, 0));
      await t.tapAt(last);
      await t.tapAt(last);
      expect(wins, 0);
      for (var i = 0; i < 14; i++) {
        await t.pump(_frame);
      }
      expect(wins, 0);
      await t.pumpAndSettle(_frame);
      expect(removed[1], last);
      expect(wins, 1);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Pinch, drag and cancelled touches cost no move or heart', (
    t,
  ) async {
    final board = _board();
    var blocked = 0;
    await t.pumpWidget(
      MaterialApp(
        home: FlameBoardView(
          controller: board,
          showControls: false,
          onBlocked: (_) => blocked++,
        ),
      ),
    );
    await t.pumpAndSettle(_frame);
    final a = await t.startGesture(_head(t, board, 1), pointer: 7);
    final b = await t.startGesture(_head(t, board, 2), pointer: 8);
    await a.moveBy(const Offset(60, -30));
    await b.moveBy(const Offset(-60, 30));
    await a.up();
    await b.up();
    await t.pumpAndSettle(_frame);
    final cancel = await t.startGesture(_head(t, board, 0));
    await cancel.cancel();
    await t.dragFrom(_head(t, board, 0), const Offset(50, 10));
    await t.pumpAndSettle(_frame);
    expect(board.remaining, 3);
    expect(blocked, 0);
    await t.tapAt(_head(t, board, 2));
    await t.pumpAndSettle(_frame);
    expect(board.remaining, 2);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Rapid keeps its widget on ordinary taps, timer ticks and pause',
    (t) async {
      final container = await _container();
      final clock = container.read(rapidProvider.notifier);
      clock.startRapid(seed: 77, startTimer: false);
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: RapidScreen()),
        ),
      );
      await t.pumpAndSettle(_frame);
      final finder = find.byType(FlameBoardView);
      final view = t.widget<FlameBoardView>(finder);
      final board = view.controller;
      final initial = board.remaining;
      await t.tapAt(_head(t, board, board.moves.first));
      clock.tick();
      await t.pump(_frame);
      expect(t.widget<FlameBoardView>(finder), same(view));
      expect(container.read(rapidProvider).level.arrows.length, initial - 1);
      expect(board.remaining, initial - 1);
      clock.togglePause();
      await t.pump(_frame);
      expect(find.text('Paused'), findsOneWidget);
      expect(t.widget<FlameBoardView>(finder).game, same(view.game));
      expect(view.game!.paused, isTrue);
      clock.togglePause();
      await t.pumpAndSettle(_frame);
      await t.tapAt(_head(t, board, board.moves.first));
      await t.pumpAndSettle(_frame);
      expect(board.remaining, initial - 2);
      expect(
        container.read(rapidProvider).level.arrows.length,
        board.remaining,
      );
      await t.pumpWidget(const SizedBox());
    },
  );

  test(
    'Rapid ignores duplicate bonus events and stale worker results',
    () async {
      final c = await _container();
      final clock = c.read(rapidProvider.notifier);
      clock.startRapid(seed: 70);
      expect(c.read(rapidProvider).isLoading, isTrue);
      clock.tick();
      expect(c.read(rapidProvider).timeSeconds, 60);
      clock.startRapid(seed: 42, startTimer: false);
      final bonus = c
          .read(rapidProvider)
          .level
          .arrows
          .firstWhere((a) => a.isBonus);
      clock.handleArrowExit(bonus);
      clock.handleArrowExit(bonus);
      expect(c.read(rapidProvider).timeSeconds, 70);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(c.read(rapidProvider).levelNumber, 42);
      expect(c.read(rapidProvider).timeSeconds, 70);
    },
  );

  test(
    'A timed Rapid round can load, pause and advance to a prepared board',
    () async {
      final c = await _container();
      final clock = c.read(rapidProvider.notifier);
      Future<void> loaded() async {
        final ready = Completer<void>();
        final sub = c.listen(rapidProvider, (_, s) {
          if (!s.isLoading && !ready.isCompleted) ready.complete();
        }, fireImmediately: true);
        await ready.future.timeout(const Duration(seconds: 12));
        sub.close();
      }

      clock.startRapid(seed: 42);
      clock.togglePause();
      await loaded();
      expect(c.read(rapidProvider).isPaused, isTrue);
      clock.tick();
      expect(c.read(rapidProvider).timeSeconds, 60);
      clock.togglePause();
      final first = c.read(rapidProvider).level;
      for (final arrow in LevelGenerator.solve(first)!) {
        clock.handleArrowExit(arrow);
      }
      await loaded();
      final next = c.read(rapidProvider);
      expect(next.boardCount, 1);
      expect(next.level.columns, 20);
      expect(next.levelNumber, 43);
      expect(LevelGenerator.solve(next.level), isNotNull);
      clock.stopTimer();
    },
  );

  testWidgets(
    'Closing mid-slide flushes the latest campaign snapshot and reopens it',
    (t) async {
      final container = await _container();
      final prefs = container.read(sharedPreferencesProvider);
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.runAsync(ShapePack.load);
      Widget screen() => UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: LevelsScreen()),
      );
      await t.pumpWidget(screen());
      await t.pump();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await t.pump();
      await t.pumpAndSettle(
        _frame,
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 4),
      );
      final finder = find.byType(FlameBoardView);
      final view = t.widget<FlameBoardView>(finder);
      final board = view.controller;
      final firstTwo = board.level.guide.take(2).toList();
      for (final k in firstTwo) {
        await t.tapAt(_head(t, board, k));
      }
      await t.pump(_frame);
      expect(t.widget<FlameBoardView>(finder), same(view));
      expect(board.remaining, 2);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      final saved = jsonDecode(
        prefs.getString('levels/${ShapePack.version}/1')!,
      );
      expect(saved['removed'], firstTwo);
      await t.pumpWidget(screen());
      await t.pump();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await t.pump();
      await t.pumpAndSettle(
        _frame,
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 4),
      );
      expect(t.widget<FlameBoardView>(finder).controller.remaining, 2);
      await t.pumpWidget(const SizedBox());
    },
  );

  test('A current save keeps its unlocked level on upgrade', () async {
    SharedPreferences.setMockInitialValues({
      StorageKeys.levelsPackVersion: ShapePack.version,
      StorageKeys.unlockedLevel: 112,
      StorageKeys.rapidBestScore: 9,
    });
    final prefs = await SharedPreferences.getInstance();
    await migrateLevelsProgress(prefs);
    expect(prefs.getInt(StorageKeys.unlockedLevel), 112);
    expect(prefs.getInt(StorageKeys.rapidBestScore), 9);
  });

  test('300-slot progress survives stale saves and repeated upgrades', () async {
    for (final version in ShapePack.previous300) {
      SharedPreferences.setMockInitialValues({
        StorageKeys.levelsPackVersion: version,
        StorageKeys.unlockedLevel: 171,
        StorageKeys.rapidBestScore: 14,
        'levels/sky-shapes-1/1': '{}',
      });
      final prefs = await SharedPreferences.getInstance();
      await migrateLevelsProgress(prefs);
      await migrateLevelsProgress(prefs);
      expect(prefs.getString(StorageKeys.levelsPackVersion), ShapePack.version);
      expect(prefs.getInt(StorageKeys.unlockedLevel), 171);
      expect(prefs.getInt(StorageKeys.rapidBestScore), 14);
    }
  });

  testWidgets('Both tap and fit use the same bounds from 1 through 300', (t) async {
    final pack = (await t.runAsync(ShapePack.load))!;
    for (final id in [1, 2, 3, 4, 7, 8, 50, 51, 300]) {
      final c = ShapeController(pack.level(id));
      await t.pumpWidget(MaterialApp(home: FlameBoardView(
        key: ObjectKey(c), controller: c, showControls: false,
      )));
      await t.pumpAndSettle(_frame);
      final arrow = c.level.guide.first;
      expect(c.requestHint(), isTrue);
      expect(c.hint, arrow);
      await t.pump(_frame);
      await t.tapAt(_head(t, c, arrow));
      await t.pump(_frame);
      expect(c.remaining, c.level.paths.length - 1);
      await t.pumpWidget(const SizedBox());
      c.dispose();
    }
  });
}
