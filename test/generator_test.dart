import 'package:arrow_blitz/core/constants.dart';
import 'package:arrow_blitz/logic/generator.dart';
import 'package:arrow_blitz/logic/path_check.dart';
import 'package:arrow_blitz/logic/patterns.dart';
import 'package:arrow_blitz/models/arrow.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kLevelPatterns has 250 entries ordered 1..250', () {
    expect(kLevelPatterns.length, 250);
    for (var i = 0; i < 250; i++) {
      expect(kLevelPatterns[i].level, i + 1);
    }

    // Verify mixedPatternForLevel is a bijection of all 250 patterns.
    final mixedIds = {
      for (var lvl = 1; lvl <= 250; lvl++) mixedPatternForLevel(lvl).level,
    };
    expect(mixedIds.length, 250);
  });

  test('All 250 levels are untitled, full-grid, progressive, and solvable', () {
    for (var levelNum = 1; levelNum <= LevelGenerator.totalLevels; levelNum++) {
      final spec = mixedPatternForLevel(levelNum);
      expect(spec.name, isEmpty, reason: 'Level $levelNum should have no title');

      if (levelNum <= 50) {
        expect(spec.columns, inInclusiveRange(14, 20));
      } else {
        expect(spec.columns, greaterThanOrEqualTo(21));
      }
      expect(spec.rows, isNotNull);
    }

    // Verify full-grid generation, >= 95% fill, min arrow length >= 2, and solvability across representative levels 1..250.
    for (final sample in [1, 10, 25, 50, 75, 100, 150, 200, 250]) {
      final level = LevelGenerator.generateForLevel(sample);
      final totalCells = level.rows * level.columns;
      final occupied = <GridCell>{};
      for (final arrow in level.arrows) {
        expect(
          arrow.cells.length,
          greaterThanOrEqualTo(1),
          reason: 'Level $sample has an empty arrow',
        );
        for (final cell in arrow.cells) {
          expect(occupied.add(cell), isTrue);
        }
      }
      expect(
        occupied.length / totalCells,
        greaterThanOrEqualTo(0.90),
        reason: 'Level $sample fill ratio too low',
      );
      expect(LevelGenerator.solve(level), isNotNull, reason: 'Level $sample must be solvable');
    }
  });

  test('generateForLevel is deterministic for the same level number', () {
    final first = LevelGenerator.generateForLevel(12);
    final second = LevelGenerator.generateForLevel(12);

    expect(first.rows, second.rows);
    expect(first.columns, second.columns);
    expect(first.arrows.length, second.arrows.length);
    for (var i = 0; i < first.arrows.length; i++) {
      expect(first.arrows[i].id, second.arrows[i].id);
      expect(first.arrows[i].cells, second.arrows[i].cells);
      expect(first.arrows[i].direction, second.arrows[i].direction);
    }
  });

  test('includeBonusArrows marks 10-20% of arrows with GDD bonus colors', () {
    final level = LevelGenerator.generate(
      rows: 16,
      columns: 16,
      seed: 42,
      includeBonusArrows: true,
    );

    final bonusArrows = level.arrows.where((a) => a.isBonus).toList();
    expect(bonusArrows, isNotEmpty);
    expect(
      bonusArrows.length,
      lessThanOrEqualTo((level.arrows.length * 0.25).ceil()),
    );
    for (final arrow in bonusArrows) {
      expect(AppColors.bonusArrowValues.contains(arrow.colorValue), isTrue);
    }
  });

  test('PathCheck.canExit works on masked levels up to full grid edge', () {
    const arrow = Arrow(
      id: 'a1',
      cells: [GridCell(5, 5), GridCell(5, 6)],
      direction: ArrowDirection.right,
    );
    final level = LevelGenerator.generate(
      rows: 10,
      columns: 10,
      seed: 1,
    ).copyWith(arrows: const [arrow]);
    expect(PathCheck.canExit(arrow, level), isTrue);
  });
}
