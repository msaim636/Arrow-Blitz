import 'arrow.dart';

/// Pure Dart model for a puzzle board.
class Level {
  const Level({
    required this.rows,
    required this.columns,
    required this.arrows,
    this.playableCells,
  });

  final int rows;
  final int columns;
  final List<Arrow> arrows;

  /// Optional subset of cells that form shaped boards (diamond, cross, etc.).
  /// When `null`, every cell in [rows] x [columns] is playable.
  final Set<GridCell>? playableCells;

  bool inBounds(GridCell cell) {
    return cell.row >= 0 &&
        cell.row < rows &&
        cell.col >= 0 &&
        cell.col < columns;
  }

  bool isPlayable(GridCell cell) {
    return inBounds(cell) &&
        (playableCells == null || playableCells!.contains(cell));
  }

  Level copyWith({
    int? rows,
    int? columns,
    List<Arrow>? arrows,
    Set<GridCell>? playableCells,
  }) {
    return Level(
      rows: rows ?? this.rows,
      columns: columns ?? this.columns,
      arrows: arrows ?? this.arrows,
      playableCells: playableCells ?? this.playableCells,
    );
  }
}
