import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../logic/path_check.dart';
import '../models/arrow.dart';
import '../models/level.dart';

/// Render state for an arrow currently sliding off the board.
class ExitingArrowState {
  const ExitingArrowState({
    required this.arrow,
    required this.progress,
  });

  final Arrow arrow;
  final double progress;
}

/// Interactive puzzle board with snake-like exit, shake animations, and zoom/pan.
class BoardView extends StatefulWidget {
  const BoardView({
    super.key,
    required this.level,
    required this.onArrowExit,
    required this.onArrowBlocked,
    this.highlightedArrowId,
    this.redArrowIds = const {},
    this.showGridLines = false,
    this.maxBoardSide = 700.0,
  });

  final Level level;
  final void Function(Arrow arrow, Offset globalTapPosition) onArrowExit;
  final void Function(Arrow arrow, Offset globalTapPosition) onArrowBlocked;
  final String? highlightedArrowId;
  final Set<String> redArrowIds;
  final bool showGridLines;
  final double maxBoardSide;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> with TickerProviderStateMixin {
  final List<_ActiveExitAnimation> _exitingAnimations = [];
  final TransformationController _transformController =
      TransformationController();
  AnimationController? _shakeController;
  String? _shakingArrowId;

  @override
  void dispose() {
    for (final anim in _exitingAnimations) {
      anim.controller.dispose();
    }
    _shakeController?.dispose();
    _transformController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant BoardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Clear animations and reset zoom if the board was reset or replaced with a different size.
    if (oldWidget.level.rows != widget.level.rows ||
        oldWidget.level.columns != widget.level.columns) {
      for (final anim in _exitingAnimations) {
        anim.controller.dispose();
      }
      _exitingAnimations.clear();
      _shakeController?.stop();
      _shakingArrowId = null;
      _transformController.value = Matrix4.identity();
      return;
    }

    // Animate any arrows that exited externally (e.g. auto-unblocked red arrows).
    final currentIds = {for (final a in widget.level.arrows) a.id};
    final animatingIds = {for (final e in _exitingAnimations) e.arrow.id};
    for (final oldArrow in oldWidget.level.arrows) {
      if (!currentIds.contains(oldArrow.id) &&
          !animatingIds.contains(oldArrow.id)) {
        _startExitAnimation(oldArrow);
      }
    }
  }

  void _startExitAnimation(Arrow arrow) {
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    final entry = _ActiveExitAnimation(arrow: arrow, controller: controller);
    _exitingAnimations.add(entry);

    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() {
          _exitingAnimations.remove(entry);
        });
        controller.dispose();
      }
    });

    controller.forward();
  }

  void _startShakeAnimation(String arrowId) {
    _shakeController?.dispose();
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _shakeController = controller;
    _shakingArrowId = arrowId;

    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() {
          if (_shakingArrowId == arrowId) {
            _shakingArrowId = null;
          }
        });
      }
    });

    controller.forward();
  }

  void _handleTapDown(TapDownDetails details, double boardWidth) {
    if (widget.level.arrows.isEmpty) return;

    final cellSize = boardWidth / widget.level.columns;
    final gridX = details.localPosition.dx / cellSize;
    final gridY = details.localPosition.dy / cellSize;

    final tapped = PathCheck.findNearestArrow(
      gridX,
      gridY,
      widget.level.arrows,
      maxDistance: AppConstants.tapMaxDistanceCells,
      equidistantEpsilon: AppConstants.equidistantEpsilon,
    );
    if (tapped == null) return;

    if (PathCheck.canExit(tapped, widget.level)) {
      _startExitAnimation(tapped);
      widget.onArrowExit(tapped, details.globalPosition);
    } else {
      _startShakeAnimation(tapped.id);
      widget.onArrowBlocked(tapped, details.globalPosition);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultArrowColor =
        isDark ? AppColors.darkArrowLine : AppColors.arrowLine;
    final emptyDotColor = isDark ? AppColors.darkEmptyDot : AppColors.emptyDot;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : widget.maxBoardSide;
        final availH = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : widget.maxBoardSide;
        final maxSide = math.min(
          widget.maxBoardSide,
          math.min(availW, availH * (widget.level.columns / widget.level.rows)),
        );
        final cellSize = maxSide / widget.level.columns;
        final boardHeight = cellSize * widget.level.rows;

        final listenables = <Listenable>[
          for (final anim in _exitingAnimations) anim.controller,
          ?_shakeController,
        ];

        final maxZoom = math.max(5.0, widget.level.columns / 5.5);
        return InteractiveViewer(
          transformationController: _transformController,
          minScale: 0.8,
          maxScale: maxZoom,
          boundaryMargin: const EdgeInsets.all(36),
          child: Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) => _handleTapDown(details, maxSide),
              child: SizedBox(
                width: maxSide,
                height: boardHeight,
                child: Stack(
                  children: [
                    RepaintBoundary(
                      child: CustomPaint(
                        size: Size(maxSide, boardHeight),
                        painter: BoardPainter(
                          level: widget.level,
                          hiddenArrowId: _shakingArrowId,
                          highlightedArrowId: widget.highlightedArrowId,
                          redArrowIds: widget.redArrowIds,
                          showGridLines: widget.showGridLines,
                          defaultArrowColor: defaultArrowColor,
                          emptyDotColor: emptyDotColor,
                        ),
                      ),
                    ),
                    if (listenables.isNotEmpty)
                      AnimatedBuilder(
                        animation: Listenable.merge(listenables),
                        builder: (context, _) {
                          const butterCurve = Cubic(0.28, 0.05, 0.22, 1.0);
                          final exitingStates = _exitingAnimations
                              .map(
                                (e) => ExitingArrowState(
                                  arrow: e.arrow,
                                  progress: butterCurve.transform(
                                    e.controller.value,
                                  ),
                                ),
                              )
                              .toList();

                          Arrow? shakingArrow;
                          if (_shakingArrowId != null) {
                            for (final a in widget.level.arrows) {
                              if (a.id == _shakingArrowId) {
                                shakingArrow = a;
                                break;
                              }
                            }
                          }

                          return CustomPaint(
                            size: Size(maxSide, boardHeight),
                            painter: _ActiveArrowsPainter(
                              level: widget.level,
                              shakingArrow: shakingArrow,
                              shakeProgress: _shakeController?.value ?? 0.0,
                              exitingArrows: exitingStates,
                              defaultArrowColor: defaultArrowColor,
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ActiveExitAnimation {
  const _ActiveExitAnimation({
    required this.arrow,
    required this.controller,
  });

  final Arrow arrow;
  final AnimationController controller;
}

/// Renders the puzzle grid, empty-cell dots, arrow polylines, arrowheads,
/// snake exit animations, and blocked-tap shake/flash.
class BoardPainter extends CustomPainter {
  const BoardPainter({
    required this.level,
    this.hiddenArrowId,
    this.shakingArrowId,
    this.shakeProgress = 0.0,
    this.highlightedArrowId,
    this.redArrowIds = const {},
    this.showGridLines = false,
    this.exitingArrows = const [],
    this.defaultArrowColor = AppColors.arrowLine,
    this.emptyDotColor = AppColors.emptyDot,
  });

  final Level level;
  final String? hiddenArrowId;
  final String? shakingArrowId;
  final double shakeProgress;
  final String? highlightedArrowId;
  final Set<String> redArrowIds;
  final bool showGridLines;
  final List<ExitingArrowState> exitingArrows;
  final Color defaultArrowColor;
  final Color emptyDotColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (level.rows <= 0 || level.columns <= 0) return;

    final cellSize = size.width / level.columns;

    // Fast O(rows + cols) grid lines for full-grid boards.
    if (showGridLines) {
      final gridPaint = Paint()
        ..color = emptyDotColor.withValues(alpha: 0.55)
        ..strokeWidth = 0.8
        ..style = PaintingStyle.stroke;
      if (level.playableCells == null) {
        final w = level.columns * cellSize;
        final h = level.rows * cellSize;
        for (var r = 0; r <= level.rows; r++) {
          final y = r * cellSize;
          canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
        }
        for (var c = 0; c <= level.columns; c++) {
          final x = c * cellSize;
          canvas.drawLine(Offset(x, 0), Offset(x, h), gridPaint);
        }
      } else {
        for (var r = 0; r < level.rows; r++) {
          for (var c = 0; c < level.columns; c++) {
            if (level.isPlayable(GridCell(r, c))) {
              canvas.drawRect(
                Rect.fromLTWH(c * cellSize, r * cellSize, cellSize, cellSize),
                gridPaint,
              );
            }
          }
        }
      }
    }

    // Draw empty cell dots only if there are unoccupied cells.
    final totalPlayable =
        level.playableCells?.length ?? (level.rows * level.columns);
    var occupiedCount = 0;
    for (final arrow in level.arrows) {
      occupiedCount += arrow.cells.length;
    }
    if (occupiedCount < totalPlayable) {
      final occupied = <GridCell>{
        for (final arrow in level.arrows) ...arrow.cells,
      };
      final dotPaint = Paint()
        ..color = emptyDotColor
        ..style = PaintingStyle.fill;
      final dotRadius = cellSize * 0.04;

      for (var r = 0; r < level.rows; r++) {
        for (var c = 0; c < level.columns; c++) {
          final cell = GridCell(r, c);
          if (level.isPlayable(cell) && !occupied.contains(cell)) {
            final center = Offset((c + 0.5) * cellSize, (r + 0.5) * cellSize);
            canvas.drawCircle(center, dotRadius, dotPaint);
          }
        }
      }
    }

    final strokeWidth = cellSize * AppConstants.lineWidthRatio;
    final strokePaint = Paint()
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final headPaint = Paint()..style = PaintingStyle.fill;

    // Draw active arrows on the board, reusing Paint objects.
    for (final arrow in level.arrows) {
      if (arrow.id == hiddenArrowId) continue;
      final isShaking = arrow.id == shakingArrowId;
      final isPersistentRed = redArrowIds.contains(arrow.id);
      final isHighlighted = arrow.id == highlightedArrowId;
      final baseColor = arrow.isBonus
          ? Color(arrow.colorValue)
          : defaultArrowColor;
      final color = (isShaking || isPersistentRed)
          ? AppColors.wrongTap
          : isHighlighted
              ? const Color(0xFF2563EB)
              : baseColor;

      if (isShaking && shakeProgress > 0 && shakeProgress < 1) {
        final dx = math.sin(shakeProgress * 4 * math.pi) *
            (1.0 - shakeProgress) *
            cellSize *
            0.16;
        canvas.save();
        canvas.translate(dx, 0);
        _drawStaticArrowFast(
            canvas, arrow, cellSize, strokeWidth, color, strokePaint, headPaint);
        canvas.restore();
      } else {
        _drawStaticArrowFast(
            canvas, arrow, cellSize, strokeWidth, color, strokePaint, headPaint);
      }
    }

    // Draw arrows currently sliding out along their own path (for standalone usage).
    if (exitingArrows.isNotEmpty) {
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      for (final exiting in exitingArrows) {
        _drawExitingArrow(canvas, exiting, cellSize, strokeWidth);
      }
      canvas.restore();
    }
  }

  void _drawStaticArrowFast(
    Canvas canvas,
    Arrow arrow,
    double cellSize,
    double strokeWidth,
    Color color,
    Paint strokePaint,
    Paint headPaint,
  ) {
    final headCenter = _cellCenter(arrow.head, cellSize);
    final dirOffset = Offset(
      arrow.direction.dCol.toDouble(),
      arrow.direction.dRow.toDouble(),
    );
    final baseCenter = arrow.cells.length == 1
        ? headCenter + dirOffset * (cellSize * 0.16)
        : headCenter + dirOffset * (cellSize * 0.10);
    final bodyPath = _buildBodyPath(arrow, cellSize, baseCenter, dirOffset);
    if (arrow.id == highlightedArrowId) {
      final glowPaint = Paint()
        ..color = const Color(0xFF3B82F6).withValues(alpha: 0.35)
        ..strokeWidth = strokeWidth * 2.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(bodyPath, glowPaint);
    }
    strokePaint.color = color;
    canvas.drawPath(bodyPath, strokePaint);
    headPaint.color = color;
    _drawArrowHeadWithPaint(canvas, baseCenter, dirOffset, cellSize, headPaint);
  }

  void _drawExitingArrow(
    Canvas canvas,
    ExitingArrowState exiting,
    double cellSize,
    double strokeWidth,
  ) {
    final arrow = exiting.arrow;
    final fade = 1.0 - ((exiting.progress - 0.72) / 0.28).clamp(0.0, 1.0);
    final baseColor =
        arrow.isBonus ? Color(arrow.colorValue) : defaultArrowColor;
    final color = baseColor.withValues(alpha: baseColor.a * fade);
    final dirOffset = Offset(
      arrow.direction.dCol.toDouble(),
      arrow.direction.dRow.toDouble(),
    );
    final headCenter = _cellCenter(arrow.head, cellSize);
    final baseCenter = arrow.cells.length == 1
        ? headCenter + dirOffset * (cellSize * 0.16)
        : headCenter + dirOffset * (cellSize * 0.10);

    final bodyPath = _buildBodyPath(arrow, cellSize, baseCenter, dirOffset);
    final bodyMetrics = bodyPath.computeMetrics().toList();
    if (bodyMetrics.isEmpty) return;
    final bodyLength = bodyMetrics.first.length;

    // Extend straight from baseCenter off the board edge.
    final cellsToEdge = _cellsToEdge(arrow.head, arrow.direction);
    final exitDistance = (cellsToEdge + 1.5) * cellSize;
    final extendedPath = Path()..addPath(bodyPath, Offset.zero);
    final exitEnd = baseCenter + dirOffset * exitDistance;
    extendedPath.lineTo(exitEnd.dx, exitEnd.dy);

    final metric = extendedPath.computeMetrics().first;
    final totalLength = metric.length;
    final advance = exiting.progress * totalLength;
    final start = advance.clamp(0.0, totalLength);
    final end = (advance + bodyLength).clamp(0.0, totalLength);

    if (end > start + 0.5) {
      final slice = metric.extractPath(start, end);
      _strokePath(canvas, slice, strokeWidth, color);

      final headTangent = metric.getTangentForOffset(end);
      if (headTangent != null) {
        _drawArrowHead(canvas, headTangent.position, dirOffset, cellSize, color);
      }
    }
  }

  int _cellsToEdge(GridCell head, ArrowDirection dir) {
    switch (dir) {
      case ArrowDirection.up:
        return head.row;
      case ArrowDirection.down:
        return level.rows - 1 - head.row;
      case ArrowDirection.left:
        return head.col;
      case ArrowDirection.right:
        return level.columns - 1 - head.col;
    }
  }

  Path _buildBodyPath(
    Arrow arrow,
    double cellSize,
    Offset baseCenter,
    Offset dirOffset,
  ) {
    final path = Path();
    if (arrow.cells.length == 1) {
      final tailPoint = baseCenter - dirOffset * (cellSize * 0.52);
      path.moveTo(tailPoint.dx, tailPoint.dy);
      path.lineTo(baseCenter.dx, baseCenter.dy);
      return path;
    }

    final rawPoints = <Offset>[
      for (final cell in arrow.cells) _cellCenter(cell, cellSize),
      baseCenter,
    ];

    // Collapse collinear points so corners are cleanly rounded.
    final points = <Offset>[rawPoints.first];
    for (var i = 1; i < rawPoints.length - 1; i++) {
      final prev = points.last;
      final curr = rawPoints[i];
      final next = rawPoints[i + 1];
      final dx1 = (curr.dx - prev.dx).abs();
      final dy1 = (curr.dy - prev.dy).abs();
      final dx2 = (next.dx - curr.dx).abs();
      final dy2 = (next.dy - curr.dy).abs();
      final sameHoriz = dy1 < 0.01 && dy2 < 0.01;
      final sameVert = dx1 < 0.01 && dx2 < 0.01;
      if (!sameHoriz && !sameVert) {
        points.add(curr);
      }
    }
    points.add(rawPoints.last);

    path.moveTo(points.first.dx, points.first.dy);
    final cornerRadius = cellSize * 0.14;

    for (var i = 1; i < points.length - 1; i++) {
      final prev = points[i - 1];
      final curr = points[i];
      final next = points[i + 1];

      final vIn = curr - prev;
      final vOut = next - curr;
      final lenIn = vIn.distance;
      final lenOut = vOut.distance;
      if (lenIn < 0.01 || lenOut < 0.01) continue;

      final r = math.min(cornerRadius, math.min(lenIn * 0.45, lenOut * 0.45));
      final pStart = curr - (vIn / lenIn) * r;
      final pEnd = curr + (vOut / lenOut) * r;

      path.lineTo(pStart.dx, pStart.dy);
      path.quadraticBezierTo(curr.dx, curr.dy, pEnd.dx, pEnd.dy);
    }

    path.lineTo(points.last.dx, points.last.dy);
    return path;
  }

  void _strokePath(
    Canvas canvas,
    Path path,
    double strokeWidth,
    Color color,
  ) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
  }

  void _drawArrowHead(
    Canvas canvas,
    Offset baseCenter,
    Offset dirOffset,
    double cellSize,
    Color color,
  ) {
    final headPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    _drawArrowHeadWithPaint(canvas, baseCenter, dirOffset, cellSize, headPaint);
  }

  void _drawArrowHeadWithPaint(
    Canvas canvas,
    Offset baseCenter,
    Offset dirOffset,
    double cellSize,
    Paint headPaint,
  ) {
    final headLength = cellSize * 0.34;
    final headHalfWidth = cellSize * 0.20;
    final tip = baseCenter + dirOffset * headLength;
    final perp = Offset(-dirOffset.dy, dirOffset.dx);

    final headPath = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        baseCenter.dx + perp.dx * headHalfWidth,
        baseCenter.dy + perp.dy * headHalfWidth,
      )
      ..lineTo(
        baseCenter.dx - perp.dx * headHalfWidth,
        baseCenter.dy - perp.dy * headHalfWidth,
      )
      ..close();

    canvas.drawPath(headPath, headPaint);
  }

  Offset _cellCenter(GridCell cell, double cellSize) {
    return Offset((cell.col + 0.5) * cellSize, (cell.row + 0.5) * cellSize);
  }

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) {
    return oldDelegate.level != level ||
        oldDelegate.hiddenArrowId != hiddenArrowId ||
        oldDelegate.shakingArrowId != shakingArrowId ||
        oldDelegate.shakeProgress != shakeProgress ||
        oldDelegate.highlightedArrowId != highlightedArrowId ||
        oldDelegate.redArrowIds.length != redArrowIds.length ||
        !oldDelegate.redArrowIds.containsAll(redArrowIds) ||
        oldDelegate.showGridLines != showGridLines ||
        oldDelegate.defaultArrowColor != defaultArrowColor ||
        oldDelegate.emptyDotColor != emptyDotColor ||
        oldDelegate.exitingArrows.length != exitingArrows.length ||
        exitingArrows.isNotEmpty;
  }
}

/// Lightweight overlay painter that animates only the 1-3 currently exiting
/// or shaking arrows at 60/120 FPS without repainting the static board.
class _ActiveArrowsPainter extends CustomPainter {
  const _ActiveArrowsPainter({
    required this.level,
    this.shakingArrow,
    this.shakeProgress = 0.0,
    this.exitingArrows = const [],
    this.defaultArrowColor = AppColors.arrowLine,
  });

  final Level level;
  final Arrow? shakingArrow;
  final double shakeProgress;
  final List<ExitingArrowState> exitingArrows;
  final Color defaultArrowColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (level.rows <= 0 || level.columns <= 0) return;
    final cellSize = size.width / level.columns;
    final strokeWidth = cellSize * AppConstants.lineWidthRatio;
    final delegate = BoardPainter(
      level: level,
      defaultArrowColor: defaultArrowColor,
    );

    if (shakingArrow != null) {
      final dx = (shakeProgress > 0 && shakeProgress < 1)
          ? math.sin(shakeProgress * 4 * math.pi) *
              (1.0 - shakeProgress) *
              cellSize *
              0.16
          : 0.0;
      canvas.save();
      if (dx != 0.0) canvas.translate(dx, 0);
      final strokePaint = Paint()
        ..color = AppColors.wrongTap
        ..strokeWidth = strokeWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final headPaint = Paint()
        ..color = AppColors.wrongTap
        ..style = PaintingStyle.fill;
      delegate._drawStaticArrowFast(
        canvas,
        shakingArrow!,
        cellSize,
        strokeWidth,
        AppColors.wrongTap,
        strokePaint,
        headPaint,
      );
      canvas.restore();
    }

    if (exitingArrows.isNotEmpty) {
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      for (final exiting in exitingArrows) {
        delegate._drawExitingArrow(canvas, exiting, cellSize, strokeWidth);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ActiveArrowsPainter oldDelegate) => true;
}
