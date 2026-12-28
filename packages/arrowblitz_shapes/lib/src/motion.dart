part of '../arrowblitz_shapes.dart';

/// Event names correspond to the four WAV assets. No music or network access.
enum ShapeCue { entry, slide, impact, clear }

/// A live cell, not a cached estimate based on a level's starting positions.
class ShapeContact {
  const ShapeContact(this.owner, this.cell, this.steps, this.travel);
  final int owner, cell, steps;
  final double travel;
}

/// Motion constants for this edition of ArrowBlitz. Distances use grid cells.
class ShapeMotion {
  static const entryMs = 580;
  static const holdMs = 64;
  static int approach(int steps) => math.min(224, 80 + steps * 24);
  static int reverse(int steps) => math.min(260, 116 + steps * 24);
  static int blocked(int steps) => approach(steps) + holdMs + reverse(steps);
  static int exitMs(int steps) => math.min(340, 166 + steps * 8);

  static double displacement(ShapeContact hit, double elapsedMs) {
    final start = approach(hit.steps);
    if (elapsedMs < start) {
      final u = (elapsedMs / start).clamp(0.0, 1.0).toDouble();
      return hit.travel * u * (.42 + .58 * u);
    }
    final back = elapsedMs - start - holdMs;
    if (back <= 0) return hit.travel;
    final r = 1.0 - (back / reverse(hit.steps)).clamp(0.0, 1.0).toDouble();
    return hit.travel * r * r;
  }

  /// Centre-out stagger with a constant total time even on large boards.
  static double reveal(ShapeLevel level, List<int> path, double t) {
    final p = path[path.length ~/ 2];
    final x = ((p % level.w + .5) * 2 / level.w - 1).abs();
    final y = ((p ~/ level.w + .5) * 2 / level.h - 1).abs();
    final delay = .29 * (x + y);
    final u = ((t - delay) / .42).clamp(0.0, 1.0).toDouble();
    return 1.0 - (1.0 - u) * (1.0 - u);
  }
}
