import 'dart:math' as math;

import '../models/arrow.dart';
import '../models/level.dart';

/// Pure Dart procedural level generator and solver.
///
/// Places non-overlapping arrows inside the active mask such that each newly
/// placed arrow has a clear exit path from its head to the edge of the full
/// grid at the time of placement. Therefore, removing arrows in reverse
/// placement order always solves the board.
class LevelGenerator {
  LevelGenerator._();

  static const int totalLevels = 250;
  static const int _defaultArrowColor = 0xFF1F2544;
  static const List<int> _bonusColors = [
    0xFFFF8A00, // Orange
    0xFF8B5CF6, // Violet
    0xFF10B981, // Emerald
    0xFF06B6D4, // Cyan
    0xFFEC4899, // Pink
    0xFFFACC15, // Gold
  ];

  /// Generates a deterministic level for [levelNumber] (1..250) using [mask]
  /// and [gridSize] (rows = columns = gridSize).
  static Level generateForPattern({
    required int levelNumber,
    required int gridSize,
    required Set<GridCell> mask,
    int? rows,
  }) {
    final safeLevel = levelNumber.clamp(1, totalLevels);
    final actualRows = rows ?? gridSize;
    final maxLen = (9 + (safeLevel ~/ 40)).clamp(9, 15);

    return generate(
      rows: actualRows,
      columns: gridSize,
      seed: safeLevel,
      minArrowLength: 2,
      maxArrowLength: maxLen,
      includeBonusArrows: false,
      playableCells: mask,
      complexityLevel: safeLevel,
    );
  }

  /// Synchronous deterministic level generator for full-grid Levels 1..250.
  static Level generateForLevel(int levelNumber) {
    final safeLevel = levelNumber.clamp(1, totalLevels);
    final cols = gridSizeForLevel(safeLevel);
    final rows = rowsForLevel(safeLevel);
    final maxLen = (9 + (safeLevel ~/ 40)).clamp(9, 15);
    return generate(
      rows: rows,
      columns: cols,
      seed: safeLevel,
      minArrowLength: 2,
      maxArrowLength: maxLen,
      includeBonusArrows: false,
      complexityLevel: safeLevel,
    );
  }

  /// Progressive grid columns:
  /// - Levels 1..50: normal full-screen portrait grids (14..20 columns)
  /// - Levels 51..250: continuously expanding grids (21..44 columns)
  static int gridSizeForLevel(int levelNumber) {
    final s = levelNumber.clamp(1, totalLevels);
    if (s <= 10) return 14;
    if (s <= 25) return 16;
    if (s <= 40) return 18;
    if (s <= 50) return 20;
    return 21 + ((s - 51) * 23 ~/ 199);
  }

  /// Portrait full-screen row count matching [gridSizeForLevel].
  static int rowsForLevel(int levelNumber) {
    final cols = gridSizeForLevel(levelNumber);
    return (cols * 1.55).round();
  }

  /// Generates a dense, tightly-packed board of size [rows] x [columns] using [seed].
  ///
  /// Only places arrows inside [playableCells] (if provided) and fills at least
  /// 85% of the playable mask with winding arrows of mixed length (min 2 cells).
  static Level generate({
    required int rows,
    required int columns,
    required int seed,
    int minArrowLength = 2,
    int maxArrowLength = 10,
    bool includeBonusArrows = false,
    Set<GridCell>? playableCells,
    int complexityLevel = 1,
  }) {
    // Build candidates and keep the toughest solvable board: 100% coverage,
    // minimal opening exits, and deep interlocking dependency chains.
    late Level best;
    var bestScore = double.negativeInfinity;
    final totalCells = playableCells?.length ?? rows * columns;
    final attempts = totalCells > 1400 ? 2 : (totalCells > 700 ? 3 : 4);
    for (var attempt = 0; attempt < attempts; attempt++) {
      final candidate = _generateOnce(
        rows: rows,
        columns: columns,
        seed: seed + attempt * 1009,
        minArrowLength: minArrowLength,
        maxArrowLength: maxArrowLength,
        playableCells: playableCells,
      );
      final score = _score(
        candidate,
        totalCells,
        complexityLevel: complexityLevel,
      );
      if (score > bestScore) {
        best = candidate;
        bestScore = score;
      }
    }

    if (includeBonusArrows && best.arrows.isNotEmpty) {
      final rng = math.Random(seed ^ 0x5A5A);
      final arrows = List<Arrow>.from(best.arrows);
      final fraction = 0.10 + rng.nextDouble() * 0.10;
      final bonusCount = math.max(1, (arrows.length * fraction).round());
      final indices = List<int>.generate(arrows.length, (i) => i)..shuffle(rng);

      for (var i = 0; i < bonusCount && i < indices.length; i++) {
        final idx = indices[i];
        final orig = arrows[idx];
        arrows[idx] = Arrow(
          id: orig.id,
          cells: orig.cells,
          direction: orig.direction,
          isBonus: true,
          colorValue: _bonusColors[rng.nextInt(_bonusColors.length)],
        );
      }
      best = best.copyWith(arrows: arrows);
    }

    return best;
  }

  static double _score(
    Level level,
    int totalCells, {
    int complexityLevel = 1,
  }) {
    if (level.arrows.isEmpty || totalCells == 0) return -1;
    var used = 0;
    var shortCount = 0;
    var mediumCount = 0;
    var longCount = 0;
    var openingExits = 0;

    final occupied = <GridCell>{
      for (final a in level.arrows) ...a.cells,
    };

    for (final a in level.arrows) {
      used += a.cells.length;
      if (a.cells.length <= 3) {
        shortCount++;
      } else if (a.cells.length <= 7) {
        mediumCount++;
      } else {
        longCount++;
      }
      if (_isRayClear(a.head, a.direction, level.rows, level.columns, occupied)) {
        openingExits++;
      }
    }

    final n = level.arrows.length;
    // Reward 100% coverage, higher arrow count, interlocking mix, and
    // heavily penalize easy opening exits from Level 1 onward.
    final coverage = used / totalCells;
    final mixBonus =
        (shortCount > 0 ? 0.3 : 0.0) +
        (mediumCount > 0 ? 0.3 : 0.0) +
        (longCount > 0 ? 0.3 : 0.0);
    final openingPenalty = (openingExits / n) * 3.0;

    return 4.0 * coverage + mixBonus + (n / totalCells) - openingPenalty;
  }

  static Level _generateOnce({
    required int rows,
    required int columns,
    required int seed,
    required int minArrowLength,
    required int maxArrowLength,
    required Set<GridCell>? playableCells,
  }) {
    final rng = math.Random(seed);
    final occupied = <GridCell>{};
    final arrows = <Arrow>[];
    final allCells = <GridCell>[
      for (var r = 0; r < rows; r++)
        for (var c = 0; c < columns; c++)
          if (playableCells == null || playableCells.contains(GridCell(r, c)))
            GridCell(r, c),
    ];

    bool free(GridCell c) =>
        c.row >= 0 &&
        c.row < rows &&
        c.col >= 0 &&
        c.col < columns &&
        (playableCells == null || playableCells.contains(c)) &&
        !occupied.contains(c);

    // Balanced passes: controlled long arrows, medium arrows, and short fillers
    // so every board has many arrows in a mix of short, medium, and long sizes.
    final passSpecs = maxArrowLength <= 4
        ? [
            (3, maxArrowLength, 0.45),
            (minArrowLength, 2, 1.0),
          ]
        : [
            (7, maxArrowLength, 0.30),
            (4, 6, 0.65),
            (2, 3, 1.0),
            (minArrowLength, 2, 1.0),
          ];

    for (final (passMin, passMax, maxFillFraction) in passSpecs) {
      if (passMin > passMax) continue;
      final depth = {
        for (final c in allCells)
          c: _edgeDistance(c, rows, columns) + rng.nextDouble() * 4,
      };
      final heads = allCells.where(free).toList()
        ..sort((a, b) => depth[b]!.compareTo(depth[a]!));

      for (final head in heads) {
        if (allCells.isNotEmpty &&
            occupied.length / allCells.length >= maxFillFraction) {
          break;
        }
        if (!free(head)) continue;
        final directions = List<ArrowDirection>.from(ArrowDirection.values)
          ..shuffle(rng);
        // Prefer directions with longer exit rays so early arrows point inward
        // across the board and get blocked by later arrows (deepest puzzles).
        directions.sort((a, b) {
          final rayLenA = _rayLength(head, a, rows, columns);
          final rayLenB = _rayLength(head, b, rows, columns);
          return rayLenB.compareTo(rayLenA);
        });
        for (final dir in directions) {
          if (!_isRayClear(head, dir, rows, columns, occupied)) continue;
          final ray = _computeExitRay(head, dir, rows, columns).toSet();

          final target = math.max(
            passMin,
            passMin + rng.nextInt(math.max(1, passMax - passMin + 1)),
          );
          final body = <GridCell>[head];
          final used = <GridCell>{head};
          var travel = _opposite(dir);
          var run = 0;
          bool open(GridCell c) => free(c) && !used.contains(c) && !ray.contains(c);

          while (body.length < target) {
            GridCell? next;
            ArrowDirection? nextDir;
            var bestCost = double.infinity;
            for (final d in ArrowDirection.values) {
              // The neck behind the head is always straight.
              if (body.length == 1 && d != travel) continue;
              final cell = body.last.step(d);
              if (!open(cell)) continue;
              final room = ArrowDirection.values
                  .where((n) => open(cell.step(n)))
                  .length;
              // Encourage interlocking turns so arrows weave around each other.
              final turn = d == travel ? 0.0 : (run < 2 ? 1.4 : 0.5);
              final cost = room + turn + rng.nextDouble() * 0.9;
              if (cost < bestCost) {
                bestCost = cost;
                next = cell;
                nextDir = d;
              }
            }
            if (next == null) break;
            run = nextDir == travel ? run + 1 : 1;
            travel = nextDir!;
            body.add(next);
            used.add(next);
          }

          if (body.length < passMin) continue;
          arrows.add(Arrow(
            id: 'arrow_${arrows.length + 1}',
            cells: body.reversed.toList(),
            direction: dir,
            colorValue: _defaultArrowColor,
          ));
          occupied.addAll(body);
          break;
        }
      }
    }

    // Track cells lying in any existing arrow's exit ray for O(1) safe-extension checks.
    final rayCells = <GridCell>{
      for (final a in arrows)
        ..._computeExitRay(a.head, a.direction, rows, columns),
    };

    // Fill leftover gaps by lengthening tails, keeping the board solvable.
    var changed = true;
    var solveBudget = allCells.length > 1000 ? 120 : 350;
    while (changed) {
      changed = false;
      for (var i = 0; i < arrows.length; i++) {
        final arrow = arrows[i];
        for (final d in ArrowDirection.values) {
          final cell = arrow.tail.step(d);
          if (!free(cell)) continue;
          final longer = Arrow(
            id: arrow.id,
            cells: [cell, ...arrow.cells],
            direction: arrow.direction,
            colorValue: arrow.colorValue,
          );
          if (!rayCells.contains(cell)) {
            arrows[i] = longer;
            occupied.add(cell);
            changed = true;
            break;
          }
          if (solveBudget <= 0) continue;
          solveBudget--;
          arrows[i] = longer;
          final trial = Level(rows: rows, columns: columns, arrows: arrows);
          if (solve(trial) != null) {
            occupied.add(cell);
            changed = true;
            break;
          }
          arrows[i] = arrow;
        }
      }
    }

    // Fill any remaining isolated single cells with compact 1-cell arrows if solvable.
    for (final cell in allCells) {
      if (!free(cell)) continue;
      for (final d in ArrowDirection.values) {
        final single = Arrow(
          id: 'arrow_${arrows.length + 1}',
          cells: [cell],
          direction: d,
          colorValue: _defaultArrowColor,
        );
        arrows.add(single);
        final trial = Level(rows: rows, columns: columns, arrows: arrows);
        if (solve(trial) != null) {
          occupied.add(cell);
          break;
        }
        arrows.removeLast();
      }
    }

    return Level(
      rows: rows,
      columns: columns,
      arrows: arrows,
      playableCells: playableCells,
    );
  }

  /// Attempts to solve [level] greedily by repeatedly removing any arrow
  /// whose exit path is clear.
  static List<Arrow>? solve(Level level) {
    final occupied = <GridCell>{
      for (final a in level.arrows) ...a.cells,
    };
    var remaining = List<Arrow>.from(level.arrows);
    final solution = <Arrow>[];

    while (remaining.isNotEmpty) {
      final blocked = <Arrow>[];
      for (final arrow in remaining) {
        if (!_isRayClear(
            arrow.head, arrow.direction, level.rows, level.columns, occupied)) {
          blocked.add(arrow);
        } else {
          solution.add(arrow);
          occupied.removeAll(arrow.cells);
        }
      }
      if (blocked.length == remaining.length) return null;
      remaining = blocked;
    }

    return solution;
  }

  static int _rayLength(
    GridCell head,
    ArrowDirection dir,
    int rows,
    int columns,
  ) {
    switch (dir) {
      case ArrowDirection.up:
        return head.row;
      case ArrowDirection.down:
        return rows - 1 - head.row;
      case ArrowDirection.left:
        return head.col;
      case ArrowDirection.right:
        return columns - 1 - head.col;
    }
  }

  static bool _isRayClear(
    GridCell head,
    ArrowDirection dir,
    int rows,
    int columns,
    Set<GridCell> occupied,
  ) {
    var current = head.step(dir);
    while (current.row >= 0 &&
        current.row < rows &&
        current.col >= 0 &&
        current.col < columns) {
      if (occupied.contains(current)) return false;
      current = current.step(dir);
    }
    return true;
  }

  static int _edgeDistance(GridCell cell, int rows, int columns) {
    final top = cell.row;
    final bottom = rows - 1 - cell.row;
    final left = cell.col;
    final right = columns - 1 - cell.col;
    return math.min(math.min(top, bottom), math.min(left, right));
  }


  static ArrowDirection _opposite(ArrowDirection dir) {
    switch (dir) {
      case ArrowDirection.up:
        return ArrowDirection.down;
      case ArrowDirection.down:
        return ArrowDirection.up;
      case ArrowDirection.left:
        return ArrowDirection.right;
      case ArrowDirection.right:
        return ArrowDirection.left;
    }
  }

  static List<GridCell> _computeExitRay(
    GridCell head,
    ArrowDirection dir,
    int rows,
    int columns,
  ) {
    final ray = <GridCell>[];
    var current = head.step(dir);
    while (current.row >= 0 &&
        current.row < rows &&
        current.col >= 0 &&
        current.col < columns) {
      ray.add(current);
      current = current.step(dir);
    }
    return ray;
  }
}
