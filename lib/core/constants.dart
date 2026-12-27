import 'package:flutter/material.dart';

/// App-wide constants and color palette from the GDD.
class AppColors {
  AppColors._();

  static const Color background = Color(0xFFFFFFFF);
  static const Color surfaceLight = Color(0xFFF3F5FA);
  static const Color arrowLine = Color(0xFF1F2544);
  static const Color emptyDot = Color(0xFFD9DCE6);
  static const Color wrongTap = Color(0xFFE5484D);

  // Dark mode palette
  static const Color darkBackground = Color(0xFF121526);
  static const Color darkSurface = Color(0xFF1D2238);
  static const Color darkArrowLine = Color(0xFFE2E8F0);
  static const Color darkEmptyDot = Color(0xFF2C334D);

  static const List<Color> bonusArrows = [
    Color(0xFFFF8A00),
    Color(0xFF8B5CF6),
    Color(0xFF10B981),
    Color(0xFF06B6D4),
    Color(0xFF2563EB),
    Color(0xFFFACC15),
  ];

  // Raw ARGB integer values for pure-Dart model/logic layers.
  static const int arrowLineValue = 0xFF1F2544;
  static const List<int> bonusArrowValues = [
    0xFFFF8A00,
    0xFF8B5CF6,
    0xFF10B981,
    0xFF06B6D4,
    0xFF2563EB,
    0xFFFACC15,
  ];
}

class AppConstants {
  AppConstants._();

  static const String appName = 'ArrowBlitz';

  /// Set to `true` to unlock all 250 levels for testing; `false` for normal progression.
  static const bool unlockAllLevels = true;

  /// Stroke width of an arrow line as a fraction of cell size (thin & sleek).
  static const double lineWidthRatio = 0.13;

  /// Tap selection max distance in cell units.
  static const double tapMaxDistanceCells = 0.75;

  /// Epsilon for tie-breaking equidistant lines.
  static const double equidistantEpsilon = 1e-4;
}
