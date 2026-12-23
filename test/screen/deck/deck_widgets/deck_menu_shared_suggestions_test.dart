import 'dart:async';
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
import 'package:retentio/screen/deck/deck_widgets/deck_inbox_sheet.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_menu.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';
import 'package:retentio/widgets/app_toast.dart';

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
  /// Whether the queue holds one suggestion to accept.
  bool hasItem = false;

  /// When set, an accept is answered only once this completes.
  Completer<void>? acceptGate;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path.endsWith('/accept')) await acceptGate?.future;
    return _answer(options);
  }

  ResponseBody _answer(RequestOptions options) => ResponseBody.fromString(
    jsonEncode({
      'code': 0,
      'msg': 'ok',
      'data': options.path.endsWith('/accept')
          ? {
              'accepted': [{}],
            }
          : {
              'suggestions': true,
              'items': [
                if (hasItem)
                  {
                    'fact_id': 'f1',
                    'label': 'Front',
                    'aspect': 'audio',
                    'kind': 'add',
                    'before': {'audio': false},
                    'after': {'audio': true},
                  },
              ],
            },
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
    Deck deck, {
    bool hasItem = false,
    Completer<void>? acceptGate,
  }) async {
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
    networkDioClient.dio.httpClientAdapter = _EmptyAdapter()
      ..hasItem = hasItem
      ..acceptGate = acceptGate;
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

  for (final accepts in [false, true]) {
    testWidgets(
      'closing the inbox reloads study only after an accept: $accepts',
      (tester) async {
        // Tall enough to show the Accept button.
        tester.view.physicalSize = const Size(800, 4000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final deckList = await openMenu(tester, _deck(), hasItem: accepts);
        await tester.tap(find.text('Inbox'));
        await tester.pumpAndSettle();
        expect(find.byType(DeckInboxSheet), findsOneWidget);

        final before = deckList.refreshes;
        final loadsBefore = study.repository.loadCalls;
        if (accepts) {
          await tester.tap(find.text('Accept'));
          await tester.pumpAndSettle();
          AppToast.dismiss();
          await tester.pump();
        }
        Navigator.of(tester.element(find.byType(DeckInboxSheet))).pop();
        await tester.pumpAndSettle();

        // The list badges may have changed; the study card, which re-downloads
        // the offline copy, only after an accept.
        expect(deckList.refreshes, before + 1);
        expect(study.repository.loadCalls, loadsBefore + (accepts ? 1 : 0));
      },
    );
  }

  testWidgets('an accept that lands after closing refreshes the list again', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final gate = Completer<void>();
    final deckList = await openMenu(
      tester,
      _deck(),
      hasItem: true,
      acceptGate: gate,
    );
    await tester.tap(find.text('Inbox'));
    await tester.pumpAndSettle();

    final before = deckList.refreshes;
    await tester.tap(find.text('Accept'));
    await tester.pump();
    Navigator.of(tester.element(find.byType(DeckInboxSheet))).pop();
    await tester.pumpAndSettle();
    expect(deckList.refreshes, before + 1);

    gate.complete();
    await tester.pumpAndSettle();
    expect(deckList.refreshes, before + 2);
  });

  testWidgets('an imported deck has no inbox item', (tester) async {
    await openMenu(tester, _deck(imported: true));
    expect(find.text('Inbox'), findsNothing);
  });
}
