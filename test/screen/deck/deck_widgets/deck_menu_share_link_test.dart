import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_menu.dart';

import '../../../helpers/share_channel_mock.dart';
import '../../../helpers/test_wrapper.dart';

Deck _deck({
  int publishedVersion = 1,
  String visibility = 'public',
  bool imported = false,
}) => Deck.fromJson({
  'id': 'deck-1',
  'name': 'Deck one',
  'rate': 30,
  'fields': ['Front'],
  'min_interval': 60,
  'def_interval': 300,
  'max_interval': 86400,
  'published_version': publishedVersion,
  'visibility': visibility,
  if (imported) 'source_deck_id': 'src-1',
});

void main() {
  setUp(setupTestEnvironment);
  tearDown(tearDownTestEnvironment);

  Future<void> openMenu(WidgetTester tester, Deck deck) async {
    await tester.pumpWidget(
      buildTestableWidgetWithOverrides(Scaffold(body: DeckMenu(deck: deck))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DeckMenu));
    await tester.pumpAndSettle();
  }

  testWidgets('public published deck shares its web link', (tester) async {
    final calls = mockShareChannel();
    await openMenu(tester, _deck());

    await tester.tap(find.text('Share link'));
    await tester.pumpAndSettle();

    expect(calls.single['uri'], 'https://web.retentio.app/decks/shared/deck-1');
  });

  testWidgets('hides share link for private, unpublished or imported decks', (
    tester,
  ) async {
    for (final deck in [
      _deck(visibility: 'private'),
      _deck(publishedVersion: 0),
      _deck(imported: true),
    ]) {
      await openMenu(tester, deck);
      expect(find.text('Share link'), findsNothing);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
    }
  });
}
