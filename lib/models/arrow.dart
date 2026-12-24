/// Pure Dart representation of a grid coordinate.
class GridCell {
  const GridCell(this.row, this.col);

  final int row;
  final int col;

  GridCell step(ArrowDirection direction) {
    return GridCell(row + direction.dRow, col + direction.dCol);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridCell && row == other.row && col == other.col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => 'GridCell($row, $col)';
}

/// Cardinal directions an arrow head can point toward.
enum ArrowDirection {
  up(-1, 0),
  down(1, 0),
  left(0, -1),
  right(0, 1);

  const ArrowDirection(this.dRow, this.dCol);

  final int dRow;
  final int dCol;
}

/// Pure Dart model for a single arrow on the board.
///
/// [cells] is ordered from tail (`cells.first`) to head (`cells.last`).
class Arrow {
  const Arrow({
    required this.id,
    required this.cells,
    required this.direction,
    this.isBonus = false,
    this.colorValue = 0xFF1F2544,
  });

  final String id;
  final List<GridCell> cells;
  final ArrowDirection direction;
  final bool isBonus;
  final int colorValue;

  GridCell get head => cells.last;
  GridCell get tail => cells.first;
}
