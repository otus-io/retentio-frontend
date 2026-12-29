import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/theme/app_theme.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/widgets/qa_verified_badge.dart';

import '../helpers/test_wrapper.dart';

void main() {
  testWidgets('shows a labelled check at the requested size', (tester) async {
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        const Scaffold(body: QaVerifiedBadge(size: 20)),
      ),
    );

    expect(tester.getSize(find.byType(QaVerifiedBadge)), const Size(20, 20));
    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, LucideIcons.check600);
    expect(icon.size, 14);
    expect(find.bySemanticsLabel('Fully QA-verified'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Fully QA-verified')).hint,
      'All cards have been checked by a human.',
    );
  });

  testWidgets('tapping explains what verified means', (tester) async {
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        const Scaffold(body: Center(child: QaVerifiedBadge())),
      ),
    );

    await tester.tap(find.byType(QaVerifiedBadge));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.textContaining('checked by a human', findRichText: true),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
  });

  for (final (name, theme) in [
    ('light', AppTheme.light()),
    ('dark', AppTheme.dark()),
    ('sepia', AppTheme.sepia()),
  ]) {
    testWidgets('is a solid badge that stands out on $name', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          localizationsDelegates: const [AppLocalizations.delegate],
          home: const Scaffold(body: QaVerifiedBadge()),
        ),
      );
      final scheme = theme.colorScheme;
      final box = tester.widget<Container>(
        find.descendant(
          of: find.byType(QaVerifiedBadge),
          matching: find.byType(Container),
        ),
      );
      final fill = (box.decoration! as BoxDecoration).color!;
      final check = tester.widget<Icon>(find.byType(Icon)).color!;
      expect(_contrast(check, fill), greaterThanOrEqualTo(4.5));
      // Cards use surfaceContainerHighest; the deck detail screen uses surface.
      for (final surface in [scheme.surface, scheme.surfaceContainerHighest]) {
        expect(_contrast(fill, surface), greaterThanOrEqualTo(3));
      }
    });
  }
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
