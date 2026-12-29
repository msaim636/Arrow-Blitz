import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';

// Fixed collision geometry, independent of the live campaign's first level.
ShapeLevel collisionFixture() => ShapeLevel.fromBoard(
  id: 1,
  w: 6,
  h: 6,
  kind: 'fixture',
  paths: const [
    [27, 33, 32, 31],
    [18, 12, 6, 0],
    [11, 10, 9],
    [19, 13, 7, 1],
    [5, 4, 3],
    [35, 34, 28],
    [29, 23, 22],
    [15, 16, 17],
    [26, 25, 24, 30],
    [21, 20, 14, 8, 2],
  ],
);
