import 'dart:convert';
import 'dart:io';
import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final text = File('assets/levels.json').readAsStringSync();
  final pack = ShapePack.decode(text);
  final old = ShapeSaveMap(ShapePack.previousVersion);
  final current = ShapeSaveMap(ShapePack.version);

  test('Names, difficulty and number boundaries match the campaign', () {
    expect(ShapePack.count, 300);
    expect(pack.level(1).paths.length, 4);
    expect(pack.level(2).paths.length, 6);
    expect(pack.level(3).paths.length, 10);
    expect(pack.level(3).boardScale, greaterThan(pack.level(2).boardScale));
    for (final b in pack.levels) {
      if (b.id >= 4) expect(b.boardScale, 1.0);
      if (b.id <= 7) expect(b.kind, 'Grid');
      if (b.id >= 8 && b.id <= 50) {
        expect(b.kind, isNot('Grid'));
        expect(b.w, greaterThanOrEqualTo(13));
        expect(b.h, greaterThanOrEqualTo(14));
      }
    }
    expect(pack.level(7).difficulty, 'Easy');
    expect(pack.level(8).name, 'Heart');
    expect(pack.level(50).difficulty, 'Easy+');
    expect(pack.level(50).name, 'Castle');
    expect(pack.level(51).name, 'Wolf');
    expect(pack.level(51).difficulty, 'Intermediate');
    expect(pack.level(300).name, 'Sky Mandala');
    expect(pack.level(300).difficulty, 'Extreme');
    expect(ShapeLevel.fromBoard(
      id: 1, w: 2, h: 2, paths: const [[0, 1], [3, 2]],
    ).boardScale, 1.0);
    expect(() => pack.level(301), throwsRangeError);
    final copy = jsonDecode(text) as Map<String, dynamic>;
    copy['pack'] = ShapePack.previousVersion;
    expect(() => ShapePack.decode(jsonEncode(copy)), throwsFormatException);
    copy['pack'] = ShapePack.version;
    (copy['levels'] as List).removeLast();
    expect(() => ShapePack.decode(jsonEncode(copy)), throwsFormatException);
  });

  test('All 250 IDs shift exactly once, even with overlapping keys', () {
    final before = {for (var i = 1; i <= 250; i++) i: 'result-$i'};
    final after = old.byLevel(before);
    expect(after, hasLength(250));
    for (int i = 1; i <= 250; i++) {
      expect(after[i + 50], before[i]);
      expect(pack.level(i + 50).previousId, i);
      expect(current.level(i + 50), i + 50);
    }
    expect(before[51], 'result-51');
    expect(after[51], 'result-1');
    expect(after[101], 'result-51');
    expect(current.byLevel(after), after);
    expect(old.level(20), 70);
    expect(current.level(1), 1);
    expect(old.ids([1, 3, 250]), {51, 53, 300});
    expect(old.unlocked([1, 3]), {for (int i = 1; i <= 51; i++) i, 53});
    expect(current.unlocked([1]), {1});
    expect(() => old.level(0), throwsRangeError);
    expect(() => old.level(251), throwsRangeError);
    expect(() => ShapeSaveMap('sky-rapid-1'), throwsFormatException);
  });

  test('Reject old histories even when indexes coincidentally fit', () {
    for (final v in {ShapePack.previousVersion, ...ShapePack.previous300}) {
      final map = ShapeSaveMap(v);
      for (final n in [1, 50, 51, 250]) {
        expect(map.snapshot(pack, {
          'pack': v, 'level': n, 'removed': <int>[],
        }), isNull);
      }
    }
    final model = ShapeController(pack.level(51));
    model.tryArrow(model.moves.first);
    final saved = model.snapshot();
    expect(current.snapshot(pack, saved), saved);
    model.dispose();
  });
}
