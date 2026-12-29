import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final pack = ShapePack.decode(File('assets/levels.json').readAsStringSync());
  final solutions =
      jsonDecode(File('dev/solutions.json').readAsStringSync()) as List;

  test('Replays the offline solution for each of the 300 levels', () {
    expect(pack.levels.length, 300);
    expect(() => pack.level(0), throwsRangeError);
    expect(() => pack.level(301), throwsRangeError);
    int total = 0;
    for (final level in pack.levels) {
      final c = ShapeController(level);
      final start = c.moves.length;
      expect(level.guide, solutions[level.id - 1]);
      if (level.id < 3) {
        expect(start, level.paths.length);
      } else {
        if (level.id == 3) {
          expect(start, 6);
        } else if (level.id <= 50) {
          expect(start, inInclusiveRange(7, 8));
        } else {
          expect(start, inInclusiveRange(1, 5));
        }
        final blocked = Iterable<int>.generate(level.paths.length)
            .firstWhere((i) => !c.isFree(i));
        final count = c.remaining;
        expect(c.tryArrow(blocked), ShapeMove.blocked);
        expect(c.remaining, count);
      }
      for (final int k in solutions[level.id - 1]) {
        final last = c.remaining == 1;
        expect(c.tryArrow(k), last ? ShapeMove.cleared : ShapeMove.removed);
        expect(c.tryArrow(k), ShapeMove.ignored);
        total++;
      }
      expect(c.cleared, true);
      expect(c.requestHint(), false);
      c.dispose();
    }
    expect(total, 29651);
  });

  test('Different legal move orders also finish. No stuck boards.', () {
    final random = Random(782);
    for (final l in pack.levels) {
      final c = ShapeController(l);
      while (!c.cleared) {
        if (c.hint == null) expect(c.requestHint(), isTrue);
        expect(c.isFree(c.hint!), isTrue);
        final legal = c.moves.toList();
        if (legal.isEmpty) fail('No free move on level ${l.id}');
        c.tryArrow(legal[random.nextInt(legal.length)]);
      }
      c.dispose();
    }
  });

  test('Ray uses x and y bounds, looks past holes and never wraps between rows',
      () {
    int across = 0, sideways = 0;
    for (final l in pack.levels) {
      final c = ShapeController(l);
      for (int i = 0; i < l.paths.length; i++) {
        final a = l.paths[i];
        final head = a.last, prev = a[a.length - 2];
        final dx = head % l.w - prev % l.w, dy = head ~/ l.w - prev ~/ l.w;
        int? expected;
        bool hole = false;
        for (int j = 1; j <= max(l.h, l.w); j++) {
          final x = head % l.w + dx * j, y = head ~/ l.w + dy * j;
          if (x < 0 || x >= l.w || y < 0 || y >= l.h) {
            if (dx != 0 && j == 1) sideways++;
            break;
          }
          expected = c.ownerAt(x, y);
          if (expected != null) {
            if (hole) across++;
            break;
          }
          hole = true;
        }
        expect(c.firstBlocker(i), expected);
      }
      c.dispose();
    }
    expect(across, greaterThan(0));
    expect(sideways, greaterThan(0));
  });

  test('Hint, reset and transactional restore', () {
    final c = ShapeController(pack.level(300));
    expect(c.requestHint(), true);
    expect(c.requestHint(), false);
    c.tryArrow(c.hint!);
    final saved = c.snapshot();
    expect(c.hint, isNull);
    expect(c.remaining, c.level.paths.length - 1);
    c.reset();
    expect(c.remaining, c.level.paths.length);
    expect(c.restore(saved), true);
    expect(c.remaining, c.level.paths.length - 1);
    expect(c.restore({...saved, 'level': 2}), false);
    expect(c.restore({...saved, 'pack': 'old'}), false);
    expect(
        c.restore({
          ...saved,
          'removed': [9999]
        }),
        false);
    expect(c.remaining, c.level.paths.length - 1);
    c.dispose();
  });
}
