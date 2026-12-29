import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';

import '../models/arrow.dart';
import '../models/level.dart';

/// The HUD compatibility model and the result preview use the exact same
/// paths and mask as the Flame controller. Build this only when requested.
Level campaignBoard(ShapeLevel shape) {
  final arrows = <Arrow>[];
  for (var i = 0; i < shape.paths.length; i++) {
    final path = shape.paths[i];
    final cells = [for (final p in path) GridCell(p ~/ shape.w, p % shape.w)];
    final tail = cells[cells.length - 2];
    final head = cells.last;
    final dRow = head.row - tail.row;
    final dCol = head.col - tail.col;
    final dir = dCol == 1
        ? ArrowDirection.right
        : dCol == -1
        ? ArrowDirection.left
        : dRow == 1
        ? ArrowDirection.down
        : ArrowDirection.up;
    arrows.add(
      Arrow(
        id: 'campaign_${shape.id}_$i',
        cells: cells,
        direction: dir,
        colorValue: 0xFF0B2A59,
      ),
    );
  }

  final playable = <GridCell>{
    for (var p = 0; p < shape.mask.length; p++)
      if (shape.tone(p) > 0) GridCell(p ~/ shape.w, p % shape.w),
  };

  return Level(
    rows: shape.h,
    columns: shape.w,
    arrows: arrows,
    playableCells: playable,
  );
}
