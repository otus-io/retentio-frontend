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
    return ResponseBody.fromString(
      jsonEncode({'code': 0, 'msg': 'ok', 'data': <String, dynamic>{}}),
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

  Future<void> openTags(WidgetTester tester) async {
    await tester.tap(find.text('Match tag (optional)'));
    await tester.pumpAndSettle();
  }

  /// The tag inputs are the ones labelled "Column N" inside the tags tile.
  Finder tagField(int i) => find
      .descendant(
        of: find.byType(ExpansionTile),
        matching: find.byType(TextField),
      )
      .at(i);

  final save = find.text('Save');

  testWidgets('the tags stay collapsed until asked for', (tester) async {
    await pumpEditor(tester, null);
    expect(find.byType(ExpansionTile), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ExpansionTile),
        matching: find.byType(TextField),
      ),
      findsNothing,
    );
    await openTags(tester);
    expect(
      find.descendant(
        of: find.byType(ExpansionTile),
        matching: find.byType(TextField),
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('an edited deck shows its tags by column', (tester) async {
    await pumpEditor(tester, _deck(tags: ['ja']));
    await openTags(tester);
    expect(tester.widget<TextField>(tagField(0)).controller!.text, 'ja');
    expect(tester.widget<TextField>(tagField(1)).controller!.text, '');
  });

  testWidgets('saving sends the tag of every column', (tester) async {
    await pumpEditor(tester, _deck(tags: ['ja']));
    await openTags(tester);
    await tester.enterText(tagField(1), 'en');
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(adapter.bodies.single['field_tags'], ['ja', 'en']);
    expect(adapter.bodies.single['fields'], ['Front', 'Back']);
  });

  testWidgets('an untagged deck leaves tags out of the save', (tester) async {
    await pumpEditor(tester, _deck());
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(adapter.bodies.single.containsKey('field_tags'), isFalse);
  });

  testWidgets('unchanged tags are left out of the save', (tester) async {
    await pumpEditor(tester, _deck(tags: ['ja', '']));
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(adapter.bodies.single.containsKey('field_tags'), isFalse);
  });

  testWidgets('clearing every tag sends the empty vector', (tester) async {
    await pumpEditor(tester, _deck(tags: ['ja', '']));
    await openTags(tester);
    await tester.enterText(tagField(0), '');
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(adapter.bodies.single['field_tags'], ['', '']);
  });

  testWidgets('an added column gets a tag input, a removed one loses it', (
    tester,
  ) async {
    await pumpEditor(tester, _deck(tags: ['ja', 'en']));
    await tester.tap(find.text('Add a new field'));
    await tester.pumpAndSettle();
    await openTags(tester);
    expect(
      find.descendant(
        of: find.byType(ExpansionTile),
        matching: find.byType(TextField),
      ),
      findsNWidgets(3),
    );

    // An edit only relabels columns, so a column other than the last cannot be
    // removed without mislabelling data.
    final fields = find.byType(TextField);
    await tester.tap(fields.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove column header').first);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(ExpansionTile),
        matching: find.byType(TextField),
      ),
      findsNWidgets(3),
    );

    // The last one can go, and the tags of the others stay as they were.
    await tester.tap(fields.at(3));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove column header').last);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(ExpansionTile),
        matching: find.byType(TextField),
      ),
      findsNWidgets(2),
    );
    expect(tester.widget<TextField>(tagField(0)).controller!.text, 'ja');
    expect(tester.widget<TextField>(tagField(1)).controller!.text, 'en');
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
    await tester.tap(find.text('Add a new field'));
    await tester.pumpAndSettle();
    await openTags(tester);
    await tester.enterText(tagField(0), 'ja');
    await tester.enterText(tagField(1), 'en');
    await tester.enterText(tagField(2), 'zh');

    await tester.tap(find.byType(TextField).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove column header').first);
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(tagField(0)).controller!.text, 'en');
    expect(tester.widget<TextField>(tagField(1)).controller!.text, 'zh');
  });
}
