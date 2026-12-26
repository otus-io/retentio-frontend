import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/theme/app_theme.dart';
import 'package:retentio/widgets/app_button.dart';

double _contrast(Color foreground, Color background) {
  final a = Color.alphaBlend(foreground, background).computeLuminance();
  final b = background.computeLuminance();
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

void main() {
  final themes = {
    'light': AppTheme.light(),
    'dark': AppTheme.dark(),
    'forest': AppTheme.sepia(),
  };
  final buttons = [
    for (final variant in AppButtonVariant.values) (variant, false),
    (AppButtonVariant.primary, true),
  ];

  for (final MapEntry(key: name, value: theme) in themes.entries) {
    for (final (variant, elevated) in buttons) {
      final kind = elevated ? 'elevated' : variant.name;

      Future<void> pump(
        WidgetTester tester, {
        VoidCallback? onPressed,
        bool isLoading = false,
      }) => tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: AppButton(
              label: 'Save',
              leading: const Icon(LucideIcons.check),
              variant: variant,
              useElevated: elevated,
              isLoading: isLoading,
              onPressed: onPressed,
            ),
          ),
        ),
      );

      Color background(WidgetTester tester) {
        final material = tester.widget<Material>(
          find.descendant(
            of: find.byType(AppButton),
            matching: find.byType(Material),
          ),
        );
        return Color.alphaBlend(
          material.color ?? Colors.transparent,
          theme.colorScheme.surface,
        );
      }

      Color label(WidgetTester tester) =>
          tester.widget<Text>(find.text('Save')).style!.color!;

      testWidgets('$name $kind: disabled content is dimmed but visible', (
        tester,
      ) async {
        await pump(tester, onPressed: () {});
        final enabled = label(tester);

        await pump(tester);
        await tester.pumpAndSettle();

        final disabled = label(tester);
        final icon = IconTheme.of(
          tester.element(find.byIcon(LucideIcons.check)),
        );
        expect(disabled, isNot(enabled));
        expect(icon.color, disabled);
        expect(_contrast(disabled, background(tester)), greaterThan(3));
      });

      testWidgets('$name $kind: loading spinner is visible', (tester) async {
        await pump(tester, onPressed: () {}, isLoading: true);
        await tester.pump(const Duration(seconds: 1));

        final spinner = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
        expect(_contrast(spinner.color!, background(tester)), greaterThan(3));
      });
    }
  }
}
