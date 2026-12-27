import 'package:flutter/material.dart';
import 'constants.dart';

/// Application themes (light and dark) following the minimalist GDD style.
class AppTheme {
  AppTheme._();

  static ThemeData light() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      pageTransitionsTheme: _smoothTransitions,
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
      pageTransitionsTheme: _smoothTransitions,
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

  static const PageTransitionsTheme _smoothTransitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: _ButterPageTransitionsBuilder(),
      TargetPlatform.iOS: _ButterPageTransitionsBuilder(),
      TargetPlatform.windows: _ButterPageTransitionsBuilder(),
      TargetPlatform.macOS: _ButterPageTransitionsBuilder(),
      TargetPlatform.linux: _ButterPageTransitionsBuilder(),
    },
  );
}

class _ButterPageTransitionsBuilder extends PageTransitionsBuilder {
  const _ButterPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
