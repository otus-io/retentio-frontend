import 'package:flutter/material.dart';

import 'theme_color_scheme.dart';
import 'theme_components.dart';
import 'theme_typography.dart';
import 'theme_typography_tokens.dart';

class AppTheme {
  AppTheme._();

  static ThemeData dark() =>
      _buildTheme(AppThemeColorScheme.dark(), Brightness.dark);

  static ThemeData sepia() =>
      _buildTheme(AppThemeColorScheme.sepia(), Brightness.light);

  static ThemeData _buildTheme(ColorScheme colorScheme, Brightness brightness) {
    final textTheme = AppThemeTypography.build(brightness);
    final baseTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[
        AppTypographySemantic.fromTextTheme(textTheme),
      ],
      scaffoldBackgroundColor: colorScheme.surface,
    );

    return AppThemeComponents.apply(
      base: baseTheme,
      brightness: brightness,
      colorScheme: colorScheme,
      textTheme: textTheme,
    );
  }
}
