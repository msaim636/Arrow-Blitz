import 'package:arrow_blitz/logic/path_check.dart';
import 'package:arrow_blitz/models/arrow.dart';
import 'package:arrow_blitz/models/level.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PathCheck.canExit', () {
    test('returns true when path from head to board edge is empty', () {
      const arrow = Arrow(
        id: 'a1',
        cells: [GridCell(2, 1), GridCell(2, 2)],
        direction: ArrowDirection.right,
      );
      const level = Level(rows: 5, columns: 5, arrows: [arrow]);

      expect(PathCheck.canExit(arrow, level), isTrue);
    });

    test('returns true when head is already on the board edge', () {
      const arrow = Arrow(
        id: 'a1',
        cells: [GridCell(1, 0), GridCell(0, 0)],
        direction: ArrowDirection.up,
      );
      const level = Level(rows: 4, columns: 4, arrows: [arrow]);

      expect(PathCheck.canExit(arrow, level), isTrue);
    });

    test('returns false when another arrow blocks the exit path', () {
      const target = Arrow(
        id: 'target',
        cells: [GridCell(2, 0), GridCell(2, 1)],
        direction: ArrowDirection.right,
      );
      const blocker = Arrow(
        id: 'blocker',
        cells: [GridCell(1, 3), GridCell(2, 3)],
        direction: ArrowDirection.up,
      );
      const level = Level(rows: 5, columns: 5, arrows: [target, blocker]);

      expect(PathCheck.canExit(target, level), isFalse);
    });

    test('returns false when the arrow is blocked by its own body', () {
      // U-shaped arrow whose head at (2, 1) points right into its own cell (2, 3).
      const selfBlocked = Arrow(
        id: 'self',
        cells: [
          GridCell(2, 3),
          GridCell(1, 3),
          GridCell(1, 1),
          GridCell(2, 1),
        ],
        direction: ArrowDirection.right,
      );
      const level = Level(rows: 5, columns: 5, arrows: [selfBlocked]);

      expect(PathCheck.canExit(selfBlocked, level), isFalse);
    });
  });

  group('PathCheck.findNearestArrow', () {
    test('selects the closest arrow within maxDistance', () {
      const a1 = Arrow(
        id: 'a1',
        cells: [GridCell(0, 0), GridCell(0, 1)],
        direction: ArrowDirection.right,
      );
      const a2 = Arrow(
        id: 'a2',
        cells: [GridCell(3, 0), GridCell(3, 1)],
        direction: ArrowDirection.right,
      );

      final selected = PathCheck.findNearestArrow(1.0, 0.6, const [a1, a2]);
      expect(selected?.id, 'a1');
    });

    test('returns null when two arrows are equidistant', () {
      const a1 = Arrow(
        id: 'a1',
        cells: [GridCell(0, 0), GridCell(0, 2)],
        direction: ArrowDirection.right,
      );
      const a2 = Arrow(
        id: 'a2',
        cells: [GridCell(1, 0), GridCell(1, 2)],
        direction: ArrowDirection.right,
      );

      // Midpoint y = 1.0 is equidistant from row 0 center (0.5) and row 1 center (1.5).
      final selected = PathCheck.findNearestArrow(1.5, 1.0, const [a1, a2]);
      expect(selected, isNull);
    });

    test('returns null when tap is farther than maxDistance', () {
      const a1 = Arrow(
        id: 'a1',
        cells: [GridCell(0, 0), GridCell(0, 1)],
        direction: ArrowDirection.right,
      );

      final selected = PathCheck.findNearestArrow(
        4.0,
        4.0,
        const [a1],
        maxDistance: 0.6,
      );
      expect(selected, isNull);
    });
  });
}
