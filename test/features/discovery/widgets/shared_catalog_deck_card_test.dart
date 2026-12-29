import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/widgets/app_icon_button.dart';
import 'package:retentio/widgets/qa_verified_badge.dart';
import 'package:retentio/features/discovery/presentation/widgets/shared_catalog_deck_card.dart';
import 'package:retentio/models/catalog_deck.dart';

import '../../../helpers/test_wrapper.dart';

void main() {
  Widget card({
    required bool verified,
    bool unavailable = false,
    bool favorite = false,
    DateTime? publishedAt,
    int? cardCount,
    String? ownerDisplayName,
    List<String> tagNames = const [],
    String? description,
  }) => buildTestableWidgetWithoutProvider(
    Scaffold(
      body: SharedCatalogDeckCard(
        deck: CatalogDeck(
          id: 'src-1',
          name: 'N5',
          owner: 'alice',
          fields: const ['A', 'B'],
          publishedVersion: 1,
          factCount: 3,
          deckTagNames: tagNames,
          description: description,
          qaVerified: verified,
          publishedAt: publishedAt,
          cardCount: cardCount,
          ownerDisplayName: ownerDisplayName,
        ),
        isFavorite: favorite,
        onFavoriteToggle: () {},
        onTap: () {},
        isUnavailable: unavailable,
      ),
    ),
  );

  testWidgets('shows the QA badge only for verified decks', (tester) async {
    await tester.pumpWidget(card(verified: true));
    expect(find.byType(QaVerifiedBadge), findsOneWidget);
    final nameLeft = tester.getTopLeft(find.text('N5')).dx;
    final badgeLeft = tester.getTopLeft(find.byType(QaVerifiedBadge)).dx;
    expect(badgeLeft - nameLeft, lessThan(120));

    await tester.pumpWidget(card(verified: false));
    expect(find.byType(QaVerifiedBadge), findsNothing);
  });

  testWidgets('dims the name of an unavailable deck', (tester) async {
    await tester.pumpWidget(card(verified: true, unavailable: true));
    final name = tester.widget<Text>(find.text('N5'));
    // Dimmed, but still readable (see theme_contrast_test).
    expect(name.style?.color?.a, closeTo(0.65, 0.01));
  });

  testWidgets('labels the publish time as the last update', (tester) async {
    final now = DateTime.now();
    await tester.pumpWidget(
      card(verified: false, publishedAt: now.subtract(const Duration(days: 3))),
    );
    expect(find.textContaining('Updated 3d ago'), findsOneWidget);

    await tester.pumpWidget(card(verified: false, publishedAt: now));
    expect(find.textContaining('Updated just now'), findsOneWidget);
  });

  testWidgets('shows how many cards an import creates', (tester) async {
    await tester.pumpWidget(card(verified: false, cardCount: 6));
    expect(find.textContaining('6 cards'), findsOneWidget);
    expect(find.textContaining('3 cards'), findsNothing);
  });

  testWidgets('names the author by display name, or @username', (tester) async {
    await tester.pumpWidget(card(verified: false));
    expect(find.text('@alice'), findsOneWidget);

    await tester.pumpWidget(
      card(verified: false, ownerDisplayName: 'Alice T.'),
    );
    expect(find.text('Alice T.'), findsOneWidget);
    expect(find.text('@alice'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Alice T.')), findsOneWidget);
  });

  testWidgets('counts the tags that do not fit', (tester) async {
    await tester.pumpWidget(
      card(verified: false, tagNames: const ['a', 'b', 'c', 'd']),
    );
    final count = tester.widget<Text>(find.text('+2'));
    final scheme = Theme.of(tester.element(find.text('+2'))).colorScheme;
    expect(count.style?.color, scheme.onSurfaceVariant);
  });

  testWidgets('shows the description in the muted color', (tester) async {
    await tester.pumpWidget(card(verified: false, description: 'Basics'));
    final scheme = Theme.of(tester.element(find.text('Basics'))).colorScheme;
    final text = tester.widget<Text>(find.text('Basics'));
    expect(text.style?.color, scheme.onSurfaceVariant);
  });

  testWidgets('dims all secondary text of an unavailable deck', (tester) async {
    Future<void> expectDimmed(Widget widget, List<String> texts) async {
      await tester.pumpWidget(widget);
      for (final text in texts) {
        final color = tester.widget<Text>(find.text(text)).style?.color;
        expect(color?.a, closeTo(0.65, 0.01), reason: text);
      }
    }

    await expectDimmed(
      card(verified: false, unavailable: true, description: 'Basics'),
      ['@alice', 'Basics'],
    );
    await expectDimmed(
      card(verified: false, unavailable: true, tagNames: const ['a', 'b', 'c']),
      ['+1'],
    );
  });

  group('heart animation', () {
    double scale(WidgetTester tester) => tester
        .widget<ScaleTransition>(
          find
              .ancestor(
                of: find.byType(AppIconButton),
                matching: find.byType(ScaleTransition),
              )
              .first,
        )
        .scale
        .value;

    testWidgets('pops once when a deck becomes a favorite', (tester) async {
      await tester.pumpWidget(card(verified: false));
      await tester.pumpWidget(card(verified: false, favorite: true));
      await tester.pump(const Duration(milliseconds: 140));
      expect(scale(tester), greaterThan(1.2));

      await tester.pumpAndSettle();
      expect(scale(tester), closeTo(1, 0.001));

      await tester.pumpWidget(card(verified: false));
      await tester.pump(const Duration(milliseconds: 140));
      expect(scale(tester), closeTo(1, 0.001));
    });

    testWidgets('does not play for a deck that is already a favorite', (
      tester,
    ) async {
      await tester.pumpWidget(card(verified: false, favorite: true));
      await tester.pump(const Duration(milliseconds: 140));
      expect(scale(tester), 1);
    });

    testWidgets('respects reduced motion', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(card(verified: false));
      await tester.pumpWidget(card(verified: false, favorite: true));
      await tester.pump(const Duration(milliseconds: 140));
      expect(scale(tester), 1);
    });
  });

  testWidgets('colors the heart only for a favorite deck', (tester) async {
    Color? heart() =>
        tester.widget<AppIconButton>(find.byType(AppIconButton)).color;

    await tester.pumpWidget(card(verified: false, favorite: true));
    final scheme = Theme.of(tester.element(find.text('N5'))).colorScheme;
    expect(heart(), scheme.error);

    await tester.pumpWidget(card(verified: false));
    expect(heart(), isNot(scheme.error));
  });
}
