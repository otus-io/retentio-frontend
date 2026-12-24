import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/features/tags/tag_manager_cubit.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/screen/decks/bloc/deck_create_cubit.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';
import 'package:retentio/screen/decks/widgets/deck_create.dart';
import 'package:retentio/services/apis/tag_service.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/test_wrapper.dart';

const _tags = [
  Tag(id: 't1', name: 'Verbs', description: ''),
  Tag(id: 't2', name: 'Nouns', description: ''),
];

class _FakeTagManagerCubit extends TagManagerCubit {
  @override
  Future<void> loadTags() async {
    emit(state.copyWith(status: TagManagerStatus.loaded, tags: _tags));
  }
}

class _FakeDeckListCubit extends DeckListCubit {
  @override
  Future<void> onRefresh() async {}
}

/// Records every write and refuses changes to the tags in [stuckTags].
class _Adapter implements HttpClientAdapter {
  final stuckTags = <String>{};

  /// When true, no suggestion reaches the author.
  bool sendFails = false;

  /// When set, reading the deck's tags or adding one waits for it.
  Completer<void>? tagsGate;
  Completer<void>? tagPutGate;
  final writes = <({String method, String path, dynamic body})>[];

  List<dynamic> bodies(String method, String pathEnd) => [
    for (final w in writes)
      if (w.method == method && w.path.endsWith(pathEnd)) w.body,
  ];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (options.method != 'GET') {
      writes.add((method: options.method, path: path, body: options.data));
    }
    if (options.method == 'GET' && path.endsWith('/tags')) {
      await tagsGate?.future;
    }
    if (options.method == 'PUT') await tagPutGate?.future;
    Object body = {
      'code': 0,
      'msg': 'ok',
      'data': {
        'deck_id': 'd1',
        'facts': <Object>[],
        'tags': [
          for (final t in _tags)
            {'id': t.id, 'name': t.name, 'description': ''},
        ],
      },
    };
    if (options.method != 'GET' && stuckTags.any(path.endsWith) ||
        sendFails && path.contains('/contributions/')) {
      body = {'code': -1, 'msg': 'tag not found'};
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

final _imported = Deck.fromJson({
  'id': 'd1',
  'name': 'Imported deck',
  'description': 'Author summary',
  'rate': 20,
  'source_deck_id': 'src-1',
  'owner': {'username': 'u', 'email': 'u@e.com'},
  'fields': ['Front', 'Back'],
});

void main() {
  late _Adapter adapter;

  setUp(() async {
    await setupTestEnvironment();
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
    networkDioClient.dio.httpClientAdapter = adapter = _Adapter();
  });

  tearDown(() {
    AppToast.dismiss();
    networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter();
    tearDownTestEnvironment();
  });

  Future<void> openEditor(WidgetTester tester, Deck? deck) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      buildTestableWidget(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push<Object?>(
              MaterialPageRoute(
                builder: (_) => MultiBlocProvider(
                  providers: [
                    BlocProvider<TagManagerCubit>(
                      create: (_) => _FakeTagManagerCubit(),
                    ),
                    BlocProvider<DeckListCubit>(
                      create: (_) => _FakeDeckListCubit(),
                    ),
                    BlocProvider(
                      create: (_) => DeckCreateCubit(
                        name: '',
                        rate: kDeckEditorRateDefault,
                        deckId: '',
                        cardType: DeckCardType.add,
                      ),
                    ),
                  ],
                  child: Scaffold(
                    body: SingleChildScrollView(child: DeckCreate(deck: deck)),
                  ),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> tapSave(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    AppToast.dismiss();
    await tester.pumpAndSettle();
  }

  Future<void> removeTag(WidgetTester tester, String name) async {
    final close = find.descendant(
      of: find.ancestor(of: find.text(name), matching: find.byType(Row)).first,
      matching: find.byIcon(Icons.close_rounded),
    );
    await tester.tap(close);
    await tester.pumpAndSettle();
  }

  Future<void> pickTag(WidgetTester tester, String name) async {
    await tester.tap(find.widgetWithText(TextButton, 'Tag'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
    await tester.pump();
    await tester.tap(find.textContaining('Done'));
    await tester.pumpAndSettle();
  }

  testWidgets('saving again sends an author nothing twice', (tester) async {
    adapter.stuckTags.add('t1');
    await openEditor(tester, _imported);
    await removeTag(tester, 'Verbs');
    await removeTag(tester, 'Nouns');
    await tester.enterText(
      find.widgetWithText(TextField, 'Author summary'),
      'Everyday words',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Front'), 'Word');
    await tapSave(tester);

    // The tags wait until all are stored, to go out as one suggestion.
    expect(adapter.bodies('POST', '/contributions/deck-tags'), isEmpty);
    expect(adapter.bodies('POST', '/contributions/description'), hasLength(1));
    expect(
      adapter.bodies('POST', '/contributions/fields/rename'),
      hasLength(1),
    );
    expect(find.byType(DeckCreate), findsOneWidget);

    adapter.stuckTags.clear();
    await tapSave(tester);

    final tagUpdates = adapter.bodies('POST', '/contributions/deck-tags');
    expect(
      (tagUpdates.single as Map)['remove_tags'],
      unorderedEquals(['Verbs', 'Nouns']),
    );
    expect(adapter.bodies('DELETE', '/tags/t2'), hasLength(1));
    expect(adapter.bodies('POST', '/contributions/description'), hasLength(1));
    expect(
      adapter.bodies('POST', '/contributions/fields/rename'),
      hasLength(1),
    );
    expect(find.byType(DeckCreate), findsNothing);
  });

  testWidgets('saving again resends what never reached the author', (
    tester,
  ) async {
    adapter.stuckTags.add('t1');
    adapter.sendFails = true;
    await openEditor(tester, _imported);
    await removeTag(tester, 'Verbs');
    await tester.enterText(
      find.widgetWithText(TextField, 'Author summary'),
      'Everyday words',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Front'), 'Word');
    await tapSave(tester);

    adapter.stuckTags.clear();
    adapter.sendFails = false;
    await tapSave(tester);

    expect(adapter.bodies('POST', '/contributions/deck-tags'), hasLength(1));
    expect(adapter.bodies('POST', '/contributions/description'), hasLength(2));
    expect(
      adapter.bodies('POST', '/contributions/fields/rename'),
      hasLength(2),
    );
    expect(find.byType(DeckCreate), findsNothing);
  });

  testWidgets('closing does not ask about suggestions already sent', (
    tester,
  ) async {
    adapter.stuckTags.add('t1');
    await openEditor(tester, _imported);
    await removeTag(tester, 'Verbs');
    await tester.enterText(
      find.widgetWithText(TextField, 'Author summary'),
      'Everyday words',
    );
    await tapSave(tester);

    // The tag is still an unsaved change.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();

    await pickTag(tester, 'Verbs');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.byType(DeckCreate), findsNothing);
  });

  testWidgets('closing suggests the tags that were stored', (tester) async {
    adapter.stuckTags.add('t1');
    await openEditor(tester, _imported);
    await removeTag(tester, 'Verbs');
    await removeTag(tester, 'Nouns');
    await tester.enterText(
      find.widgetWithText(TextField, 'Optional message for the author'),
      'Not in the course',
    );
    await tapSave(tester);
    expect(adapter.bodies('POST', '/contributions/deck-tags'), isEmpty);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    AppToast.dismiss();
    await tester.pumpAndSettle();

    final tagUpdates = adapter.bodies('POST', '/contributions/deck-tags');
    expect((tagUpdates.single as Map)['remove_tags'], ['Nouns']);
    expect((tagUpdates.single as Map)['message'], 'Not in the course');
    expect(find.byType(DeckCreate), findsNothing);
  });

  testWidgets('closing survives a suggestion that cannot be staged', (
    tester,
  ) async {
    // A pending outbox entry of the wrong type makes staging throw.
    SharedPreferences.setMockInitialValues({
      'retentio_pending_contribs_v2:d1': 1,
    });
    await openEditor(tester, _imported);
    await removeTag(tester, 'Verbs');
    await tapSave(tester);
    expect(adapter.bodies('DELETE', '/tags/t1'), hasLength(1));
    expect(find.byType(DeckCreate), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(DeckCreate), findsNothing);
  });

  testWidgets('a note added before saving again is sent', (tester) async {
    adapter.stuckTags.add('t1');
    await openEditor(tester, _imported);
    await removeTag(tester, 'Verbs');
    await tester.enterText(
      find.widgetWithText(TextField, 'Author summary'),
      'Everyday words',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Front'), 'Word');
    await tapSave(tester);

    await tester.enterText(
      find.widgetWithText(TextField, 'Optional message for the author'),
      'Clearer',
    );
    await tapSave(tester);

    for (final kind in ['description', 'fields/rename']) {
      final sent = adapter.bodies('POST', '/contributions/$kind');
      expect(sent, hasLength(2));
      expect((sent.last as Map)['message'], 'Clearer');
    }
  });

  testWidgets('tags that load after a save hide no change', (tester) async {
    adapter.tagsGate = Completer();
    adapter.tagPutGate = Completer();
    await openEditor(tester, _imported);
    await pickTag(tester, 'Verbs');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pump(const Duration(milliseconds: 100));
    // The deck itself is stored; the spinner stays for the tags.
    expect(adapter.bodies('PUT', '/tags/t1'), hasLength(1));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    adapter.tagsGate!.complete();
    await tester.pump(const Duration(milliseconds: 100));
    adapter.tagPutGate!.complete();
    await tester.pumpAndSettle();
    AppToast.dismiss();
    await tester.pumpAndSettle();

    final tagUpdates = adapter.bodies('POST', '/contributions/deck-tags');
    expect((tagUpdates.single as Map)['add_tags'], ['Verbs']);
  });

  testWidgets('saving a new deck again does not create a second one', (
    tester,
  ) async {
    adapter.stuckTags.add('t1');
    await openEditor(tester, null);
    final fields = find.byType(TextField);
    await tester.enterText(
      find.widgetWithText(TextField, 'Deck Name'),
      'My deck',
    );
    await tester.enterText(fields.last, 'A deck');
    await tester.enterText(fields.at(2), 'Word');
    await tester.enterText(fields.at(3), 'Meaning');
    await pickTag(tester, 'Verbs');
    await tapSave(tester);
    expect(adapter.bodies('POST', '/decks'), hasLength(1));
    expect(find.byType(DeckCreate), findsOneWidget);

    adapter.stuckTags.clear();
    await tapSave(tester);

    expect(adapter.bodies('POST', '/decks'), hasLength(1));
    expect(adapter.bodies('PATCH', '/decks/d1'), hasLength(1));
    expect(adapter.bodies('PUT', '/tags/t1'), hasLength(2));
    expect(find.byType(DeckCreate), findsNothing);
  });

  test('a refused deck tag change is an error', () async {
    adapter.stuckTags.add('t1');
    final refused = throwsA(
      predicate((e) => e.toString().contains('tag not found')),
    );
    await expectLater(TagService.of.addTagToDeck('d1', 't1'), refused);
    await expectLater(TagService.of.removeTagFromDeck('d1', 't1'), refused);
    expect(await TagService.of.addTagToDeck('d1', 't2'), hasLength(2));
  });
}
