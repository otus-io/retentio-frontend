import 'package:flutter/material.dart';

import 'theme_tokens.dart';

class AppThemeColorScheme {
  AppThemeColorScheme._();

  static ColorScheme sepia() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: AppThemeTokens.sepiaSurface,
      brightness: Brightness.dark,
    );
    return baseScheme.copyWith(
      primary: AppThemeTokens.sepiaPrimary,
      onPrimary: const Color(0xFF14261E),
      primaryContainer: const Color(0xFF3F6B58),
      onPrimaryContainer: const Color(0xFFE0F2E6),
      secondary: AppThemeTokens.sepiaSecondary,
      onSecondary: const Color(0xFF2B2408),
      secondaryContainer: const Color(0xFF47715F),
      onSecondaryContainer: const Color(0xFFF0FAF3),
      tertiary: AppThemeTokens.sepiaTertiary,
      onTertiary: const Color(0xFF3B140B),
      error: const Color(0xFFFFB09C),
      onError: const Color(0xFF4A1206),
      errorContainer: const Color(0xFF7A2E1E),
      onErrorContainer: const Color(0xFFFFDACF),
      surface: AppThemeTokens.sepiaSurface,
      surfaceContainer: const Color(0xFF2A5040),
      surfaceContainerHigh: const Color(0xFF264B3B),
      surfaceContainerHighest: AppThemeTokens.sepiaSurfaceHigh,
      surfaceBright: const Color(0xFF3A6654),
      surfaceDim: const Color(0xFF183529),
      onSurfaceVariant: const Color(0xFFD3E0D8),
      outline: AppThemeTokens.sepiaOutline,
      outlineVariant: const Color(0xFF4F7A68),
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
        onPrimary: const Color(0xFF0A0F2E),
        secondary: AppThemeTokens.darkSecondary,
        onSecondary: const Color(0xFF022B1A),
        tertiary: AppThemeTokens.darkTertiary,
        onTertiary: const Color(0xFF0A1E33),
        surface: AppThemeTokens.darkSurface,
        surfaceContainer: const Color(0xFF171B22),
        surfaceContainerHigh: const Color(0xFF1C2129),
        surfaceContainerHighest: AppThemeTokens.darkSurfaceHigh,
        surfaceBright: const Color(0xFF2D3440),
        surfaceDim: const Color(0xFF0B0D11),
        onSurfaceVariant: const Color(0xFFB4BBC8),
        outline: AppThemeTokens.darkOutline,
        outlineVariant: const Color(0xFF3C4455),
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
