import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/screen/decks/widgets/field_tag_chip.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/features/tags/tag_manager_cubit.dart';
import 'package:retentio/features/tags/widgets/tag_chip.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/screen/decks/bloc/deck_create_cubit.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';
import 'package:retentio/screen/decks/widgets/deck_columns_preview.dart';
import 'package:retentio/screen/decks/widgets/deck_create.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:retentio/widgets/number_stepper.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/test_wrapper.dart';

class _FakeTagManagerCubit extends TagManagerCubit {
  _FakeTagManagerCubit([this.tags = const []]);

  /// The user's own tag list.
  final List<Tag> tags;

  @override
  Future<void> loadTags() async {
    emit(state.copyWith(status: TagManagerStatus.loaded, tags: tags));
  }
}

class _FakeDeckListCubit extends DeckListCubit {
  @override
  Future<void> onRefresh() async {}
}

/// Answers every request with a failure that carries no `msg`, the shape a
/// server error can take when nothing explains it.
class _MessagelessFailureAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode({'code': -1}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// An imported deck without tags: answers the deck save and the
/// `description` and `fields/rename` contributions.
class _DescriptionAdapter implements HttpClientAdapter {
  _DescriptionAdapter({required this.sendFails});

  final bool sendFails;
  final List<dynamic> contributionBodies = [];
  final List<dynamic> renameBodies = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    Map<String, dynamic> body = {'code': 0, 'msg': 'ok', 'data': {}};
    if (options.uri.path.endsWith('/contributions/fields/rename')) {
      renameBodies.add(options.data);
      if (sendFails) body = {'code': -1, 'msg': 'Error saving contribution'};
    } else if (options.uri.path.endsWith('/contributions/description')) {
      contributionBodies.add(options.data);
      if (sendFails) body = {'code': -1, 'msg': 'Error saving contribution'};
    } else if (options.method == 'GET' && options.uri.path.endsWith('/tags')) {
      body['data'] = {'tags': []};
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

/// An imported deck with one tag: answers the tag list, the deck save, the
/// tag removal and the `deck-tags` contribution.
class _DeckTagsAdapter implements HttpClientAdapter {
  _DeckTagsAdapter({
    this.sendFails = false,
    this.removeFails = false,
    this.tagNames = const ['Verbs'],
  });

  final bool sendFails;

  /// When true, removing the tag answers a malformed body, which throws.
  final bool removeFails;
  final List<String> tagNames;
  final List<dynamic> contributionBodies = [];
  final List<dynamic> descriptionBodies = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    Map<String, dynamic> body = {'code': 0, 'msg': 'ok', 'data': {}};
    if (path.endsWith('/contributions/deck-tags')) {
      contributionBodies.add(options.data);
      if (sendFails) body = {'code': -1, 'msg': 'Error saving contribution'};
    } else if (path.endsWith('/contributions/description')) {
      descriptionBodies.add(options.data);
    } else if (options.method == 'DELETE' && removeFails) {
      return ResponseBody.fromString(
        jsonEncode(['not', 'a', 'map']),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    } else if (options.method == 'GET' && path.endsWith('/tags')) {
      body['data'] = {
        'tags': [
          for (final (i, name) in tagNames.indexed)
            {'id': 't${i + 1}', 'name': name, 'description': ''},
        ],
      };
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

void main() {
  Widget buildDeckCreateHarness(
    Widget child, {
    Locale locale = const Locale('en'),
    List<Tag> tags = const [],
  }) {
    return buildTestableWidget(
      locale: locale,
      MultiBlocProvider(
        providers: [
          BlocProvider<TagManagerCubit>(
            create: (_) => _FakeTagManagerCubit(tags),
          ),
          BlocProvider<DeckListCubit>(create: (_) => _FakeDeckListCubit()),
          BlocProvider(
            create: (_) => DeckCreateCubit(
              name: '',
              rate: kDeckEditorRateDefault,
              deckId: '',
              cardType: DeckCardType.add,
            ),
          ),
        ],
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  group('DeckCreate', () {
    testWidgets('the rate stepper is 1–1000 and sits below the deck name', (
      tester,
    ) async {
      await tester.pumpWidget(buildDeckCreateHarness(const DeckCreate()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final finder = find.byType(NumberStepper);
      final stepper = tester.widget<NumberStepper>(finder);
      expect((stepper.min, stepper.max, stepper.value), (1, 1000, 30));
      expect(
        tester.getTopLeft(finder).dy,
        greaterThan(tester.getBottomLeft(find.text('Deck Name')).dy),
      );

      await tester.enterText(
        find.descendant(of: finder, matching: find.byType(TextField)),
        '20',
      );
      await tester.pump();
      expect(
        find.text('Introduce a new card every 72 minutes'),
        findsOneWidget,
      );
    });

    testWidgets(
      'shows name, description, two default column inputs, and save button',
      (tester) async {
        await tester.pumpWidget(buildDeckCreateHarness(const DeckCreate()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // 1 name + 1 rate + 2 column fields + 1 description = 5 text fields.
        expect(find.byType(TextField), findsNWidgets(5));
        expect(find.byType(FilledButton), findsOneWidget);
      },
    );

    testWidgets('deletes a field when its remove button is tapped', (
      tester,
    ) async {
      await tester.pumpWidget(buildDeckCreateHarness(const DeckCreate()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Initially: 1 name + 1 rate + 2 field + 1 description TextField.
      expect(find.byType(TextField), findsNWidgets(5));

      // Add one more field so that delete is enabled.
      // Use the localized English text from deckCreateAddField.
      final addFieldButton = find.text('Add a column');
      expect(addFieldButton, findsOneWidget);
      await tester.tap(addFieldButton);
      await tester.pumpAndSettle();

      // Now: 1 name + 1 rate + 3 field + 1 description TextField.
      expect(find.byType(TextField), findsNWidgets(6));
      final textFields = find.byType(TextField);

      // Focus one field first so the delete button becomes visible.
      await tester.tap(textFields.at(2));
      await tester.pumpAndSettle();

      // Tap the remove button for the focused field.
      final removeButtons = find.byTooltip('Remove column header');
      expect(removeButtons, findsWidgets);
      await tester.tap(removeButtons.first);
      await tester.pumpAndSettle();

      // Back to 1 name + 1 rate + 2 field + 1 description TextField (or fewer visible).
      expect(find.byType(TextField).evaluate().length <= 5, isTrue);
    });

    testWidgets('previews the column names under the inputs', (tester) async {
      await tester.pumpWidget(buildDeckCreateHarness(const DeckCreate()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      Finder inPreview(String text) => find.descendant(
        of: find.byType(DeckColumnsPreview),
        matching: find.text(text),
      );
      expect(find.text('e.g. English'), findsOneWidget);
      expect(find.text('e.g. Japanese'), findsOneWidget);
      expect(inPreview('Column 1'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(2), 'Word');
      await tester.pump();
      expect(inPreview('Word'), findsOneWidget);
      expect(inPreview('Column 1'), findsNothing);

      await tester.ensureVisible(find.text('Add a column'));
      await tester.tap(find.text('Add a column'));
      await tester.pumpAndSettle();
      expect(inPreview('Column 3'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(DeckColumnsPreview)).dy,
        greaterThan(tester.getBottomLeft(find.text('Add a column')).dy),
      );
    });

    testWidgets('columns cannot be reordered by dragging', (tester) async {
      await tester.pumpWidget(buildDeckCreateHarness(const DeckCreate()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(2), 'First');
      await tester.enterText(textFields.at(3), 'Second');
      await tester.pump();

      expect(find.byType(ReorderableListView), findsNothing);
      expect(find.byType(ReorderableDelayedDragStartListener), findsNothing);

      final gesture = await tester.startGesture(
        tester.getCenter(textFields.at(3)),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.moveBy(const Offset(0, -180));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(textFields.at(2)).controller!.text,
        'First',
      );
      expect(
        tester.widget<TextField>(textFields.at(3)).controller!.text,
        'Second',
      );
    });

    testWidgets('edit deck has no reorder list or drag handles', (
      tester,
    ) async {
      final deck = Deck.fromJson({
        'id': 'd1',
        'name': 'My deck',
        'stats': {
          'cards_count': 0,
          'facts_count': 0,
          'unseen_cards': 0,
          'due_cards': 0,
        },
        'rate': 20,
        'owner': {'username': 'u', 'email': 'u@e.com'},
        'fields': ['Front', 'Back'],
      });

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
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.byType(ReorderableListView), findsNothing);
      expect(find.byType(ReorderableDelayedDragStartListener), findsNothing);
    });

    testWidgets('an emptied deck name centers its hint in the box', (
      tester,
    ) async {
      final deck = Deck.fromJson({
        'id': 'd1',
        'name': 'My deck',
        'description': 'Seeded summary',
        'rate': 20,
        'owner': {'username': 'u', 'email': 'u@e.com'},
        'fields': ['Front', 'Back'],
      });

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
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final box = find.widgetWithText(TextField, 'My deck');
      expect(box, findsOneWidget);
      await tester.enterText(box, '');
      await tester.pumpAndSettle();

      final hint = find.text('Deck Name');
      final field = find.ancestor(of: hint, matching: find.byType(TextField));
      final offset = tester.getCenter(hint) - tester.getCenter(field);
      expect(offset.dy, moreOrLessEquals(0, epsilon: 1));
      // The hint can span the whole box, so its alignment places the words.
      expect(offset.dx, moreOrLessEquals(0, epsilon: 1));
      expect(
        tester.renderObject<RenderParagraph>(hint).textAlign,
        TextAlign.center,
      );
    });

    testWidgets('edit deck seeds the description field', (tester) async {
      final deck = Deck.fromJson({
        'id': 'd1',
        'name': 'My deck',
        'description': 'Seeded summary',
        'rate': 20,
        'owner': {'username': 'u', 'email': 'u@e.com'},
        'fields': ['Front', 'Back'],
      });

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
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('Seeded summary'), findsOneWidget);
      // Only imports send suggestions, so only they get a note box.
      expect(find.text('Optional message for the author'), findsNothing);
    });

    testWidgets('imported deck lets the importer suggest a description', (
      tester,
    ) async {
      final imported = Deck.fromJson({
        'id': 'd1',
        'name': 'Imported deck',
        'description': 'Author summary',
        'rate': 20,
        'source_deck_id': 'src-1',
        'owner': {'username': 'u', 'email': 'u@e.com'},
        'fields': ['Front', 'Back'],
      });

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
                  name: '',
                  rate: kDeckEditorRateDefault,
                  deckId: '',
                  cardType: DeckCardType.add,
                ),
              ),
            ],
            child: Scaffold(
              body: SingleChildScrollView(child: DeckCreate(deck: imported)),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      final field = find.widgetWithText(TextField, 'Author summary');
      expect(field, findsOneWidget);
      expect(tester.widget<TextField>(field).enabled, isTrue);
      expect(
        find.text(
          "Suggest a better description; it's sent to the author for review",
        ),
        findsOneWidget,
      );
      expect(find.text('Optional message for the author'), findsOneWidget);
    });

    testWidgets('shows validation error when any field name is blank', (
      tester,
    ) async {
      await tester.pumpWidget(buildDeckCreateHarness(const DeckCreate()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final textFields = find.byType(TextField);
      // Order: name, rate, field1, field2, description.
      await tester.enterText(textFields.at(0), 'Japanese');
      await tester.enterText(textFields.at(2), 'Front');
      await tester.enterText(textFields.at(3), '');
      await tester.enterText(textFields.at(4), 'A helpful deck');

      await tester.ensureVisible(find.byType(FilledButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(find.text('Fill in every column header'), findsOneWidget);
    });

    testWidgets('shows validation error when description is blank', (
      tester,
    ) async {
      await tester.pumpWidget(buildDeckCreateHarness(const DeckCreate()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(0), 'Japanese');
      await tester.enterText(textFields.at(2), 'Front');
      await tester.enterText(textFields.at(3), 'Back');
      await tester.enterText(textFields.at(4), '   ');

      await tester.ensureVisible(find.byType(FilledButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(find.text('Please enter a deck description'), findsOneWidget);
    });

    testWidgets('validation errors are localized', (tester) async {
      await tester.pumpWidget(
        buildDeckCreateHarness(const DeckCreate(), locale: const Locale('ja')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(0), 'Japanese');
      await tester.enterText(textFields.at(2), 'Front');
      await tester.enterText(textFields.at(3), '');
      await tester.enterText(textFields.at(4), '説明');

      await tester.ensureVisible(find.byType(FilledButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(find.text('すべての列見出しを入力してください'), findsOneWidget);
      expect(find.text('Fill in every column header'), findsNothing);
    });

    testWidgets('missing deck name error is localized', (tester) async {
      await tester.pumpWidget(
        buildDeckCreateHarness(const DeckCreate(), locale: const Locale('ja')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(2), 'Front');
      await tester.enterText(textFields.at(3), 'Back');

      await tester.ensureVisible(find.byType(FilledButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(find.text('デッキ名を入力してください'), findsOneWidget);
      expect(find.text('Please enter a deck name'), findsNothing);
    });

    testWidgets(
      'a server failure without a message is not blamed on the name',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        networkDioClient.configure(
          baseUrl: 'http://localhost',
          options: BaseOptions(),
        );
        networkDioClient.dio.httpClientAdapter = _MessagelessFailureAdapter();

        await tester.pumpWidget(buildDeckCreateHarness(const DeckCreate()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        final textFields = find.byType(TextField);
        await tester.enterText(textFields.at(0), 'Japanese');
        await tester.enterText(textFields.at(2), 'Front');
        await tester.enterText(textFields.at(3), 'Back');
        await tester.enterText(textFields.at(4), 'A helpful deck');

        await tester.ensureVisible(find.byType(FilledButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();

        expect(find.text('An unexpected error occurred'), findsOneWidget);
        expect(find.text('Please enter a deck name'), findsNothing);
      },
    );

    for (final (name, tagNames) in [
      ('one tag', ['Verbs']),
      ('more tags than fit', [for (var i = 0; i < 12; i++) 'Long tag $i']),
    ]) {
      testWidgets('the add button sits beside the tags with $name', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await setupTestEnvironment();
        addTearDown(() {
          networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter();
          tearDownTestEnvironment();
        });
        networkDioClient.configure(
          baseUrl: 'http://localhost',
          options: BaseOptions(),
        );
        networkDioClient.dio.httpClientAdapter = _DeckTagsAdapter(
          tagNames: tagNames,
        );
        final deck = Deck.fromJson({
          'id': 'tag-row',
          'name': 'My deck',
          'rate': 20,
          'owner': {'username': 'u', 'email': 'u@e.com'},
          'fields': ['Front', 'Back'],
        });
        await tester.pumpWidget(buildDeckCreateHarness(DeckCreate(deck: deck)));
        await tester.pumpAndSettle();

        final chips = tester.getRect(find.byType(TagChipRow));
        final add = tester.getRect(find.widgetWithText(TextButton, 'Tag'));
        expect(add.left, chips.right);
        expect(add.center.dy, moreOrLessEquals(chips.center.dy, epsilon: 1));
        expect(add.right, lessThanOrEqualTo(320));
        expect(find.byIcon(LucideIcons.tag), findsNothing);
      });
    }

    group('imported deck tag changes', () {
      Future<_DeckTagsAdapter> removeTagAndSave(
        WidgetTester tester, {
        required bool sendFails,
        bool removeFails = false,
        String? description,
      }) async {
        // An earlier test may have left its own adapter on the shared client.
        networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter();
        await setupTestEnvironment();
        addTearDown(() {
          networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter();
          tearDownTestEnvironment();
        });
        networkDioClient.configure(
          baseUrl: 'http://localhost',
          options: BaseOptions(),
        );
        final adapter = _DeckTagsAdapter(
          sendFails: sendFails,
          removeFails: removeFails,
        );
        networkDioClient.dio.httpClientAdapter = adapter;
        final imported = Deck.fromJson({
          'id': 'imp-tags-${sendFails ? 'unsent' : 'sent'}',
          'name': 'Imported deck',
          'description': 'Author summary',
          'rate': 20,
          'source_deck_id': 'src-1',
          'owner': {'username': 'u', 'email': 'u@e.com'},
          'fields': ['Front', 'Back'],
        });

        // An import's tags are also in the importer's own tag list.
        await tester.pumpWidget(
          buildDeckCreateHarness(
            DeckCreate(deck: imported),
            tags: [Tag(id: 't1', name: 'Verbs', description: '')],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Verbs'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pump();
        if (description != null) {
          await tester.enterText(
            find.widgetWithText(TextField, 'Author summary'),
            description,
          );
        }
        await tester.ensureVisible(find.byType(FilledButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
        return adapter;
      }

      testWidgets('a removed tag is sent to the author', (tester) async {
        final adapter = await removeTagAndSave(tester, sendFails: false);

        expect(adapter.contributionBodies, hasLength(1));
        expect((adapter.contributionBodies.single as Map)['remove_tags'], [
          'Verbs',
        ]);
        expect(find.text('Deck tags sent to the author'), findsOneWidget);
        AppToast.dismiss();
        await tester.pumpAndSettle();
      });

      testWidgets('a failed tag sync still sends the description', (
        tester,
      ) async {
        final adapter = await removeTagAndSave(
          tester,
          sendFails: false,
          removeFails: true,
          description: 'Everyday verbs',
        );

        expect(adapter.descriptionBodies.single, {
          'proposed_description': 'Everyday verbs',
        });
        expect(adapter.contributionBodies, isEmpty);
        // The editor stays open on the tag error.
        expect(find.byType(DeckCreate), findsOneWidget);
        AppToast.dismiss();
        await tester.pumpAndSettle();
      });

      testWidgets('a failed send says the change is saved but unsent', (
        tester,
      ) async {
        await removeTagAndSave(tester, sendFails: true);

        expect(
          find.textContaining("Couldn't send them to the author yet"),
          findsOneWidget,
        );
        AppToast.dismiss();
        await tester.pumpAndSettle();
      });
    });

    group('imported deck description', () {
      /// Opens the editor in a route, types [text] and saves. Returns the
      /// adapter and the value the editor popped.
      Future<
        (
          _DescriptionAdapter,
          (String, String, List<String>, List<String>, int)?,
        )
      >
      editAndSave(
        WidgetTester tester, {
        required String text,
        bool sendFails = false,
        bool imported = true,
        String? firstField,
        String? firstTag,
        String? note,
        List<String> fields = const ['Front', 'Back'],
        bool doubleTap = false,
        Map<String, Object>? prefs,
      }) async {
        networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter();
        await setupTestEnvironment();
        if (prefs != null) SharedPreferences.setMockInitialValues(prefs);
        addTearDown(() {
          networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter();
          tearDownTestEnvironment();
        });
        networkDioClient.configure(
          baseUrl: 'http://localhost',
          options: BaseOptions(),
        );
        final adapter = _DescriptionAdapter(sendFails: sendFails);
        networkDioClient.dio.httpClientAdapter = adapter;
        final deck = Deck.fromJson({
          'id': 'imp-desc-${sendFails ? 'unsent' : 'sent'}',
          'name': 'Imported deck',
          'description': 'Author summary',
          'rate': 20,
          if (imported) 'source_deck_id': 'src-1',
          'owner': {'username': 'u', 'email': 'u@e.com'},
          'fields': fields,
        });

        (String, String, List<String>, List<String>, int)? popped;
        await tester.pumpWidget(
          buildDeckCreateHarness(
            Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  final cubits = (
                    context.read<TagManagerCubit>(),
                    context.read<DeckListCubit>(),
                  );
                  popped = await Navigator.of(context)
                      .push<(String, String, List<String>, List<String>, int)?>(
                        MaterialPageRoute(
                          builder: (_) => MultiBlocProvider(
                            providers: [
                              BlocProvider.value(value: cubits.$1),
                              BlocProvider.value(value: cubits.$2),
                              BlocProvider(
                                create: (_) => DeckCreateCubit(
                                  name: deck.name,
                                  rate: deck.rate,
                                  description: deck.description,
                                  deckId: deck.id,
                                  cardType: DeckCardType.edit,
                                  isImported: imported,
                                ),
                              ),
                            ],
                            child: Scaffold(
                              body: SingleChildScrollView(
                                child: DeckCreate(deck: deck),
                              ),
                            ),
                          ),
                        ),
                      );
                },
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Author summary'),
          text,
        );
        if (firstField != null) {
          await tester.enterText(
            find.widgetWithText(TextField, 'Front'),
            firstField,
          );
        }
        if (firstTag != null) {
          tester
                  .widget<FieldTagChip>(find.byType(FieldTagChip).first)
                  .controller
                  .text =
              firstTag;
        }
        if (note != null) {
          await tester.enterText(
            find.widgetWithText(TextField, 'Optional message for the author'),
            note,
          );
        }
        await tester.ensureVisible(find.byType(FilledButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(FilledButton));
        if (doubleTap) {
          await tester.pump();
          await tester.tap(find.byType(FilledButton), warnIfMissed: false);
        }
        await tester.pumpAndSettle();
        return (adapter, popped);
      }

      testWidgets('a changed description is sent to the author', (
        tester,
      ) async {
        final (adapter, popped) = await editAndSave(
          tester,
          text: '  Everyday verbs  ',
        );

        expect(adapter.contributionBodies.single, {
          'proposed_description': 'Everyday verbs',
        });
        expect(
          find.text('Description suggestion sent to the author'),
          findsOneWidget,
        );
        // The deck keeps the author's text until they accept.
        expect(popped?.$1, 'Imported deck');
        expect(popped?.$2, 'Author summary');
        expect(popped?.$3, isEmpty);
        // Imports cannot edit columns, so theirs stay as they were.
        expect(popped?.$4, ['Front', 'Back']);
        AppToast.dismiss();
        await tester.pumpAndSettle();
      });

      testWidgets('a second tap during a save sends nothing more', (
        tester,
      ) async {
        final (adapter, _) = await editAndSave(
          tester,
          text: 'Everyday verbs',
          doubleTap: true,
        );

        expect(adapter.contributionBodies, hasLength(1));
        AppToast.dismiss();
        await tester.pumpAndSettle();
      });

      testWidgets('a failed send says the suggestion is unsent', (
        tester,
      ) async {
        await editAndSave(tester, text: 'Everyday verbs', sendFails: true);

        expect(
          find.textContaining("Couldn't send your description suggestion"),
          findsOneWidget,
        );
        AppToast.dismiss();
        await tester.pumpAndSettle();
      });

      testWidgets('a renamed field is sent to the author', (tester) async {
        final (adapter, _) = await editAndSave(
          tester,
          text: 'Author summary',
          firstField: ' Word ',
        );

        expect(adapter.contributionBodies, isEmpty);
        expect(adapter.renameBodies.single, {
          'proposed_fields': ['Word', 'Back'],
        });
        expect(
          find.text('Column suggestion sent to the author'),
          findsOneWidget,
        );
        AppToast.dismiss();
        await tester.pumpAndSettle();
      });

      testWidgets('a changed tag alone is suggested to the author', (
        tester,
      ) async {
        final (adapter, _) = await editAndSave(
          tester,
          text: 'Author summary',
          firstTag: 'ja',
        );

        expect(adapter.renameBodies.single, {
          'proposed_fields': ['Front', 'Back'],
          'proposed_field_tags': ['ja', ''],
        });
        AppToast.dismiss();
        await tester.pumpAndSettle();
      });

      testWidgets('the note goes with each suggestion', (tester) async {
        final (adapter, _) = await editAndSave(
          tester,
          text: 'Everyday verbs',
          firstField: 'Word',
          note: '  Clearer for beginners  ',
        );

        expect(adapter.contributionBodies.single, {
          'proposed_description': 'Everyday verbs',
          'message': 'Clearer for beginners',
        });
        expect(adapter.renameBodies.single, {
          'proposed_fields': ['Word', 'Back'],
          'message': 'Clearer for beginners',
        });
        AppToast.dismiss();
        await tester.pumpAndSettle();
      });

      testWidgets('a failed rename says the suggestion is unsent', (
        tester,
      ) async {
        await editAndSave(
          tester,
          text: 'Author summary',
          firstField: 'Word',
          sendFails: true,
        );

        expect(
          find.textContaining("Couldn't send your column suggestion"),
          findsOneWidget,
        );
        AppToast.dismiss();
        await tester.pumpAndSettle();
      });

      testWidgets('a suggestion that cannot be staged keeps the editor open', (
        tester,
      ) async {
        final (adapter, popped) = await editAndSave(
          tester,
          text: 'Everyday verbs',
          // A pending outbox entry of the wrong type makes staging throw.
          prefs: {'retentio_pending_contribs_v2:imp-desc-sent': 1},
        );

        expect(adapter.contributionBodies, isEmpty);
        expect(popped, isNull);
        expect(find.byType(DeckCreate), findsOneWidget);
        expect(find.textContaining('is not a subtype'), findsOneWidget);
      });

      testWidgets('an own deck saves its description directly', (tester) async {
        final (adapter, popped) = await editAndSave(
          tester,
          text: 'Everyday verbs',
          imported: false,
        );

        expect(adapter.contributionBodies, isEmpty);
        expect(popped?.$1, 'Imported deck');
        expect(popped?.$2, 'Everyday verbs');
        expect(popped?.$3, isEmpty);
        // Imports cannot edit columns, so theirs stay as they were.
        expect(popped?.$4, ['Front', 'Back']);
      });

      testWidgets('an unchanged or blank description sends nothing', (
        tester,
      ) async {
        final (unchanged, _) = await editAndSave(
          tester,
          text: 'Author summary ',
        );
        expect(unchanged.contributionBodies, isEmpty);
        expect(unchanged.renameBodies, isEmpty);

        final (spaced, _) = await editAndSave(
          tester,
          text: 'Author summary',
          fields: const ['Front ', 'Back'],
        );
        expect(spaced.renameBodies, isEmpty);

        final (blank, _) = await editAndSave(tester, text: '   ');
        expect(blank.contributionBodies, isEmpty);
        // Clearing the description is not a suggestion; say so.
        expect(find.text('Please enter a deck description'), findsOneWidget);
        AppToast.dismiss();
        await tester.pumpAndSettle();
      });
    });
  });
}
