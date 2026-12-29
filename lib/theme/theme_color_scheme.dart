import 'package:flutter/material.dart';

import 'theme_tokens.dart';

class AppThemeColorScheme {
  AppThemeColorScheme._();

  static ColorScheme sepia() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: AppThemeTokens.sepiaPrimary,
      brightness: Brightness.light,
    );
    return baseScheme.copyWith(
      primary: AppThemeTokens.sepiaPrimary,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFD9FCD9),
      onPrimaryContainer: const Color(0xFF12382A),
      secondary: AppThemeTokens.sepiaSecondary,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFF93C7A6),
      onSecondaryContainer: const Color(0xFF12382A),
      tertiary: AppThemeTokens.sepiaTertiary,
      onTertiary: Colors.white,
      error: const Color(0xFF9F2A14),
      onError: Colors.white,
      errorContainer: const Color(0xFFFFDACF),
      onErrorContainer: const Color(0xFF5E1608),
      surface: AppThemeTokens.sepiaSurface,
      surfaceContainer: const Color(0xFFE4F1E8),
      surfaceContainerHigh: Colors.white,
      surfaceContainerHighest: AppThemeTokens.sepiaSurfaceHigh,
      surfaceBright: Colors.white,
      surfaceDim: const Color(0xFFC0D6C8),
      onSurfaceVariant: const Color(0xFF34473D),
      outline: AppThemeTokens.sepiaOutline,
      outlineVariant: const Color(0xFFB3C9BC),
      onSurface: AppThemeTokens.sepiaOnSurface,
      shadow: const Color(0xFF07130D),
    );
  }

  static ColorScheme resolve(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: brightness == Brightness.dark
          ? AppThemeTokens.darkPrimary
          : AppThemeTokens.lightPrimary,
      brightness: brightness,
    );

    if (isDark) {
      return baseScheme.copyWith(
        primary: AppThemeTokens.darkPrimary,
        onPrimary: const Color(0xFF0A2016),
        primaryContainer: const Color(0xFF2C5A46),
        onPrimaryContainer: const Color(0xFFD9FCD9),
        secondary: AppThemeTokens.darkSecondary,
        onSecondary: const Color(0xFF2B2408),
        secondaryContainer: const Color(0xFF47715F),
        onSecondaryContainer: const Color(0xFFF0FAF3),
        tertiary: AppThemeTokens.darkTertiary,
        onTertiary: const Color(0xFF3B140B),
        error: const Color(0xFFFFB09C),
        onError: const Color(0xFF4A1206),
        errorContainer: const Color(0xFF7A2E1E),
        onErrorContainer: const Color(0xFFFFDACF),
        surface: AppThemeTokens.darkSurface,
        surfaceContainer: const Color(0xFF15251D),
        surfaceContainerHigh: const Color(0xFF1A2F25),
        surfaceContainerHighest: AppThemeTokens.darkSurfaceHigh,
        surfaceBright: const Color(0xFF2F4C3E),
        surfaceDim: const Color(0xFF0A1410),
        onSurfaceVariant: const Color(0xFFB9CCC0),
        outline: AppThemeTokens.darkOutline,
        outlineVariant: const Color(0xFF3A5446),
        onSurface: AppThemeTokens.darkOnSurface,
        shadow: const Color(0xFF000000),
      );
    }

    return baseScheme.copyWith(
      primary: AppThemeTokens.lightPrimary,
      onPrimary: Colors.white,
      secondary: AppThemeTokens.lightSecondary,
      onSecondary: Colors.white,
      tertiary: AppThemeTokens.lightTertiary,
      onTertiary: Colors.white,
      surface: AppThemeTokens.lightSurface,
      surfaceContainer: const Color(0xFFEEF2FF),
      surfaceContainerHigh: const Color(0xFFF0F4FF),
      surfaceContainerHighest: AppThemeTokens.lightSurfaceHigh,
      surfaceBright: Colors.white,
      surfaceDim: const Color(0xFFE5E9F5),
      onSurfaceVariant: const Color(0xFF4A5568),
      outline: AppThemeTokens.lightOutline,
      outlineVariant: const Color(0xFFDDE1EE),
      onSurface: AppThemeTokens.lightOnSurface,
      shadow: const Color(0xFF0F1729),
    );
  }
}
