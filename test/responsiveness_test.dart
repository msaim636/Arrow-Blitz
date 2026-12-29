import 'dart:math' as math;

import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'collision_fixture.dart';

void main() {
  ShapeController firstBoard() {
    final board = ShapeController(collisionFixture());
    addTearDown(board.dispose);
    return board;
  }

  Offset spot(WidgetTester t, ShapeController c, int k) {
    final r = t.getRect(find.byKey(const ValueKey('shape-grid')));
    final cell = math.min(r.width, r.height) / 6.9;
    final p = c.level.paths[k].last;
    return r.center + Offset((p % 6) - 2.5, (p ~/ 6) - 2.5) * cell;
  }

  testWidgets('First input skips reveal and two rapid exits overlap',
      (t) async {
    final c = firstBoard();
    final removed = <int>[];
    final audio = <ShapeCue>[];
    await t.pumpWidget(MaterialApp(
      home: ShapeBoard(
        controller: c,
        showControls: false,
        onRemoved: removed.add,
        onCue: audio.add,
      ),
    ));
    await t.pump(const Duration(milliseconds: 48));
    final first = spot(t, c, 9);
    await t.tapAt(first);
    expect(c.remaining, 9);
    // Repeating a vacated cell while it slides away must do nothing.
    await t.tapAt(first);
    await t.pump(const Duration(milliseconds: 30));
    await t.tapAt(spot(t, c, 3));
    expect(removed, [9, 3]);
    expect(c.remaining, 8);
    expect(audio.where((x) => x == ShapeCue.slide), hasLength(2));
    await t.pump();
    expect(find.byKey(const ValueKey('shape-motion')), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('shape-motion')), findsNothing);
    expect(removed, [9, 3]);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('One life, one safe follow-up and one win after the last tail',
      (t) async {
    final c = firstBoard();
    int lives = 3, wins = 0;
    final removed = <int>[];
    await t.pumpWidget(MaterialApp(
      home: ShapeBoard(
        controller: c,
        showControls: false,
        onBlocked: (_) => lives--,
        onRemoved: removed.add,
        onCleared: () => wins++,
      ),
    ));
    await t.pumpAndSettle();
    await t.tapAt(spot(t, c, 2));
    await t.pump();
    await t.pump(const Duration(milliseconds: 35));
    await t.tapAt(spot(t, c, 2));
    await t.tapAt(spot(t, c, 9));
    expect(lives, 3);
    expect(c.remaining, 10);
    await t.pumpAndSettle();
    expect(lives, 2);
    expect(c.isRed(2), isTrue);
    expect(removed, [9]);
    for (final k in [3, 1, 2, 4, 7, 8, 0, 6, 5]) {
      expect(c.isFree(k), isTrue);
      await t.tapAt(spot(t, c, k));
      await t.pump(const Duration(milliseconds: 26));
    }
    expect(wins, 0);
    await t.pumpAndSettle();
    expect(c.cleared, isTrue);
    expect(wins, 1);
    expect(removed, hasLength(10));
    expect(removed.toSet(), hasLength(10));
    expect(lives, 2);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('No queued input after the final heart', (t) async {
    final c = firstBoard();
    bool enabled = true;
    await t.pumpWidget(MaterialApp(
      home: StatefulBuilder(
        builder: (context, change) => ShapeBoard(
          controller: c,
          enabled: enabled,
          showControls: false,
          onBlocked: (_) => change(() => enabled = false),
        ),
      ),
    ));
    await t.pumpAndSettle();
    await t.tapAt(spot(t, c, 2));
    await t.pump();
    await t.tapAt(spot(t, c, 9));
    await t.pumpAndSettle();
    expect(enabled, isFalse);
    expect(c.remaining, 10);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Retry invalidates exits without charging the new round',
      (t) async {
    final c = firstBoard();
    int wins = 0, errors = 0;
    await t.pumpWidget(MaterialApp(
      home: ShapeBoard(
        controller: c,
        showControls: false,
        onBlocked: (_) => errors++,
        onCleared: () => wins++,
      ),
    ));
    await t.pumpAndSettle();
    await t.tapAt(spot(t, c, 9));
    await t.pump(const Duration(milliseconds: 18));
    await t.tapAt(spot(t, c, 3));
    await t.pump(const Duration(milliseconds: 18));
    await t.tapAt(spot(t, c, 2));
    await t.pump(const Duration(milliseconds: 18));
    c.reset();
    await t.pumpAndSettle();
    expect([c.remaining, wins, errors], [10, 0, 0]);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Play has press feedback, cancellation and single navigation',
      (t) async {
    final selected = <ArrowBlitzTab>[];
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(
      home: ArrowBlitzHome(
        modesBuilder: (_, go) => const Text('Mode destination'),
        profileBuilder: (_, go) => const Text('Profile destination'),
        onTabChanged: selected.add,
      ),
    ));
    await t.pumpAndSettle();
    final play = find.byKey(const ValueKey('ab-play'));
    final scale =
        find.descendant(of: play, matching: find.byType(AnimatedScale));
    final press = await t.startGesture(t.getCenter(play));
    await t.pump();
    expect(t.widget<AnimatedScale>(scale.first).scale, lessThan(1.0));
    expect(selected, isEmpty);
    await press.cancel();
    await t.pumpAndSettle();
    expect(selected, isEmpty);
    await t.tap(play);
    expect(selected, [ArrowBlitzTab.mode]);
    await t.pump();
    expect(find.text('Mode destination'), findsOneWidget);
    expect(play, findsNothing);
    await t.pumpAndSettle();
  });
}
