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
    0xFFFF8A00,
    0xFF8B5CF6,
    0xFF10B981,
  ];

  /// Generates a deterministic level for [levelNumber] (1..250) using [mask]
  /// and [gridSize] (rows = columns = gridSize).
  static Level generateForPattern({
    required int levelNumber,
    required int gridSize,
    required Set<GridCell> mask,
  }) {
    final safeLevel = levelNumber.clamp(1, totalLevels);
    final maxLen = (gridSize <= 5 ? gridSize + 1 : 8 + ((safeLevel - 1) ~/ 25))
        .clamp(3, 18);

    return generate(
      rows: gridSize,
      columns: gridSize,
      seed: safeLevel,
      minArrowLength: 2,
      maxArrowLength: maxLen,
      includeBonusArrows: false,
      playableCells: mask,
    );
  }

  /// Synchronous deterministic level generator (used when no async icon mask
  /// has been sampled yet, e.g. initial placeholder or unit tests).
  static Level generateForLevel(int levelNumber) {
    final safeLevel = levelNumber.clamp(1, totalLevels);
    final gridSize = gridSizeForLevel(safeLevel);
    return generate(
      rows: gridSize,
      columns: gridSize,
      seed: safeLevel,
      minArrowLength: 2,
      maxArrowLength: gridSize <= 5 ? gridSize + 1 : 14,
      includeBonusArrows: false,
    );
  }

  /// Progressive grid size: starts at 3x3 (Level 1), 4x4 (Level 2), etc.
  static int gridSizeForLevel(int levelNumber) {
    final s = levelNumber.clamp(1, totalLevels);
    if (s <= 8) return s + 2; // 1->3, 2->4, 3->5, ..., 8->10
    if (s <= 10) return 12 + (s - 9) * 2; // 9->12, 10->14
    if (s <= 50) return 16;
    if (s <= 110) return 20;
    if (s <= 180) return 26;
    return 32;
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
    int maxArrowLength = 16,
    bool includeBonusArrows = false,
    Set<GridCell>? playableCells,
  }) {
    // Build several candidates and keep the one with the best look: full
    // coverage, long arrows and very few tiny 2-3 cell pieces.
    late Level best;
    var bestScore = double.negativeInfinity;
    for (var attempt = 0; attempt < 8; attempt++) {
      final candidate = _generateOnce(
        rows: rows,
        columns: columns,
        seed: seed + attempt * 1009,
        minArrowLength: minArrowLength,
        maxArrowLength: maxArrowLength,
        playableCells: playableCells,
      );
      final score = _score(candidate, playableCells?.length ?? rows * columns);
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

  static double _score(Level level, int totalCells) {
    if (level.arrows.isEmpty || totalCells == 0) return -1;
    var used = 0;
    var short = 0;
    for (final a in level.arrows) {
      used += a.cells.length;
      if (a.cells.length <= 3) short++;
    }
    final average = used / level.arrows.length;
    return 3 * used / totalCells - short / level.arrows.length + average / 20;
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

    // Long arrows first, shorter ones only to fill what is left.
    for (final passMin in [7, 5, 3, minArrowLength]) {
      // Interior first, so that outer arrows can still find a clear exit.
      final depth = {
        for (final c in allCells)
          c: _edgeDistance(c, rows, columns) + rng.nextDouble() * 4,
      };
      final heads = allCells.where(free).toList()
        ..sort((a, b) => depth[b]!.compareTo(depth[a]!));

      for (final head in heads) {
        if (!free(head)) continue;
        final directions = List<ArrowDirection>.from(ArrowDirection.values)
          ..shuffle(rng);
        for (final dir in directions) {
          final ray = _computeExitRay(head, dir, rows, columns).toSet();
          if (ray.any(occupied.contains)) continue;

          final target = math.max(
              passMin, passMin + rng.nextInt(math.max(1, maxArrowLength - passMin + 1)));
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
              // Hug walls and neighbours (parallel lanes) and avoid zigzags.
              final turn = d == travel ? 0.0 : (run < 2 ? 2.5 : 0.9);
              final cost = room + turn + rng.nextDouble() * 0.8;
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

    // Fill leftover gaps by lengthening tails, keeping the board solvable.
    var changed = true;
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

    // If any single cells still remain, fill them with 1-cell arrows if solvable.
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
        final ray = _computeExitRay(
            arrow.head, arrow.direction, level.rows, level.columns);
        if (ray.any(occupied.contains)) {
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
