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
    expect(pack.level(1).name, 'First Steps');
    expect(pack.level(1).paths.length, 10);
    expect(pack.level(20).difficulty, 'Easy');
    expect(pack.level(21).difficulty, 'Normal');
    expect(pack.level(30).difficulty, 'Normal');
    expect(pack.level(31).difficulty, 'Intermediate');
    expect(pack.level(50).difficulty, 'Intermediate');
    expect(pack.level(50).name, 'Sky Summit');
    expect(pack.level(50).paths.length, 87);
    expect(pack.level(50).previousId, isNull);
    expect(pack.level(51).name, 'Fox');
    expect(pack.level(51).difficulty, 'Expert');
    expect(pack.level(51).paths.length, 101);
    expect(pack.level(250).name, 'Six Moons');
    expect(pack.level(251).name, 'Spider');
    expect(pack.level(300).name, 'Sky Mandala');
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

  test('Resume each previous board. Ignore foreign or invalid histories', () {
    for (int id = 1; id <= 250; id++) {
      final model = ShapeController(pack.level(id + 50));
      final move = model.moves.first;
      final legacy = <String, dynamic>{
        'level': id,
        'pack': ShapePack.previousVersion,
        'removed': [move],
        'lives': 2,
      };
      final migrated = old.snapshot(pack, legacy)!;
      expect(migrated['level'], id + 50);
      expect(migrated['lives'], 2);
      expect(migrated['pack'], ShapePack.version);
      expect(legacy['level'], id);
      expect(current.snapshot(pack, migrated), migrated);
      expect(old.snapshot(pack, migrated), isNull);
      expect(model.restore(legacy), isFalse);
      expect(model.restore(migrated), isTrue);
      expect(model.active(move), isFalse);
      model.dispose();
    }
    final bad = <String, dynamic>{
      'pack': ShapePack.previousVersion,
      'level': 1,
      'removed': [9999],
    };
    expect(old.snapshot(pack, bad), isNull);
    expect(old.snapshot(pack, {...bad, 'level': 251}), isNull);
    expect(old.snapshot(pack, {...bad, 'pack': 'sky-rapid-1'}), isNull);
    expect(old.snapshot(pack, {...bad, 'removed': ['1']}), isNull);
  });
}
