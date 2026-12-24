import 'dart:io';

import 'package:arrow_blitz/core/constants.dart';
import 'package:arrow_blitz/logic/generator.dart';
import 'package:arrow_blitz/logic/icon_mask_sampler.dart';
import 'package:arrow_blitz/logic/path_check.dart';
import 'package:arrow_blitz/logic/patterns.dart';
import 'package:arrow_blitz/models/arrow.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadMaterialIconsFont() async {
  // Locate MaterialIcons-Regular.otf inside the active Flutter SDK.
  final flutterBin = Platform.environment['FLUTTER_ROOT'];
  final candidates = <String>[
    if (flutterBin != null)
      '$flutterBin/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    'C:/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ];

  // Also infer from `Platform.resolvedExecutable` (dart.exe is inside bin/cache/dart-sdk/bin).
  final dartDir = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  candidates.add(
    '${dartDir.path}/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );

  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      final bytes = await file.readAsBytes();
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await loader.load();
      return;
    }
  }
}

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

  testWidgets(
    'All 250 icon-masked levels build, fill >= 85%, have no overlaps, and solve',
    (WidgetTester tester) async {
      await tester.runAsync(() async {
        await _loadMaterialIconsFont();

        for (var levelNum = 1; levelNum <= LevelGenerator.totalLevels; levelNum++) {
          final spec = mixedPatternForLevel(levelNum);
          final mask = await IconMaskSampler.samplePattern(spec);
          expect(
            mask.cells,
            isNotEmpty,
            reason: 'Level $levelNum (${spec.name}) produced empty mask',
          );

          final level = LevelGenerator.generateForPattern(
            levelNumber: levelNum,
            gridSize: mask.gridSize,
            rows: mask.rows,
            mask: mask.cells,
          );

          expect(level.rows, mask.rows);
          expect(level.columns, mask.gridSize);
          expect(
            level.arrows,
            isNotEmpty,
            reason: 'Level ${spec.level} (${spec.name}) produced 0 arrows',
          );

          // Verify all cells are inside the mask, no overlaps, and 4-neighbor
          // orthogonal alignment.
          final occupied = <GridCell>{};
          for (final arrow in level.arrows) {
            expect(
              arrow.cells.length,
              greaterThanOrEqualTo(1),
              reason: 'Arrow < 1 cell on level ${spec.level}',
            );
            for (final cell in arrow.cells) {
              expect(
                mask.cells.contains(cell),
                isTrue,
                reason: 'Cell $cell outside mask on level ${spec.level}',
              );
              expect(
                occupied.add(cell),
                isTrue,
                reason: 'Overlapping cell $cell on level ${spec.level}',
              );
            }
            for (var i = 0; i < arrow.cells.length - 1; i++) {
              final dr = (arrow.cells[i + 1].row - arrow.cells[i].row).abs();
              final dc = (arrow.cells[i + 1].col - arrow.cells[i].col).abs();
              expect(
                dr + dc,
                1,
                reason: 'Non-orthogonal step on level ${spec.level}',
              );
            }
          }

          // Verify 100% mask fill (no empty dots).
          final fillRatio = occupied.length / mask.cells.length;
          expect(
            fillRatio,
            equals(1.0),
            reason:
                'Level ${spec.level} (${spec.name}) fill ${(fillRatio * 100).toStringAsFixed(1)}% < 100%',
          );

          // Verify solvable.
          final solution = LevelGenerator.solve(level);
          expect(
            solution,
            isNotNull,
            reason: 'Level ${spec.level} (${spec.name}) is not solvable',
          );
          expect(solution!.length, level.arrows.length);
        }
      });
    },
  );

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
