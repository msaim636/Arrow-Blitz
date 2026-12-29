import 'dart:io';
import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter_test/flutter_test.dart';

// Fixed collision geometry, independent of the live campaign's first level.
ShapeLevel collisionFixture() => ShapeLevel.fromBoard(
  id: 1,
  w: 6,
  h: 6,
  kind: 'fixture',
  paths: const [
    [27, 33, 32, 31],
    [18, 12, 6, 0],
    [11, 10, 9],
    [19, 13, 7, 1],
    [5, 4, 3],
    [35, 34, 28],
    [29, 23, 22],
    [15, 16, 17],
    [26, 25, 24, 30],
    [21, 20, 14, 8, 2],
  ],
);

void main() {
  final pack = ShapePack.decode(File('assets/levels.json').readAsStringSync());

  test('Replay fixed collision geometry, including restoring a red path', () {
    final c = ShapeController(collisionFixture());
    addTearDown(c.dispose);
    expect(c.contact(2)!.steps, 1);
    expect(c.tryArrow(9), ShapeMove.removed);
    expect(c.tryArrow(3), ShapeMove.removed);
    final hit = c.contact(2)!;
    expect(hit.steps, 3);
    expect(hit.cell, 6);
    expect(hit.owner, 1);
    expect(hit.travel, closeTo(2.5005, 1e-6));
    final at = ShapeMotion.approach(hit.steps).toDouble();
    final end = ShapeMotion.blocked(hit.steps).toDouble();
    expect(ShapeMotion.displacement(hit, 0), 0);
    expect(ShapeMotion.displacement(hit, at), hit.travel);
    expect(ShapeMotion.displacement(hit, at + 64), hit.travel);
    expect(ShapeMotion.displacement(hit, end), 0);
    expect(c.tryArrow(2), ShapeMove.blocked);
    expect(c.isRed(2), isTrue);
    expect(c.remaining, 8);
    final saved = c.snapshot();
    c.reset();
    expect(c.isRed(2), isFalse);
    expect(c.restore(saved), isTrue);
    expect(c.restored, isTrue);
    expect(c.isRed(2), isTrue);
    expect(c.restore({...saved, 'red': [2, 2]}), isFalse);
    expect(c.restore({...saved, 'red': [9]}), isFalse);
    expect(c.remaining, 8);
    expect(c.tryArrow(1), ShapeMove.removed);
    expect(c.isFree(2), isTrue);
    expect(c.isRed(2), isTrue);
    expect(c.tryArrow(2), ShapeMove.removed);
    expect(c.isRed(2), isFalse);
  });

  test('All paths reach their full length and every forward trip is bounded', () {
    int hits = 0;
    for (final b in pack.levels) {
      final c = ShapeController(b);
      for (int k = 0; k < b.paths.length; k++) {
        expect(ShapeMotion.reveal(b, b.paths[k], 0), 0);
        expect(ShapeMotion.reveal(b, b.paths[k], 1), closeTo(1, 1e-8));
        final h = c.contact(k);
        if (h == null) continue;
        hits++;
        expect(h.owner, isNot(k));
        expect(c.ownerAt(h.cell % b.w, h.cell ~/ b.w), h.owner);
        expect(h.travel, greaterThan(0));
        expect(h.travel, lessThan(h.steps));
        final end = ShapeMotion.blocked(h.steps);
        for (int t = 0; t <= end; t += 24) {
          final d = ShapeMotion.displacement(h, t.toDouble());
          if (d < 0 || d > h.travel) fail('Invalid displacement on ${b.id}');
        }
      }
      c.dispose();
    }
    expect(hits, greaterThan(25000));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('Keep all v2 IDs and scores, discard only obsolete path histories', () {
    final map = ShapeSaveMap(ShapePack.earlier300);
    final scores = {for (int i = 1; i <= 300; i++) i: i * 10};
    expect(map.byLevel(scores), scores);
    expect(map.ids(scores.keys), scores.keys.toSet());
    for (final id in [1, 50, 51, 250, 300]) {
      final old = <String, dynamic>{
        'pack': ShapePack.earlier300, 'level': id, 'removed': <int>[], 'lives': 2,
      };
      final migrated = map.snapshot(pack, old);
      expect(migrated, isNull);
    }
  });
}
