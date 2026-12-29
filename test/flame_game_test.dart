import 'dart:math' as math;

import 'package:arrow_blitz/game/arrow_blitz_flame.dart';
import 'package:arrow_blitz/game/flame_board_view.dart';
import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'collision_fixture.dart';

void main() {
  ShapeController testBoard([ShapeLevel? level]) {
    final board = ShapeController(level ?? collisionFixture());
    addTearDown(board.dispose);
    return board;
  }

  Offset spot(WidgetTester t, ShapeController c, int k) {
    final r = t.getRect(find.byKey(const ValueKey('flame-grid')));
    final cell = math.min(
      r.width / (c.level.w + .9),
      r.height / (c.level.h + .9),
    );
    final p = c.level.paths[k].last;
    return r.center +
        Offset(
              (p % c.level.w) - (c.level.w - 1) / 2,
              (p ~/ c.level.w) - (c.level.h - 1) / 2,
            ) *
            cell;
  }

  testWidgets('Flame skips entry reveal and overlaps two rapid legal exits', (
    t,
  ) async {
    final c = testBoard();
    final removed = <int>[];
    final cues = <ShapeCue>[];
    final game = ArrowBlitzFlameGame(controller: c);
    await t.pumpWidget(
      MaterialApp(
        home: FlameBoardView(
          controller: c,
          game: game,
          showControls: false,
          onRemoved: removed.add,
          onCue: cues.add,
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 48));

    final first = spot(t, c, 9);
    await t.tapAt(first);
    expect(c.remaining, 9);
    // Repeating a vacated cell while sliding must do nothing.
    await t.tapAt(first);
    await t.pump(const Duration(milliseconds: 30));
    await t.tapAt(spot(t, c, 3));
    expect(removed, [9, 3]);
    expect(c.remaining, 8);
    expect(cues.where((x) => x == ShapeCue.slide), hasLength(2));
    expect(game.debugHasActiveMotion, isTrue);

    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 30));
    }
    expect(game.debugHasActiveMotion, isFalse);
    expect(game.paused, isTrue);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Flame charges one life, executes safe follow-up, wins once', (
    t,
  ) async {
    final c = testBoard();
    int lives = 3, wins = 0;
    final removed = <int>[];
    final game = ArrowBlitzFlameGame(controller: c);
    await t.pumpWidget(
      MaterialApp(
        home: FlameBoardView(
          controller: c,
          game: game,
          showControls: false,
          onBlocked: (_) => lives--,
          onRemoved: removed.add,
          onCleared: () => wins++,
        ),
      ),
    );
    await t.pump();
    // Wait for entry animation to finish.
    await t.pumpAndSettle(const Duration(milliseconds: 16));

    await t.tapAt(spot(t, c, 2)); // blocked
    await t.pump(const Duration(milliseconds: 35));
    await t.tapAt(spot(t, c, 2)); // duplicate blocked ignored
    await t.tapAt(spot(t, c, 9)); // safe follow-up queued
    expect(lives, 3);
    expect(c.remaining, 10);

    // Let bounce finish and post-frame follow-up execute.
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 30));
    }
    expect(lives, 2);
    expect(c.isRed(2), isTrue);
    expect(removed, [9]);

    for (final k in [3, 1, 2, 4, 7, 8, 0, 6, 5]) {
      expect(c.isFree(k), isTrue);
      await t.tapAt(spot(t, c, k));
      await t.pump(const Duration(milliseconds: 26));
    }
    expect(wins, 0);
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 30));
    }
    expect(c.cleared, isTrue);
    expect(wins, 1);
    expect(removed, hasLength(10));
    expect(removed.toSet(), hasLength(10));
    expect(lives, 2);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Flame reuses one game instance across Rapid board swaps', (
    t,
  ) async {
    final c1 = testBoard();
    final c2 = testBoard(ShapeLevel.fromBoard(id: 2, w: 2, h: 2, paths: const [[0, 1], [3, 2]]));
    final game = ArrowBlitzFlameGame(controller: c1, queueSafeFollowUp: false);
    await t.pumpWidget(
      MaterialApp(
        home: FlameBoardView(
          controller: c1,
          game: game,
          showControls: false,
          queueSafeFollowUp: false,
        ),
      ),
    );
    await t.pump();
    expect(identical(game.controller, c1), isTrue);

    await t.pumpWidget(
      MaterialApp(
        home: FlameBoardView(
          controller: c2,
          game: game,
          showControls: false,
          queueSafeFollowUp: false,
        ),
      ),
    );
    await t.pump();
    expect(identical(game.controller, c2), isTrue);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
