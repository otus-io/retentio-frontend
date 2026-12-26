import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/statistics/presentation/statistics_screen.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_menu.dart';

import '../../../helpers/fake_statistics_api_interceptor.dart';
import '../../../helpers/test_wrapper.dart';

void main() {
  setUpAll(setupTestEnvironment);
  tearDownAll(tearDownTestEnvironment);

  for (final imported in [false, true]) {
    testWidgets('opens statistics for this deck (imported: $imported)', (
      tester,
    ) async {
      final interceptor = attachFakeStatisticsApiInterceptor();
      addTearDown(() => detachFakeStatisticsApiInterceptor(interceptor));
      final deck = Deck.fromJson({
        'id': 'deck-1',
        'name': 'Deck 1',
        'fields': ['Front'],
        if (imported) 'source_deck_id': 'src-1',
      });
      await tester.pumpWidget(
        buildTestableWidget(Scaffold(body: DeckMenu(deck: deck))),
      );

      await tester.tap(find.byType(DeckMenu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Statistics'));
      await tester.pumpAndSettle();

      expect(find.byType(StatisticsScreen), findsOneWidget);
      expect(find.text('Cards in Deck 1'), findsOneWidget);
      expect(find.text('Daily activity'), findsOneWidget);
      expect(find.byKey(const Key('statistics_deck_filter')), findsNothing);
    });
  }
}
