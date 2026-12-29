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

      test('primary icons and borders are visible on primaryContainer', () {
        expect(
          _contrast(scheme.primary, scheme.primaryContainer),
          greaterThanOrEqualTo(_minControlContrast),
        );
      });

      test('faded text and progress bars are readable on every surface', () {
        for (final MapEntry(key: name, value: surface) in surfaces.entries) {
          // Unavailable decks use 0.65, the faintest text besides disabled items.
          final text = Color.alphaBlend(
            scheme.onSurface.withValues(alpha: 0.65),
            surface,
          );
          expect(
            _contrast(text, surface),
            greaterThanOrEqualTo(_minTextContrast),
            reason: name,
          );
          final track = Color.alphaBlend(
            scheme.outline.withValues(alpha: 0.28),
            surface,
          );
          expect(
            _contrast(scheme.primary, track),
            greaterThanOrEqualTo(_minControlContrast),
            reason: name,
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
        expect(theme.sliderTheme.inactiveTrackColor, scheme.secondaryContainer);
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

      test('unselected chips, disabled icons and accent rings are visible', () {
        final side = theme.chipTheme.side! as WidgetStateBorderSide;
        expect(side.resolve({})!.color, scheme.outline);
        expect(side.resolve({WidgetState.selected})!.color, scheme.primary);
        for (final MapEntry(key: name, value: surface) in surfaces.entries) {
          for (final faded in [
            theme.disabledColor,
            // Floating button borders, reading underlines, loading audio.
            scheme.primary.withValues(alpha: 0.7),
          ]) {
            expect(
              _contrast(Color.alphaBlend(faded, surface), surface),
              greaterThanOrEqualTo(_minControlContrast),
              reason: name,
            );
          }
        }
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

  test('Forest is a light theme with cards lighter than the page', () {
    final theme = themes['sepia']!;
    final scheme = theme.colorScheme;
    expect(theme.brightness, Brightness.light);
    expect(scheme.brightness, Brightness.light);
    for (final card in [
      scheme.surfaceContainerHigh,
      scheme.surfaceContainerHighest,
    ]) {
      expect(
        card.computeLuminance(),
        greaterThan(scheme.surface.computeLuminance()),
      );
      expect(_contrast(card, scheme.surface), greaterThan(1.3));
    }
  });

  test('Forest Dark is green, not blue', () {
    final theme = themes['dark']!;
    final scheme = theme.colorScheme;
    expect(theme.brightness, Brightness.dark);
    for (final color in [
      scheme.primary,
      scheme.surface,
      scheme.surfaceContainerHighest,
      scheme.primaryContainer,
      scheme.secondaryContainer,
      scheme.outline,
    ]) {
      expect(color.g, greaterThan(color.b));
      expect(color.g, greaterThan(color.r));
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
