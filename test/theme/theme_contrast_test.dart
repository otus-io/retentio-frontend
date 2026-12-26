import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/deck_widgets/interval_scale_color.dart';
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
          'primary': scheme.primary,
          'secondary': scheme.secondary,
          'error': scheme.error,
          'hint': theme.inputDecorationTheme.hintStyle!.color!,
        }, _minTextContrast);
      });

      test('outline is visible on every surface', () {
        expectContrast({'outline': scheme.outline}, _minControlContrast);
      });

      test('text on filled colors is readable', () {
        final pairs = {
          'primary': (scheme.onPrimary, scheme.primary),
          'primaryContainer': (
            scheme.onPrimaryContainer,
            scheme.primaryContainer,
          ),
          'secondaryContainer': (
            scheme.onSecondaryContainer,
            scheme.secondaryContainer,
          ),
          'errorContainer': (scheme.onErrorContainer, scheme.errorContainer),
        };
        for (final MapEntry(key: label, value: (foreground, background))
            in pairs.entries) {
          expect(
            _contrast(foreground, background),
            greaterThanOrEqualTo(_minTextContrast),
            reason: label,
          );
        }
      });

      test('text on tinted boxes is readable', () {
        final recordingBox = Color.alphaBlend(
          scheme.primary.withValues(alpha: 0.18),
          scheme.surface,
        );
        expect(
          _contrast(scheme.onSurface, recordingBox),
          greaterThanOrEqualTo(_minTextContrast),
        );

        for (final sheet in [scheme.surface, scheme.surfaceContainerHigh]) {
          final successBox = Color.alphaBlend(
            scheme.primaryContainer.withValues(alpha: 0.5),
            sheet,
          );
          expect(
            _contrast(scheme.onPrimaryContainer, successBox),
            greaterThanOrEqualTo(_minTextContrast),
          );
        }
      });

      test('selected chips and slider tracks stand out', () {
        for (final MapEntry(key: name, value: surface) in surfaces.entries) {
          expect(
            _contrast(scheme.secondaryContainer, surface),
            greaterThan(1.15),
            reason: name,
          );
        }
        final removeIcon = Color.alphaBlend(
          scheme.onSecondaryContainer.withValues(alpha: 0.7),
          scheme.secondaryContainer,
        );
        expect(
          _contrast(removeIcon, scheme.secondaryContainer),
          greaterThanOrEqualTo(_minControlContrast),
        );
      });

      test('focused input borders differ from resting ones', () {
        final input = theme.inputDecorationTheme;
        expect(
          input.focusedBorder!.borderSide.width,
          greaterThan(input.enabledBorder!.borderSide.width),
        );
        expect(_contrast(scheme.primary, scheme.outline), greaterThan(1.5));
      });

      test('selected tab has a visible indicator behind a readable icon', () {
        final bar = scheme.surfaceContainerHighest;
        final indicator = Color.alphaBlend(
          theme.navigationBarTheme.indicatorColor!,
          bar,
        );
        expect(_contrast(indicator, bar), greaterThan(1.2));
        expect(
          _contrast(scheme.primary, indicator),
          greaterThanOrEqualTo(_minControlContrast),
        );
      });

      test('favorite and unfavorite hearts are visible and distinct', () {
        final surface = scheme.surfaceContainerHighest;
        final off = Color.alphaBlend(
          scheme.onSurface.withValues(alpha: 0.5),
          surface,
        );
        expect(
          _contrast(off, surface),
          greaterThanOrEqualTo(_minControlContrast),
        );
        expect(_contrast(scheme.error, off), greaterThan(1.5));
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

  test('interval labels and faces are readable along the whole scale', () {
    for (var i = 0; i <= 20; i++) {
      for (final ink in [Colors.black, intervalFaceInk]) {
        expect(
          _contrast(ink, intervalScaleColorAt(i / 20)),
          greaterThanOrEqualTo(_minTextContrast),
          reason: '$ink at ${i / 20}',
        );
      }
    }
  });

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
