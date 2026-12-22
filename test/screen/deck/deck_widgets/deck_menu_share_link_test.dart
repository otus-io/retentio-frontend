import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/deck/bloc/deck_study_context_cubit.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_menu.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';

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

class _PublishAdapter implements HttpClientAdapter {
  /// When set, responses wait for it to complete.
  Completer<void>? gate;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await gate?.future;
    return _ok();
  }

  ResponseBody _ok() => ResponseBody.fromString(
    jsonEncode({
      'code': 0,
      'msg': 'ok',
      'data': {'published_version': 4},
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

    expect(calls.single['uri'], 'https://www.retentio.app/decks/shared/deck-1');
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

  Future<(DeckStudyContextCubit, _CountingDeckListCubit, _PublishAdapter)>
  pumpUnpublished(WidgetTester tester) async {
    final adapter = _PublishAdapter();
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
    networkDioClient.dio.httpClientAdapter = adapter;
    addTearDown(
      () => networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter(),
    );
    final cubit = DeckStudyContextCubit(
      _deck(publishedVersion: 0, visibility: 'private'),
    );
    addTearDown(cubit.close);
    final deckList = _CountingDeckListCubit();
    addTearDown(deckList.close);
    await tester.pumpWidget(
      buildTestableWidgetWithOverrides(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: cubit),
            BlocProvider<DeckListCubit>.value(value: deckList),
          ],
          child: Scaffold(
            body: BlocBuilder<DeckStudyContextCubit, DeckStudyContextState>(
              builder: (context, state) => DeckMenu(deck: state.deck),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DeckMenu));
    await tester.pumpAndSettle();
    expect(find.text('Share link'), findsNothing);
    await tester.tap(find.text('Publish Deck'));
    await tester.pumpAndSettle();
    return (cubit, deckList, adapter);
  }

  testWidgets('publishing a deck shows the share link right away', (
    tester,
  ) async {
    final (cubit, deckList, _) = await pumpUnpublished(tester);
    final refreshesBefore = deckList.refreshes;

    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();

    expect(cubit.state.deck.publishedVersion, 4);
    expect(cubit.state.deck.visibility, 'public');
    expect(deckList.refreshes, refreshesBefore + 1);
    Navigator.of(tester.element(find.byType(DeckMenu))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DeckMenu));
    await tester.pumpAndSettle();
    expect(find.text('Share link'), findsOneWidget);
  });

  testWidgets('dismissing the sheet mid-publish still updates the deck', (
    tester,
  ) async {
    final (cubit, _, adapter) = await pumpUnpublished(tester);
    adapter.gate = Completer<void>();

    await tester.tap(find.text('Publish'));
    await tester.pump();
    Navigator.of(tester.element(find.byType(DeckMenu))).pop();
    await tester.pumpAndSettle();
    adapter.gate!.complete();
    await tester.pumpAndSettle();

    expect(cubit.state.deck.publishedVersion, 4);
    expect(cubit.state.deck.visibility, 'public');
  });

  testWidgets('a deck screen closed mid-publish still refreshes the list', (
    tester,
  ) async {
    final (cubit, deckList, adapter) = await pumpUnpublished(tester);
    adapter.gate = Completer<void>();

    await tester.tap(find.text('Publish'));
    await tester.pump();
    Navigator.of(tester.element(find.byType(DeckMenu))).pop();
    await tester.pumpAndSettle();
    await tester.runAsync(cubit.close);
    final refreshes = deckList.refreshes;
    adapter.gate!.complete();
    await tester.pumpAndSettle();

    expect(deckList.refreshes, refreshes + 1);
  });
}
