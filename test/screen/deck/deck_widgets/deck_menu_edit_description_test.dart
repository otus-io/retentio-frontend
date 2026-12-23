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

import '../../../helpers/test_wrapper.dart';

class _OkAdapter implements HttpClientAdapter {
  /// When set, a save waits for it.
  Completer<void>? saveGate;

  /// The deck has one tag, and removing it fails.
  bool tagStuck = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    final Object data;
    if (options.method == 'PATCH') {
      await saveGate?.future;
      data = {'deck_id': 'deck-1'};
    } else if (path.contains('tags')) {
      data = {
        'tags': [
          if (tagStuck) {'id': 't1', 'name': 'Verbs', 'description': ''},
        ],
      };
    } else {
      data = {'decks': <Object>[]};
    }
    final failed = tagStuck && options.method == 'DELETE';
    return ResponseBody.fromString(
      // Not a map, which throws.
      jsonEncode(failed ? ['x'] : {'code': 0, 'msg': 'ok', 'data': data}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Deck _deck() => Deck.fromJson({
  'id': 'deck-1',
  'name': 'Deck one',
  'description': 'Old blurb',
  'rate': 30,
  'fields': ['Front', 'Back'],
  'min_interval': 60,
  'def_interval': 300,
  'max_interval': 86400,
});

void main() {
  late DeckStudyContextCubit contextCubit;
  late _OkAdapter adapter;

  setUp(() async {
    await setupTestEnvironment();
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
    networkDioClient.dio.httpClientAdapter = adapter = _OkAdapter();
    contextCubit = DeckStudyContextCubit(_deck());
  });

  tearDown(() {
    networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter();
    tearDownTestEnvironment();
  });

  Future<void> pumpMenu(WidgetTester tester) async {
    await tester.pumpWidget(
      buildTestableWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: contextCubit),
            BlocProvider(create: (_) => DeckListCubit()),
          ],
          child: Scaffold(body: DeckMenu(deck: _deck())),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openEditor(WidgetTester tester) async {
    await tester.tap(find.byType(DeckMenu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Deck'));
    await tester.pumpAndSettle();
  }

  testWidgets('edit save keeps the new description in study context', (
    tester,
  ) async {
    await pumpMenu(tester);
    await openEditor(tester);

    final fields = find.byType(TextField);
    await tester.enterText(fields.last, 'New blurb');
    final save = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(contextCubit.state.deck.name, 'Deck one');
    expect(contextCubit.state.deck.description, 'New blurb');
    expect(find.text('Edit Deck'), findsNothing);
  });

  testWidgets('reopening the editor shows the saved rate and description', (
    tester,
  ) async {
    await pumpMenu(tester);
    await openEditor(tester);

    await tester.tap(find.byTooltip('Increase'));
    await tester.enterText(find.byType(TextField).last, 'New blurb');
    await tester.pump();
    final save = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(contextCubit.state.deck.rate, 31);

    // The deck screen does not rebuild its menu for these two.
    await openEditor(tester);
    expect(find.text('31'), findsOneWidget);
    expect(find.text('New blurb'), findsOneWidget);
  });

  testWidgets('a save keeps a publish that finished meanwhile', (tester) async {
    await pumpMenu(tester);
    await openEditor(tester);
    contextCubit.updateDeck(
      contextCubit.state.deck.copyWith(
        publishedVersion: 3,
        visibility: 'public',
      ),
    );
    await tester.tap(find.byTooltip('Increase'));
    await tester.pump();
    final save = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    final deck = contextCubit.state.deck;
    expect((deck.rate, deck.publishedVersion), (31, 3));
    expect(deck.visibility, 'public');
  });

  testWidgets('leaving the editor keeps the previous description', (
    tester,
  ) async {
    await pumpMenu(tester);
    await openEditor(tester);

    // The same sheet as Create Deck: centered title and a close button.
    expect(tester.getCenter(find.text('Edit Deck')).dx, 400);
    await tester.tap(find.byKey(const Key('sheet_close_button')));
    await tester.pumpAndSettle();

    expect(find.text('Edit Deck'), findsNothing);
    expect(contextCubit.state.deck.description, 'Old blurb');
  });

  final closers = <String, Future<void> Function(WidgetTester)>{
    'the close button': (tester) =>
        tester.tap(find.byKey(const Key('sheet_close_button'))),
    'dragging the header': (tester) => tester.drag(
      find.byKey(const Key('sheet_drag_handle')),
      const Offset(0, 300),
    ),
    'the back button': (tester) => tester.binding.handlePopRoute(),
  };
  for (final MapEntry(key: name, value: close) in closers.entries) {
    testWidgets('$name asks before dropping changes', (tester) async {
      await pumpMenu(tester);
      await openEditor(tester);
      await tester.enterText(find.byType(TextField).last, 'New blurb');

      await close(tester);
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('New blurb'), findsOneWidget);

      await close(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Deck'), findsNothing);
      expect(contextCubit.state.deck.description, 'Old blurb');
    });

    testWidgets('$name closes an unchanged editor at once', (tester) async {
      await pumpMenu(tester);
      await openEditor(tester);
      await close(tester);
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.text('Edit Deck'), findsNothing);
    });
  }

  testWidgets('the editor stays open while a save runs', (tester) async {
    adapter.saveGate = Completer();
    await pumpMenu(tester);
    await openEditor(tester);
    await tester.enterText(find.byType(TextField).last, 'New blurb');
    final save = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pump();

    await tester.tap(find.byKey(const Key('sheet_close_button')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Edit Deck'), findsOneWidget);

    adapter.saveGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Edit Deck'), findsNothing);
    expect(contextCubit.state.deck.description, 'New blurb');
  });

  testWidgets('closing after a half-failed save keeps what was stored', (
    tester,
  ) async {
    adapter.tagStuck = true;
    await pumpMenu(tester);
    await openEditor(tester);
    await tester.tap(find.byTooltip('Increase'));
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    final save = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Edit Deck'), findsOneWidget);

    // Put the tag back: the stored rate is then no unsaved change.
    final addTag = find.widgetWithText(TextButton, 'Tag');
    await tester.ensureVisible(addTag);
    await tester.pumpAndSettle();
    await tester.tap(addTag);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verbs'));
    await tester.pump();
    await tester.tap(find.textContaining('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sheet_close_button')));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Edit Deck'), findsNothing);
    expect(contextCubit.state.deck.rate, 31);
  });
}
