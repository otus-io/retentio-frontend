import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/deck/bloc/deck_study_context_cubit.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_menu.dart';
import 'package:retentio/screen/deck/deck_widgets/shared_suggestions_sheet.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';

import '../../../helpers/card_test_samples.dart';
import '../../../helpers/fake_deck_study_bloc.dart';
import '../../../helpers/test_wrapper.dart';

Deck _deck({bool imported = false}) => Deck.fromJson({
  'id': 'deck-1',
  'name': 'Deck one',
  'rate': 30,
  'fields': ['Front'],
  'min_interval': 60,
  'def_interval': 300,
  'max_interval': 86400,
  if (imported) 'source_deck_id': 'src-1',
});

class _EmptyAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode({
      'code': 0,
      'msg': 'ok',
      'data': {'suggestions': true, 'items': []},
    }),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

class _CountingDeckListCubit extends DeckListCubit {
  int refreshes = 0;

  @override
  Future<void> onRefresh() async => refreshes++;
}

void main() {
  setUp(setupTestEnvironment);
  tearDown(tearDownTestEnvironment);

  late FakeDeckStudyBlocHarness study;

  Future<_CountingDeckListCubit> openMenu(
    WidgetTester tester,
    Deck deck,
  ) async {
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
    networkDioClient.dio.httpClientAdapter = _EmptyAdapter();
    addTearDown(
      () => networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter(),
    );
    final cubit = DeckStudyContextCubit(deck);
    addTearDown(cubit.close);
    final deckList = _CountingDeckListCubit();
    addTearDown(deckList.close);
    study = FakeDeckStudyBlocHarness(
      deckId: deck.id,
      loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
    );
    addTearDown(study.dispose);
    await tester.pumpWidget(
      buildTestableWidgetWithOverrides(
        overrides: [deckStudyBlocProvider.overrideWithValue(study.bloc)],
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: cubit),
            BlocProvider<DeckListCubit>.value(value: deckList),
          ],
          child: Scaffold(body: DeckMenu(deck: deck)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DeckMenu));
    await tester.pumpAndSettle();
    return deckList;
  }

  testWidgets(
    'an own deck opens the suggestions sheet and refreshes on close',
    (tester) async {
      final deckList = await openMenu(tester, _deck());
      await tester.tap(find.text('Shared suggestions'));
      await tester.pumpAndSettle();
      expect(find.byType(SharedSuggestionsSheet), findsOneWidget);
      expect(find.text('No open suggestions'), findsOneWidget);

      final before = deckList.refreshes;
      final loadsBefore = study.repository.loadCalls;
      Navigator.of(tester.element(find.byType(SharedSuggestionsSheet))).pop();
      await tester.pumpAndSettle();
      expect(deckList.refreshes, before + 1);
      // The card on screen may have changed too, so study reloads it.
      expect(study.repository.loadCalls, loadsBefore + 1);
    },
  );

  testWidgets('an imported deck has no suggestions item', (tester) async {
    await openMenu(tester, _deck(imported: true));
    expect(find.text('Shared suggestions'), findsNothing);
  });
}
