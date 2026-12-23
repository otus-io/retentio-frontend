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
import 'package:retentio/screen/decks/widgets/field_tag_chip.dart';
import 'package:retentio/screen/decks/bloc/deck_create_cubit.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';
import 'package:retentio/screen/decks/widgets/deck_create.dart';
import 'package:retentio/widgets/app_toast.dart';

import '../../helpers/test_wrapper.dart';

class _FakeTagManagerCubit extends TagManagerCubit {
  @override
  Future<void> loadTags() async {
    emit(state.copyWith(status: TagManagerStatus.loaded, tags: const []));
  }
}

class _FakeDeckListCubit extends DeckListCubit {
  @override
  Future<void> onRefresh() async {}
}

/// Records the body of each deck write.
class _WriteAdapter implements HttpClientAdapter {
  final bodies = <Map<String, dynamic>>[];

  /// Answer and query of each facts request.
  List<Object> facts = [];
  final factQueries = <Map<String, String>>[];

  /// The deck carries one tag, and removing it fails: a save that half works.
  bool failTagRemoval = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'PATCH' || options.method == 'POST') {
      final data = options.data;
      if (data is Map) bodies.add(Map<String, dynamic>.from(data));
    }
    if (options.uri.path.endsWith('/facts')) {
      factQueries.add(options.uri.queryParameters);
      return ResponseBody.fromString(
        jsonEncode({
          'code': 0,
          'msg': 'ok',
          'data': {'facts': facts},
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    // A reply the tag service cannot read is what makes that step throw.
    final Object tags = options.method == 'DELETE'
        ? [1]
        : [
            {'id': 't1', 'name': 'verbs'},
          ];
    return ResponseBody.fromString(
      jsonEncode({
        'code': 0,
        'msg': 'ok',
        'data': failTagRemoval ? {'tags': tags} : <String, dynamic>{},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Deck _deck({bool imported = false, List<String>? tags}) => Deck.fromJson({
  'id': 'd1',
  'name': 'My deck',
  'description': 'A deck',
  'rate': 20,
  'owner': {'username': 'u', 'email': 'u@e.com'},
  'fields': ['Front', 'Back'],
  'field_tags': ?tags,
  if (imported) 'source_deck_id': 'src-1',
});

void main() {
  late _WriteAdapter adapter;

  setUp(() async {
    await setupTestEnvironment();
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
    adapter = _WriteAdapter();
    networkDioClient.dio.httpClientAdapter = adapter;
  });

  tearDown(() {
    AppToast.dismiss();
    networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter();
    tearDownTestEnvironment();
  });

  Future<void> pumpEditor(
    WidgetTester tester,
    Deck? deck, {
    bool imported = false,
  }) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      buildTestableWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<TagManagerCubit>(
              create: (_) => _FakeTagManagerCubit(),
            ),
            BlocProvider<DeckListCubit>(create: (_) => _FakeDeckListCubit()),
            BlocProvider(
              create: (_) => DeckCreateCubit(
                name: deck?.name ?? '',
                rate: kDeckEditorRateDefault,
                description: deck?.description ?? '',
                deckId: deck?.id ?? '',
                cardType: deck == null ? DeckCardType.add : DeckCardType.edit,
                isImported: imported,
              ),
            ),
          ],
          child: Scaffold(
            body: SingleChildScrollView(child: DeckCreate(deck: deck)),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  Finder chip(int i) => find.byType(FieldTagChip).at(i);

  String tagOf(WidgetTester tester, int i) =>
      tester.widget<FieldTagChip>(chip(i)).controller.text;

  Future<void> openPicker(WidgetTester tester, int i) async {
    await tester.ensureVisible(chip(i));
    await tester.tap(chip(i));
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, int i, String option) async {
    await openPicker(tester, i);
    await tester.tap(find.text(option));
    await tester.pumpAndSettle();
  }

  final save = find.text('Save');

  Future<void> tapSave(WidgetTester tester) async {
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
  }

  testWidgets('an existing deck previews its first two facts', (tester) async {
    adapter.facts = [
      for (final word in ['one', 'two'])
        {
          'id': word,
          'entries': [
            {'text': word},
            {'text': '$word back'},
          ],
        },
    ];
    await pumpEditor(tester, _deck());

    expect(adapter.factQueries.single, {
      'limit': '2',
      'sort': 'created_at',
      'preview': 'true',
    });
    for (final text in ['one', 'one back', 'two', 'two back']) {
      expect(find.text(text), findsOne);
    }
    expect(find.text('- - -'), findsNothing);
  });

  testWidgets('unreadable facts leave the preview blank', (tester) async {
    adapter.facts = [1];
    await pumpEditor(tester, _deck());
    expect(tester.takeException(), isNull);
    expect(find.text('- - -'), findsNWidgets(4));
  });

  testWidgets('a new deck asks for no facts', (tester) async {
    await pumpEditor(tester, null);
    expect(adapter.factQueries, isEmpty);
    expect(find.text('- - -'), findsNWidgets(4));
  });

  testWidgets('every column shows its tag on its own row', (tester) async {
    await pumpEditor(tester, _deck(tags: ['ja']));
    expect(find.byType(FieldTagChip), findsNWidgets(2));
    expect(find.descendant(of: chip(0), matching: find.text('ja')), findsOne);
    expect(
      find.descendant(of: chip(1), matching: find.text('+ Tag')),
      findsOne,
    );
  });

  testWidgets('saving sends the tag picked for every column', (tester) async {
    await pumpEditor(tester, _deck(tags: ['ja']));
    await pick(tester, 1, 'English');
    await tapSave(tester);

    expect(adapter.bodies.single['field_tags'], ['ja', 'en']);
    expect(adapter.bodies.single['fields'], ['Front', 'Back']);
  });

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField).last, query);
    await tester.pumpAndSettle();
  }

  testWidgets('lists the top languages and finds the rest by search', (
    tester,
  ) async {
    await pumpEditor(tester, _deck());
    await openPicker(tester, 0);
    expect(find.text('Korean · 한국어'), findsNothing);

    // By English name, then by code, then by native name.
    for (final query in ['korea', 'ko', '한국']) {
      await search(tester, query);
      expect(find.text('Korean · 한국어'), findsOne);
    }
    await tester.ensureVisible(find.text('Korean · 한국어'));
    await tester.tap(find.text('Korean · 한국어'));
    await tester.pumpAndSettle();
    expect(tagOf(tester, 0), 'ko');

    // A picked language outside the top ones stays listed.
    await openPicker(tester, 0);
    expect(find.widgetWithText(ListTile, 'Korean · 한국어'), findsOne);
  });

  testWidgets('an unlisted tag can be typed, and a bad one is refused', (
    tester,
  ) async {
    await pumpEditor(tester, _deck());
    await openPicker(tester, 0);
    await search(tester, 'ja_example');
    expect(find.textContaining('Use letters, digits'), findsOne);

    // A language's full name is its listed row, not a new tag.
    await search(tester, 'Korean');
    expect(find.text('Use tag "korean"'), findsNothing);

    await search(tester, ' Th ');
    await tester.ensureVisible(find.text('Use tag "th"'));
    await tester.tap(find.text('Use tag "th"'));
    await tester.pumpAndSettle();
    expect(tagOf(tester, 0), 'th');

    await openPicker(tester, 0);
    expect(find.widgetWithText(ListTile, 'th'), findsOne);
  });

  testWidgets('closing the picker keeps the tag', (tester) async {
    await pumpEditor(tester, _deck(tags: ['ja']));
    await openPicker(tester, 0);
    Navigator.of(tester.element(find.text('No tag'))).pop();
    await tester.pumpAndSettle();
    expect(tagOf(tester, 0), 'ja');
  });

  testWidgets('an untagged deck leaves tags out of the save', (tester) async {
    await pumpEditor(tester, _deck());
    await tapSave(tester);
    expect(adapter.bodies.single.containsKey('field_tags'), isFalse);
  });

  testWidgets('unchanged tags are left out of the save', (tester) async {
    await pumpEditor(tester, _deck(tags: ['ja', '']));
    await tapSave(tester);
    expect(adapter.bodies.single.containsKey('field_tags'), isFalse);
  });

  testWidgets('clearing every tag sends the empty vector', (tester) async {
    await pumpEditor(tester, _deck(tags: ['ja', '']));
    await pick(tester, 0, 'No tag');
    await tapSave(tester);

    expect(adapter.bodies.single['field_tags'], ['', '']);
  });

  testWidgets('an added column gets a tag chip, a removed one loses it', (
    tester,
  ) async {
    await pumpEditor(tester, _deck(tags: ['ja', 'en']));
    await tester.tap(find.text('Add a column'));
    await tester.pumpAndSettle();
    expect(find.byType(FieldTagChip), findsNWidgets(3));

    // An edit only relabels columns, so a column other than the last cannot be
    // removed without mislabelling data.
    final fields = find.byType(TextField);
    await tester.tap(fields.at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove column header').first);
    await tester.pumpAndSettle();
    expect(find.byType(FieldTagChip), findsNWidgets(3));

    // The last one can go, and the tags of the others stay as they were.
    await tester.tap(fields.at(4));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove column header').last);
    await tester.pumpAndSettle();
    expect(find.byType(FieldTagChip), findsNWidgets(2));
    expect(tagOf(tester, 0), 'ja');
    expect(tagOf(tester, 1), 'en');
  });

  testWidgets('a retry compares tags with what the first save stored', (
    tester,
  ) async {
    adapter.failTagRemoval = true;
    await pumpEditor(tester, _deck(tags: ['ja', '']));
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    await pick(tester, 1, 'English');
    await tapSave(tester);
    expect(adapter.bodies.last['field_tags'], ['ja', 'en']);

    // Back to the tags the editor opened with: that is now a change.
    await pick(tester, 1, 'No tag');
    await tapSave(tester);
    expect(adapter.bodies.last['field_tags'], ['ja', '']);
  });

  testWidgets('a disabled chip opens no picker', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      buildTestableWidget(
        Scaffold(body: FieldTagChip(controller: controller, enabled: false)),
      ),
    );
    await tester.tap(find.byType(FieldTagChip));
    await tester.pumpAndSettle();
    expect(find.text('No tag'), findsNothing);
  });

  testWidgets('an imported deck sends no tags', (tester) async {
    await pumpEditor(tester, _deck(imported: true), imported: true);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(adapter.bodies.single, {'rate': 20});
  });

  testWidgets('on a new deck a removed column takes its own tag', (
    tester,
  ) async {
    await pumpEditor(tester, null);
    await tester.tap(find.text('Add a column'));
    await tester.pumpAndSettle();
    await pick(tester, 0, 'Japanese · 日本語');
    await pick(tester, 1, 'English');
    await pick(tester, 2, 'Hindi · हिन्दी');

    await tester.ensureVisible(find.byType(TextField).at(2));
    await tester.tap(find.byType(TextField).at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove column header').first);
    await tester.pumpAndSettle();

    expect(tagOf(tester, 0), 'en');
    expect(tagOf(tester, 1), 'hi');
  });
}
