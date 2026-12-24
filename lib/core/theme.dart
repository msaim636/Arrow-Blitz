import 'package:flutter/material.dart';
import 'constants.dart';

/// Application themes (light and dark) following the minimalist GDD style.
class AppTheme {
  AppTheme._();

  static ThemeData light() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: 'Nunito',
      colorScheme: const ColorScheme.light(
        surface: AppColors.surfaceLight,
        primary: AppColors.arrowLine,
        onSurface: AppColors.arrowLine,
        error: AppColors.wrongTap,
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontWeight: FontWeight.w800,
          color: AppColors.arrowLine,
        ),
        titleLarge: TextStyle(
          fontWeight: FontWeight.w700,
          color: AppColors.arrowLine,
        ),
        bodyMedium: TextStyle(
          color: AppColors.arrowLine,
        ),
      ),
    );
  }

  static ThemeData dark() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      fontFamily: 'Nunito',
      colorScheme: const ColorScheme.dark(
        surface: AppColors.darkSurface,
        primary: AppColors.darkArrowLine,
        onSurface: AppColors.darkArrowLine,
        error: AppColors.wrongTap,
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontWeight: FontWeight.w800,
          color: AppColors.darkArrowLine,
        ),
        titleLarge: TextStyle(
          fontWeight: FontWeight.w700,
          color: AppColors.darkArrowLine,
        ),
        bodyMedium: TextStyle(
          color: AppColors.darkArrowLine,
        ),
      ),
    );
  }
}
