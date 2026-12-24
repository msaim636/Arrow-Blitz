import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/arrow.dart';
import 'patterns.dart';

/// Result of sampling an [IconData] or custom shape onto a grid.
class SampledMask {
  const SampledMask({
    required this.gridSize,
    required this.cells,
    int? rows,
  }) : rows = rows ?? gridSize;

  final int gridSize;
  final int rows;
  final Set<GridCell> cells;
}

/// Paints a Material [IconData] to an offscreen canvas and samples it into
/// a square grid of [GridCell]s.
class IconMaskSampler {
  IconMaskSampler._();

  static final Map<String, SampledMask> _cache = {};

  /// Samples [spec.icon] into a `columns x columns` grid.
  ///
  /// If the rendered mask has too few playable cells to form a recognizable
  /// puzzle, [columns] is automatically increased for that level.
  static Future<SampledMask> samplePattern(PatternSpec spec) async {
    // Full-screen rectangular grids (Levels 200..250) and early practice grids
    // (3x3..6x6) use every cell on the board with zero empty dots.
    if (spec.rows != null || spec.columns <= 6) {
      final cols = spec.columns;
      final rows = spec.rows ?? cols;
      return SampledMask(
        gridSize: cols,
        rows: rows,
        cells: {
          for (var r = 0; r < rows; r++)
            for (var c = 0; c < cols; c++) GridCell(r, c),
        },
      );
    }

    final cacheKey =
        '${spec.level}_${spec.columns}_${spec.icon.codePoint}_${spec.customShape.name}';
    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    var cols = spec.columns;
    var result = await _sampleAtSize(spec, cols);

    // If too few cells were captured (e.g. very thin icon), increase columns.
    final minDesiredCells = math.max(24, (cols * cols * 0.14).round());
    if (result.length < minDesiredCells) {
      cols += 4;
      final retry = await _sampleAtSize(spec, cols, threshold: 0.18);
      if (retry.length > result.length) {
        result = retry;
      }
    }

    // Fallback to a clean circle if an icon font glyph failed to render.
    if (result.length < 12) {
      result = _fallbackCircleMask(cols);
    }

    final mask = SampledMask(gridSize: cols, cells: result);
    _cache[cacheKey] = mask;
    return mask;
  }

  static Future<Set<GridCell>> _sampleAtSize(
    PatternSpec spec,
    int gridSize, {
    double threshold = 0.28,
  }) async {
    const int samplesPerCell = 6;
    final int pixelSize = gridSize * samplesPerCell;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, pixelSize.toDouble(), pixelSize.toDouble()),
    );

    if (spec.customShape != CustomMaskShape.none) {
      _paintCustomShape(canvas, pixelSize.toDouble(), spec.customShape);
    } else {
      final icon = spec.icon;
      final textPainter = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontSize: pixelSize * 0.86,
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            color: const Color(0xFF000000),
          ),
        ),
      )..layout();

      final dx = (pixelSize - textPainter.width) / 2;
      final dy = (pixelSize - textPainter.height) / 2;
      textPainter.paint(canvas, Offset(dx, dy));
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(pixelSize, pixelSize);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    picture.dispose();

    if (byteData == null) return {};
    final bytes = byteData.buffer.asUint8List();

    final rawCells = <GridCell>{};
    final int totalSubPixels = samplesPerCell * samplesPerCell;

    for (var r = 0; r < gridSize; r++) {
      for (var c = 0; c < gridSize; c++) {
        var filled = 0;
        final startY = r * samplesPerCell;
        final startX = c * samplesPerCell;
        for (var sy = 0; sy < samplesPerCell; sy++) {
          final rowOffset = (startY + sy) * pixelSize;
          for (var sx = 0; sx < samplesPerCell; sx++) {
            final idx = (rowOffset + startX + sx) * 4;
            if (_alphaAt(bytes, idx) >= 80) {
              filled++;
            }
          }
        }
        if (filled / totalSubPixels >= threshold) {
          rawCells.add(GridCell(r, c));
        }
      }
    }

    return pruneIsolatedCells(rawCells);
  }

  static int _alphaAt(Uint8List bytes, int index) {
    if (index + 3 >= bytes.length) return 0;
    return bytes[index + 3];
  }

  /// Removes isolated 1-cell islands that cannot hold a minimum 2-cell arrow.
  static Set<GridCell> pruneIsolatedCells(Set<GridCell> cells) {
    return {
      for (final cell in cells)
        if (ArrowDirection.values.any((d) => cells.contains(cell.step(d)))) cell,
    };
  }

  static Set<GridCell> _fallbackCircleMask(int gridSize) {
    final center = (gridSize - 1) / 2.0;
    final radius = gridSize * 0.42;
    return {
      for (var r = 0; r < gridSize; r++)
        for (var c = 0; c < gridSize; c++)
          if (math.sqrt(
                (r - center) * (r - center) + (c - center) * (c - center),
              ) <=
              radius)
            GridCell(r, c),
    };
  }

  static void _paintCustomShape(
    Canvas canvas,
    double s,
    CustomMaskShape shape,
  ) {
    final paint = Paint()
      ..color = const Color(0xFF000000)
      ..style = PaintingStyle.fill;

    switch (shape) {
      case CustomMaskShape.none:
        return;
      case CustomMaskShape.crown:
        final p = Path()
          ..moveTo(s * 0.10, s * 0.82)
          ..lineTo(s * 0.10, s * 0.28)
          ..lineTo(s * 0.30, s * 0.52)
          ..lineTo(s * 0.50, s * 0.20)
          ..lineTo(s * 0.70, s * 0.52)
          ..lineTo(s * 0.90, s * 0.28)
          ..lineTo(s * 0.90, s * 0.82)
          ..close();
        canvas.drawPath(p, paint);
      case CustomMaskShape.butterfly:
        // Symmetric upper and lower wings + center body
        canvas.drawOval(Rect.fromLTWH(s * 0.10, s * 0.14, s * 0.36, s * 0.40), paint);
        canvas.drawOval(Rect.fromLTWH(s * 0.54, s * 0.14, s * 0.36, s * 0.40), paint);
        canvas.drawOval(Rect.fromLTWH(s * 0.16, s * 0.50, s * 0.30, s * 0.36), paint);
        canvas.drawOval(Rect.fromLTWH(s * 0.54, s * 0.50, s * 0.30, s * 0.36), paint);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.44, s * 0.18, s * 0.12, s * 0.66),
            Radius.circular(s * 0.06),
          ),
          paint,
        );
      case CustomMaskShape.fish:
        canvas.drawOval(Rect.fromLTWH(s * 0.10, s * 0.24, s * 0.62, s * 0.52), paint);
        final tail = Path()
          ..moveTo(s * 0.68, s * 0.50)
          ..lineTo(s * 0.92, s * 0.24)
          ..lineTo(s * 0.92, s * 0.76)
          ..close();
        canvas.drawPath(tail, paint);
      case CustomMaskShape.apple:
        canvas.drawOval(Rect.fromLTWH(s * 0.14, s * 0.26, s * 0.42, s * 0.62), paint);
        canvas.drawOval(Rect.fromLTWH(s * 0.44, s * 0.26, s * 0.42, s * 0.62), paint);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.46, s * 0.08, s * 0.08, s * 0.22),
            Radius.circular(s * 0.04),
          ),
          paint,
        );
      case CustomMaskShape.tree:
        final t1 = Path()
          ..moveTo(s * 0.50, s * 0.08)
          ..lineTo(s * 0.20, s * 0.44)
          ..lineTo(s * 0.80, s * 0.44)
          ..close();
        final t2 = Path()
          ..moveTo(s * 0.50, s * 0.28)
          ..lineTo(s * 0.12, s * 0.72)
          ..lineTo(s * 0.88, s * 0.72)
          ..close();
        canvas.drawPath(t1, paint);
        canvas.drawPath(t2, paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.40, s * 0.70, s * 0.20, s * 0.22), paint);
      case CustomMaskShape.robot:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.24, s * 0.16, s * 0.52, s * 0.30),
            Radius.circular(s * 0.06),
          ),
          paint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.16, s * 0.48, s * 0.68, s * 0.38),
            Radius.circular(s * 0.08),
          ),
          paint,
        );
        canvas.drawRect(Rect.fromLTWH(s * 0.46, s * 0.06, s * 0.08, s * 0.12), paint);
      case CustomMaskShape.elephant:
        canvas.drawOval(Rect.fromLTWH(s * 0.14, s * 0.24, s * 0.54, s * 0.52), paint);
        canvas.drawCircle(Offset(s * 0.70, s * 0.40), s * 0.18, paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.22, s * 0.66, s * 0.14, s * 0.24), paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.48, s * 0.66, s * 0.14, s * 0.24), paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.80, s * 0.42, s * 0.10, s * 0.34), paint);
      case CustomMaskShape.bird:
        canvas.drawOval(Rect.fromLTWH(s * 0.22, s * 0.40, s * 0.52, s * 0.38), paint);
        final wing = Path()
          ..moveTo(s * 0.36, s * 0.46)
          ..lineTo(s * 0.22, s * 0.12)
          ..lineTo(s * 0.62, s * 0.36)
          ..close();
        canvas.drawPath(wing, paint);
        canvas.drawCircle(Offset(s * 0.74, s * 0.36), s * 0.14, paint);
      case CustomMaskShape.atSign:
      case CustomMaskShape.abcLetters:
        final text = shape == CustomMaskShape.atSign ? '@' : 'AB';
        final tp = TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontSize: shape == CustomMaskShape.atSign ? s * 0.82 : s * 0.56,
              fontWeight: FontWeight.w900,
              color: const Color(0xFF000000),
            ),
          ),
        )..layout();
        tp.paint(canvas, Offset((s - tp.width) / 2, (s - tp.height) / 2));
      case CustomMaskShape.whale:
        canvas.drawOval(Rect.fromLTWH(s * 0.10, s * 0.32, s * 0.68, s * 0.46), paint);
        final fluke = Path()
          ..moveTo(s * 0.74, s * 0.55)
          ..lineTo(s * 0.92, s * 0.28)
          ..lineTo(s * 0.92, s * 0.80)
          ..close();
        canvas.drawPath(fluke, paint);
      case CustomMaskShape.cactus:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.40, s * 0.12, s * 0.20, s * 0.78),
            Radius.circular(s * 0.10),
          ),
          paint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.16, s * 0.34, s * 0.26, s * 0.16),
            Radius.circular(s * 0.08),
          ),
          paint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.16, s * 0.22, s * 0.14, s * 0.28),
            Radius.circular(s * 0.07),
          ),
          paint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.58, s * 0.42, s * 0.26, s * 0.16),
            Radius.circular(s * 0.08),
          ),
          paint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.70, s * 0.28, s * 0.14, s * 0.30),
            Radius.circular(s * 0.07),
          ),
          paint,
        );
      case CustomMaskShape.guitar:
        canvas.drawCircle(Offset(s * 0.50, s * 0.68), s * 0.24, paint);
        canvas.drawCircle(Offset(s * 0.50, s * 0.44), s * 0.16, paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.44, s * 0.10, s * 0.12, s * 0.32), paint);
      case CustomMaskShape.catFace:
        canvas.drawCircle(Offset(s * 0.50, s * 0.56), s * 0.34, paint);
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.18, s * 0.46)
            ..lineTo(s * 0.20, s * 0.12)
            ..lineTo(s * 0.44, s * 0.30)
            ..close(),
          paint,
        );
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.82, s * 0.46)
            ..lineTo(s * 0.80, s * 0.12)
            ..lineTo(s * 0.56, s * 0.30)
            ..close(),
          paint,
        );
      case CustomMaskShape.bearFace:
        canvas.drawCircle(Offset(s * 0.50, s * 0.56), s * 0.34, paint);
        canvas.drawCircle(Offset(s * 0.22, s * 0.26), s * 0.14, paint);
        canvas.drawCircle(Offset(s * 0.78, s * 0.26), s * 0.14, paint);
      case CustomMaskShape.bunnyFace:
        canvas.drawCircle(Offset(s * 0.50, s * 0.62), s * 0.28, paint);
        canvas.drawOval(Rect.fromLTWH(s * 0.28, s * 0.08, s * 0.16, s * 0.42), paint);
        canvas.drawOval(Rect.fromLTWH(s * 0.56, s * 0.08, s * 0.16, s * 0.42), paint);
      case CustomMaskShape.owl:
        canvas.drawOval(Rect.fromLTWH(s * 0.20, s * 0.24, s * 0.60, s * 0.64), paint);
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.22, s * 0.34)
            ..lineTo(s * 0.18, s * 0.12)
            ..lineTo(s * 0.40, s * 0.26)
            ..close(),
          paint,
        );
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.78, s * 0.34)
            ..lineTo(s * 0.82, s * 0.12)
            ..lineTo(s * 0.60, s * 0.26)
            ..close(),
          paint,
        );
      case CustomMaskShape.penguin:
        canvas.drawOval(Rect.fromLTWH(s * 0.24, s * 0.26, s * 0.52, s * 0.64), paint);
        canvas.drawCircle(Offset(s * 0.50, s * 0.24), s * 0.18, paint);
        canvas.drawOval(Rect.fromLTWH(s * 0.10, s * 0.40, s * 0.18, s * 0.34), paint);
        canvas.drawOval(Rect.fromLTWH(s * 0.72, s * 0.40, s * 0.18, s * 0.34), paint);
      case CustomMaskShape.octopus:
        canvas.drawCircle(Offset(s * 0.50, s * 0.36), s * 0.28, paint);
        for (final x in [0.18, 0.36, 0.54, 0.72]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(s * x, s * 0.54, s * 0.10, s * 0.36),
              Radius.circular(s * 0.05),
            ),
            paint,
          );
        }
      case CustomMaskShape.ghost:
        canvas.drawCircle(Offset(s * 0.50, s * 0.38), s * 0.30, paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.20, s * 0.38, s * 0.60, s * 0.42), paint);
        canvas.drawCircle(Offset(s * 0.30, s * 0.80), s * 0.10, paint);
        canvas.drawCircle(Offset(s * 0.50, s * 0.80), s * 0.10, paint);
        canvas.drawCircle(Offset(s * 0.70, s * 0.80), s * 0.10, paint);
      case CustomMaskShape.alien:
        canvas.drawOval(Rect.fromLTWH(s * 0.20, s * 0.24, s * 0.60, s * 0.62), paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.28, s * 0.08, s * 0.08, s * 0.20), paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.64, s * 0.08, s * 0.08, s * 0.20), paint);
        canvas.drawCircle(Offset(s * 0.32, s * 0.08), s * 0.06, paint);
        canvas.drawCircle(Offset(s * 0.68, s * 0.08), s * 0.06, paint);
      case CustomMaskShape.duck:
        canvas.drawOval(Rect.fromLTWH(s * 0.16, s * 0.44, s * 0.58, s * 0.40), paint);
        canvas.drawCircle(Offset(s * 0.62, s * 0.30), s * 0.18, paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.74, s * 0.28, s * 0.18, s * 0.10), paint);
      case CustomMaskShape.fox:
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.12, s * 0.50)
            ..lineTo(s * 0.50, s * 0.86)
            ..lineTo(s * 0.88, s * 0.50)
            ..lineTo(s * 0.74, s * 0.16)
            ..lineTo(s * 0.58, s * 0.36)
            ..lineTo(s * 0.42, s * 0.36)
            ..lineTo(s * 0.26, s * 0.16)
            ..close(),
          paint,
        );
      case CustomMaskShape.dino:
        canvas.drawOval(Rect.fromLTWH(s * 0.22, s * 0.40, s * 0.46, s * 0.36), paint);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.54, s * 0.14, s * 0.24, s * 0.40),
            Radius.circular(s * 0.10),
          ),
          paint,
        );
        canvas.drawRect(Rect.fromLTWH(s * 0.10, s * 0.54, s * 0.20, s * 0.14), paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.28, s * 0.72, s * 0.12, s * 0.18), paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.50, s * 0.72, s * 0.12, s * 0.18), paint);
      case CustomMaskShape.castle:
        canvas.drawRect(Rect.fromLTWH(s * 0.14, s * 0.34, s * 0.72, s * 0.54), paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.14, s * 0.16, s * 0.18, s * 0.22), paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.41, s * 0.12, s * 0.18, s * 0.26), paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.68, s * 0.16, s * 0.18, s * 0.22), paint);
      case CustomMaskShape.sailboat:
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.12, s * 0.66)
            ..lineTo(s * 0.88, s * 0.66)
            ..lineTo(s * 0.74, s * 0.86)
            ..lineTo(s * 0.26, s * 0.86)
            ..close(),
          paint,
        );
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.48, s * 0.10)
            ..lineTo(s * 0.48, s * 0.62)
            ..lineTo(s * 0.18, s * 0.62)
            ..close(),
          paint,
        );
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.54, s * 0.20)
            ..lineTo(s * 0.54, s * 0.62)
            ..lineTo(s * 0.82, s * 0.62)
            ..close(),
          paint,
        );
      case CustomMaskShape.mushroom:
        canvas.drawArc(
          Rect.fromLTWH(s * 0.12, s * 0.14, s * 0.76, s * 0.68),
          math.pi,
          math.pi,
          true,
          paint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.36, s * 0.46, s * 0.28, s * 0.42),
            Radius.circular(s * 0.08),
          ),
          paint,
        );
      case CustomMaskShape.rocket:
        canvas.drawOval(Rect.fromLTWH(s * 0.32, s * 0.10, s * 0.36, s * 0.68), paint);
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.34, s * 0.50)
            ..lineTo(s * 0.14, s * 0.80)
            ..lineTo(s * 0.36, s * 0.74)
            ..close(),
          paint,
        );
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.66, s * 0.50)
            ..lineTo(s * 0.86, s * 0.80)
            ..lineTo(s * 0.64, s * 0.74)
            ..close(),
          paint,
        );
      case CustomMaskShape.heart:
        canvas.drawCircle(Offset(s * 0.32, s * 0.34), s * 0.20, paint);
        canvas.drawCircle(Offset(s * 0.68, s * 0.34), s * 0.20, paint);
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.14, s * 0.42)
            ..lineTo(s * 0.86, s * 0.42)
            ..lineTo(s * 0.50, s * 0.88)
            ..close(),
          paint,
        );
      case CustomMaskShape.star:
        final starPath = Path();
        for (var i = 0; i < 10; i++) {
          final r = i.isEven ? s * 0.42 : s * 0.19;
          final a = -math.pi / 2 + i * math.pi / 5;
          final pt = Offset(s * 0.50 + r * math.cos(a), s * 0.52 + r * math.sin(a));
          if (i == 0) {
            starPath.moveTo(pt.dx, pt.dy);
          } else {
            starPath.lineTo(pt.dx, pt.dy);
          }
        }
        starPath.close();
        canvas.drawPath(starPath, paint);
      case CustomMaskShape.umbrella:
        canvas.drawArc(
          Rect.fromLTWH(s * 0.10, s * 0.14, s * 0.80, s * 0.72),
          math.pi,
          math.pi,
          true,
          paint,
        );
        canvas.drawRect(Rect.fromLTWH(s * 0.46, s * 0.48, s * 0.08, s * 0.40), paint);
        canvas.drawRect(Rect.fromLTWH(s * 0.34, s * 0.80, s * 0.20, s * 0.08), paint);
    }
  }
}
