import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/arrow.dart';
import 'patterns.dart';

/// Result of sampling an [IconData] onto a square grid.
class SampledMask {
  const SampledMask({
    required this.gridSize,
    required this.cells,
  });

  final int gridSize;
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
    final cacheKey = '${spec.level}_${spec.columns}_${spec.icon.codePoint}';
    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    var cols = spec.columns;
    var result = await _sampleAtSize(spec.icon, cols);

    // If too few cells were captured (e.g. very thin icon), increase columns.
    final minDesiredCells = math.max(24, (cols * cols * 0.14).round());
    if (result.length < minDesiredCells) {
      cols += 4;
      final retry = await _sampleAtSize(spec.icon, cols, threshold: 0.18);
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
    IconData icon,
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
}
