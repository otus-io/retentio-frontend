import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/screen/decks/widgets/badged_app_icon_button.dart';

import '../../../helpers/test_wrapper.dart';

void main() {
  testWidgets('BadgedAppIconButton renders tooltip and icon', (tester) async {
    var pressed = false;
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        Scaffold(
          body: BadgedAppIconButton(
            icon: LucideIcons.share2,
            tooltip: 'Publish Deck',
            showBadge: false,
            onPressed: () => pressed = true,
          ),
        ),
      ),
    );

    expect(find.byTooltip('Publish Deck'), findsOneWidget);
    await tester.tap(find.byTooltip('Publish Deck'));
    expect(pressed, isTrue);
  });

  testWidgets('BadgedAppIconButton shows corner dot when badged', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        Scaffold(
          body: BadgedAppIconButton(
            icon: LucideIcons.refreshCw,
            tooltip: 'Check updates',
            showBadge: true,
            onPressed: () {},
          ),
        ),
      ),
    );

    expect(find.byTooltip('Check updates'), findsOneWidget);
    expect(find.byType(Stack), findsWidgets);
    final dots = tester.widgetList<Container>(find.byType(Container)).where((
      c,
    ) {
      final d = c.decoration;
      return d is BoxDecoration && d.shape == BoxShape.circle;
    });
    expect(dots, isNotEmpty);
  });

  testWidgets('the dot sits on the icon corner with a card-colored ring', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        Scaffold(
          body: BadgedAppIconButton(
            icon: LucideIcons.inbox,
            tooltip: 'Inbox',
            showBadge: true,
            onPressed: () {},
          ),
        ),
      ),
    );

    final icon = find.byIcon(LucideIcons.inbox);
    final dot = find.byWidgetPredicate((w) {
      if (w is! Container) return false;
      final decoration = w.decoration;
      return decoration is BoxDecoration && decoration.shape == BoxShape.circle;
    });
    final iconCorner = tester.getRect(icon).topRight;
    expect(tester.getRect(dot).contains(iconCorner), isTrue);

    final border =
        (tester.widget<Container>(dot).decoration! as BoxDecoration).border!
            as Border;
    final scheme = Theme.of(tester.element(icon)).colorScheme;
    expect(border.top.color, scheme.surfaceContainerHighest);
  });
}
