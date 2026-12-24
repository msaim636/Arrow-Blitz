import 'dart:math' as math;

import '../models/arrow.dart';
import '../models/level.dart';

/// Pure Dart path-checking and tap hit-testing helpers.
class PathCheck {
  PathCheck._();

  /// Returns `true` if every cell from [arrow.head] to the board edge
  /// in [arrow.direction] is empty.
  ///
  /// Any occupied cell (including [arrow]'s own body) blocks the exit.
  static bool canExit(Arrow arrow, Level level) {
    final occupied = <GridCell>{
      for (final a in level.arrows) ...a.cells,
    };

    var current = arrow.head.step(arrow.direction);
    while (level.inBounds(current)) {
      if (occupied.contains(current)) {
        return false;
      }
      current = current.step(arrow.direction);
    }
    return true;
  }

  /// Finds the arrow whose polyline is closest to `(gridX, gridY)` in grid-cell
  /// coordinates (where cell `(row, col)` has center `(col + 0.5, row + 0.5)`).
  ///
  /// Returns `null` if no arrow is within [maxDistance], or if the two closest
  /// arrows are equidistant within [equidistantEpsilon].
  static Arrow? findNearestArrow(
    double gridX,
    double gridY,
    List<Arrow> arrows, {
    double maxDistance = 0.6,
    double equidistantEpsilon = 1e-4,
  }) {
    if (arrows.isEmpty) return null;

    Arrow? bestArrow;
    var bestDist = double.infinity;
    var secondBestDist = double.infinity;

    for (final arrow in arrows) {
      final d = _distanceToArrow(gridX, gridY, arrow);
      if (d < bestDist) {
        secondBestDist = bestDist;
        bestDist = d;
        bestArrow = arrow;
      } else if (d < secondBestDist) {
        secondBestDist = d;
      }
    }

    if (bestArrow == null || bestDist > maxDistance) {
      return null;
    }

    if ((secondBestDist - bestDist).abs() <= equidistantEpsilon) {
      return null;
    }

    return bestArrow;
  }

  static double _distanceToArrow(double px, double py, Arrow arrow) {
    final cells = arrow.cells;
    if (cells.length == 1) {
      final cx = cells.first.col + 0.5;
      final cy = cells.first.row + 0.5;
      return _hypot(px - cx, py - cy);
    }

    var minDist = double.infinity;
    for (var i = 0; i < cells.length - 1; i++) {
      final ax = cells[i].col + 0.5;
      final ay = cells[i].row + 0.5;
      final bx = cells[i + 1].col + 0.5;
      final by = cells[i + 1].row + 0.5;
      final d = _pointToSegmentDistance(px, py, ax, ay, bx, by);
      if (d < minDist) {
        minDist = d;
      }
    }
    return minDist;
  }

  static double _pointToSegmentDistance(
    double px,
    double py,
    double ax,
    double ay,
    double bx,
    double by,
  ) {
    final dx = bx - ax;
    final dy = by - ay;
    final lenSq = dx * dx + dy * dy;
    if (lenSq == 0) {
      return _hypot(px - ax, py - ay);
    }
    final t = (((px - ax) * dx + (py - ay) * dy) / lenSq).clamp(0.0, 1.0);
    final projX = ax + t * dx;
    final projY = ay + t * dy;
    return _hypot(px - projX, py - projY);
  }

  static double _hypot(double dx, double dy) => math.sqrt(dx * dx + dy * dy);
}
