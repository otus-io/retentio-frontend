import 'package:flutter/material.dart';

class AppThemeTokens {
  AppThemeTokens._();

  static const Color lightPrimary = Color(0xFF1D4ED8);
  static const Color lightSecondary = Color(0xFF047857);
  static const Color lightTertiary = Color(0xFF7C6FF7);
  static const Color lightSurface = Color(0xFFF7F8FF);
  static const Color lightSurfaceHigh = Color(0xFFFFFFFF);
  static const Color lightOutline = Color(0xFF7F879B);

  // Forest Dark theme tokens: raised green cards with sage and gold accents
  static const Color darkPrimary = Color(0xFF8FD0AB);
  static const Color darkSecondary = Color(0xFFE3D08A);
  static const Color darkTertiary = Color(0xFFF2B5A7);
  static const Color darkSurface = Color(0xFF0F1C16);
  static const Color darkSurfaceHigh = Color(0xFF213A2E);
  static const Color darkOutline = Color(0xFF86A392);

  static const Color lightOnSurface = Color(0xFF111827);
  static const Color darkOnSurface = Color(0xFFEFF7F1);

  // Sepia (Forest) theme tokens: white cards on pale sage with forest green accents
  static const Color sepiaPrimary = Color(0xFF1A5441);
  static const Color sepiaSecondary = Color(0xFF664C00);
  static const Color sepiaTertiary = Color(0xFFA64B36);
  static const Color sepiaSurface = Color(0xFFCFE3D6);
  static const Color sepiaSurfaceHigh = Color(0xFFFFFFFF);
  static const Color sepiaOutline = Color(0xFF5E7468);
  static const Color sepiaOnSurface = Color(0xFF0E1F17);

  // Verified badge fill and check: brighter than the accents, so it stands out
  // next to a deck title.
  static const Color verifiedLight = Color(0xFF15803D);
  static const Color onVerifiedLight = Color(0xFFFFFFFF);
  static const Color verifiedDark = Color(0xFF4ADE80);
  static const Color onVerifiedDark = Color(0xFF0A2016);

  static const double radiusXs = 6;
  static const double radiusS = 8;
  static const double radiusSm = 10;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusXl = 20;
  static const double radiusXxl = 24;
  static const double radiusPill = 1000;
  static const double radiusSheet = 28;
  static const double borderWidthHairline = 0.8;
  static const double borderWidthFocused = 1.6;
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 22;

  static const BorderRadius borderRadiusXs = BorderRadius.all(
    Radius.circular(radiusXs),
  );
  static const BorderRadius borderRadiusS = BorderRadius.all(
    Radius.circular(radiusS),
  );
  static const BorderRadius borderRadiusSm = BorderRadius.all(
    Radius.circular(radiusSm),
  );
  static const BorderRadius borderRadiusMd = BorderRadius.all(
    Radius.circular(radiusMd),
  );
  static const BorderRadius borderRadiusLg = BorderRadius.all(
    Radius.circular(radiusLg),
  );
  static const BorderRadius borderRadiusXl = BorderRadius.all(
    Radius.circular(radiusXl),
  );
  static const BorderRadius borderRadiusXxl = BorderRadius.all(
    Radius.circular(radiusXxl),
  );
  static const BorderRadius borderRadiusPill = BorderRadius.all(
    Radius.circular(radiusPill),
  );

  static const EdgeInsets buttonPadding = EdgeInsets.symmetric(
    horizontal: 16,
    vertical: 12,
  );
  static const EdgeInsets inputContentPadding = EdgeInsets.symmetric(
    horizontal: 14,
    vertical: 13,
  );
  static const EdgeInsets listTileContentPadding = EdgeInsets.symmetric(
    horizontal: 14,
    vertical: 2,
  );

  /// Dark login gradient; light themes build theirs from the active scheme.
  static const List<Color> loginDarkBackground = [
    Color(0xFF0B1510),
    Color(0xFF15251D),
    Color(0xFF0F1C16),
  ];
}
