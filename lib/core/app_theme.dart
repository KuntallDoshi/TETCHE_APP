import 'package:flutter/material.dart';

abstract final class AppColors {
  static const cobalt = Color(0xFF2B3CFF);
  static const yellow = Color(0xFFFFD93D);
  static const ink = Color(0xFF0E1020);
  static const white = Color(0xFFFFFFFF);
  static const canvas = Color(0xFFF8F7F3);
  static const line = Color(0xFFE9E8E3);
  static const muted = Color(0xFF73747C);
  static const softCobalt = Color(0xFFF0F1FF);
  static const softYellow = Color(0xFFFFF8D7);
}

abstract final class AppTheme {
  static ThemeData get light {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.light);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.white,
      colorScheme: const ColorScheme.light(
        primary: AppColors.cobalt,
        secondary: AppColors.yellow,
        surface: AppColors.white,
        onPrimary: AppColors.white,
        onSurface: AppColors.ink,
      ),
      textTheme: base.textTheme.apply(
        fontFamily: 'Outfit',
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.canvas,
        hintStyle: const TextStyle(color: AppColors.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.cobalt, width: 1.5),
        ),
      ),
    );
  }
}
