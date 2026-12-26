import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/theme/app_theme.dart';

const _minTextContrast = 4.5;
const _minControlContrast = 3.0;

double _contrast(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

void main() {
  final themes = {
    'light': AppTheme.light(),
    'dark': AppTheme.dark(),
    'sepia': AppTheme.sepia(),
  };

  for (final MapEntry(key: name, value: theme) in themes.entries) {
    group('$name theme', () {
      final scheme = theme.colorScheme;
      final surfaces = {
        'surface': scheme.surface,
        'surfaceContainer': scheme.surfaceContainer,
        'surfaceContainerHigh': scheme.surfaceContainerHigh,
        'surfaceContainerHighest': scheme.surfaceContainerHighest,
      };

      void expectContrast(Map<String, Color> foregrounds, double minimum) {
        for (final MapEntry(key: surfaceName, value: surface)
            in surfaces.entries) {
          for (final MapEntry(key: label, value: color)
              in foregrounds.entries) {
            expect(
              _contrast(color, surface),
              greaterThanOrEqualTo(minimum),
              reason: '$label on $surfaceName',
            );
          }
        }
      }

      test('text colors are readable on every surface', () {
        expectContrast({
          'onSurface': scheme.onSurface,
          'onSurfaceVariant': scheme.onSurfaceVariant,
          'secondary': scheme.secondary,
          'error': scheme.error,
          'hint': theme.inputDecorationTheme.hintStyle!.color!,
        }, _minTextContrast);
      });

      test('primary and outline are visible on every surface', () {
        expectContrast({
          'primary': scheme.primary,
          'outline': scheme.outline,
        }, _minControlContrast);
      });

      test('primary text is readable on the page and on cards', () {
        for (final surface in [
          scheme.surface,
          scheme.surfaceContainerHigh,
          scheme.surfaceContainerHighest,
        ]) {
          expect(
            _contrast(scheme.primary, surface),
            greaterThanOrEqualTo(_minTextContrast),
          );
        }
      });

      testWidgets('navigation labels meet the text contrast guideline', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              bottomNavigationBar: NavigationBar(
                destinations: const [
                  NavigationDestination(
                    icon: Icon(LucideIcons.house),
                    label: 'Home',
                  ),
                  NavigationDestination(
                    icon: Icon(LucideIcons.user),
                    label: 'Profile',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await expectLater(tester, meetsGuideline(textContrastGuideline));
      });
    });
  }

  test('dark cards stand out from the page background', () {
    final scheme = themes['dark']!.colorScheme;
    expect(
      _contrast(scheme.surfaceContainerHigh, scheme.surface),
      greaterThan(1.15),
    );
    expect(
      _contrast(scheme.surfaceContainerHighest, scheme.surface),
      greaterThan(1.25),
    );
  });
}
