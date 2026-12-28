import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:arrowblitz_ui/arrowblitz_ui.dart';
import 'package:shape_playground/main.dart';

void main() {
  const key = ValueKey('shape-grid');
  Offset hit(WidgetTester t, ShapeLevel l, int p) {
    final area = t.getRect(find.byKey(key));
    final cell = math.min(area.width / (l.w + .9), area.height / (l.h + .9));
    return area.center +
        Offset(
            (p % l.w + .5 - l.w / 2) * cell, (p ~/ l.w + .5 - l.h / 2) * cell);
  }

  Future<void> settle(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 720));
    await t.pump();
  }

  testWidgets('Reads package assets, tests blocked paths, zoom and a full win',
      (t) async {
    final pack = (await t.runAsync(ShapePack.load))!;
    final l = pack.level(1), c = ShapeController(l);
    int errors = 0, removed = 0, win = 0;
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ShapeBoard(
                controller: c,
                onBlocked: (_) => errors++,
                onRemoved: (_) => removed++,
                onCleared: () => win++))));
    await settle(t);
    await t.tapAt(t.getTopLeft(find.byKey(key)) + const Offset(1, 1));
    await settle(t);
    expect(errors, 0);
    final bad =
        Iterable<int>.generate(l.paths.length).firstWhere((i) => !c.isFree(i));
    await t.tapAt(hit(t, l, l.paths[bad].last));
    await settle(t);
    expect(errors, 1);
    expect(c.remaining, l.paths.length);
    final view = t
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!;
    await t.tap(find.byTooltip('Zoom in'));
    await t.pump();
    expect(view.value.getMaxScaleOnAxis(), greaterThan(1));
    c.requestHint();
    await t.pump();
    expect(view.value.getMaxScaleOnAxis(), 1);
    for (int i = 0; i < l.paths.length; i++) {
      final k = c.moves.first;
      await t.tapAt(hit(t, l, l.paths[k].first));
      await settle(t);
      expect(c.active(k), false);
    }
    expect(win, 1);
    expect(removed, l.paths.length);
    expect(errors, 1);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('Existing Sky UI and all 300 levels fit a narrow viewport',
      (t) async {
    final pack = (await t.runAsync(ShapePack.load))!;
    await t.binding.setSurfaceSize(const Size(340, 660));
    addTearDown(() => t.binding.setSurfaceSize(null));
    for (final id in [1, 20, 21, 30, 31, 49, 50, 51, 104, 207, 250, 251, 299, 300]) {
      await t.pumpWidget(MaterialApp(
          home: Playground(key: ValueKey(id), pack: pack, start: id)));
      await settle(t);
      expect(find.byType(ArrowBlitzGame), findsOneWidget);
      expect(find.text(pack.level(id).name), findsOneWidget);
      expect(t.widget<ArrowBlitzGame>(find.byType(ArrowBlitzGame)).difficulty,
          pack.level(id).difficulty);
      expect(t.takeException(), isNull);
    }
    final c = t.widget<ShapeBoard>(find.byType(ShapeBoard)).controller;
    await t.tap(find.byKey(const ValueKey('ab-hint')));
    await settle(t);
    expect(c.hint, isNotNull);
    await t.tapAt(hit(t, c.level, c.level.paths[c.hint!].last));
    await settle(t);
    expect(c.remaining, 231);
    expect(t.widget<ArrowBlitzGame>(find.byType(ArrowBlitzGame)).arrows, 231);
    await t.pumpWidget(const SizedBox());
    for (final level in pack.levels) {
      final ctrl = ShapeController(level);
      await t.pumpWidget(
          MaterialApp(home: Scaffold(body: ShapeBoard(controller: ctrl))));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      ctrl.dispose();
    }
  });

  testWidgets('Crosses each new boundary and stops at the last board', (t) async {
    final pack = (await t.runAsync(ShapePack.load))!;
    for (final id in [20, 30, 50, 250, 299, 300]) {
      await t.pumpWidget(MaterialApp(
          home: Playground(key: ValueKey(id), pack: pack, start: id)));
      await settle(t);
      final c = t.widget<ShapeBoard>(find.byType(ShapeBoard)).controller;
      while (!c.cleared) {
        c.tryArrow(c.moves.first);
      }
      await settle(t);
      expect(find.text('Level $id cleared!'), findsOneWidget);
      if (id == 300) {
        expect(find.text('Next level'), findsNothing);
        expect(find.text('Back to Level 1'), findsOneWidget);
      } else {
        await t.tap(find.text('Next level'));
        await settle(t);
        final next = t.widget<ShapeBoard>(find.byType(ShapeBoard)).controller;
        expect(next.level.id, id + 1);
        expect(next.remaining, pack.level(id + 1).paths.length);
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
  });
}
