import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_event.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/screen/deck/bloc/deck_study_context_cubit.dart';
import 'package:retentio/screen/deck/deck_view_screen.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_menu.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_study_tag_filter_bar.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/providers/deck_scope.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/widgets/app_button.dart';

import '../../helpers/card_test_samples.dart';
import '../../helpers/fake_deck_study_bloc.dart';
import '../../helpers/test_wrapper.dart';

Future<void> _selectStudyTagFilter(WidgetTester tester, String tagName) async {
  await tester.tap(find.byKey(const Key('deck_study_tag_filter')));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(of: find.byType(BottomSheet), matching: find.text(tagName)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'all chip is not selected when activeTagId is missing in tags list',
    (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          Scaffold(
            body: DeckStudyTagFilterBar(
              tags: const [Tag(id: 'tag-1', name: 'Grammar', description: '')],
              activeTagId: 'tag-missing',
              onTagSelected: (_) {},
              onOpenList: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'All'),
      );
      expect(chip.selected, isFalse);
    },
  );

  final emptySessionDeck = Deck.fromJson({
    'id': 'deck-study-1',
    'name': 'Empty session',
    'stats': {
      'cards_count': 0,
      'unseen_cards': 0,
      'due_cards': 0,
      'facts_count': 0,
    },
    'rate': 10,
    'owner': {'username': 'u', 'email': 'u@t.com'},
    'fields': ['a', 'b'],
  });

  group('DeckViewScreen', () {
    testWidgets('shows empty deck message when session has no cards', (
      tester,
    ) async {
      await setupTestEnvironment();
      final harness = FakeDeckStudyBlocHarness(
        deckId: emptySessionDeck.id,
        loadResults: const [DeckStudyLoadResult(cardDetail: null)],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: emptySessionDeck),
          overrides: [
            currentDeckProvider.overrideWithValue(emptySessionDeck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('No cards in this deck'), findsOneWidget);
    });

    testWidgets('rebuilds the deck menu when the deck is renamed', (
      tester,
    ) async {
      await setupTestEnvironment();
      final harness = FakeDeckStudyBlocHarness(
        deckId: emptySessionDeck.id,
        loadResults: const [DeckStudyLoadResult(cardDetail: null)],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: emptySessionDeck),
          overrides: [
            currentDeckProvider.overrideWithValue(emptySessionDeck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        tester.widget<DeckMenu>(find.byType(DeckMenu)).deck.name,
        'Empty session',
      );

      final cubit = tester
          .element(find.byType(DeckMenu))
          .read<DeckStudyContextCubit>();
      cubit.updateDeck(emptySessionDeck.copyWith(name: 'Renamed'));
      await tester.pump();
      await tester.pump();

      expect(
        tester.widget<DeckMenu>(find.byType(DeckMenu)).deck.name,
        'Renamed',
      );
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Renamed'),
        ),
        findsOneWidget,
      );

      cubit.updateDeck(
        cubit.state.deck.copyWith(publishedVersion: 2, visibility: 'public'),
      );
      await tester.pump();
      await tester.pump();

      final menuDeck = tester.widget<DeckMenu>(find.byType(DeckMenu)).deck;
      expect(menuDeck.publishedVersion, 2);
      expect(menuDeck.visibility, 'public');

      cubit.updateDeck(cubit.state.deck.copyWith(visibility: 'private'));
      await tester.pump();
      await tester.pump();
      expect(
        tester.widget<DeckMenu>(find.byType(DeckMenu)).deck.visibility,
        'private',
      );

      // A tag edit alone reaches the menu, so the next edit starts from it.
      cubit.updateDeck(cubit.state.deck.copyWith(fieldTags: ['ja', '']));
      await tester.pump();
      await tester.pump();
      expect(tester.widget<DeckMenu>(find.byType(DeckMenu)).deck.fieldTags, [
        'ja',
        '',
      ]);

      // So does a column change on its own.
      cubit.updateDeck(cubit.state.deck.copyWith(fields: ['A', 'B', 'C']));
      await tester.pump();
      await tester.pump();
      expect(tester.widget<DeckMenu>(find.byType(DeckMenu)).deck.fields, [
        'A',
        'B',
        'C',
      ]);
    });

    testWidgets('asks to go online when the deck is not downloaded', (
      tester,
    ) async {
      await setupTestEnvironment();
      final harness = FakeDeckStudyBlocHarness(
        deckId: emptySessionDeck.id,
        loadResults: const [
          DeckStudyLoadResult(cardDetail: null, needsDownload: true),
        ],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: emptySessionDeck),
          overrides: [
            currentDeckProvider.overrideWithValue(emptySessionDeck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.text(
          'Connect to the internet to download this deck for offline study',
        ),
        findsOneWidget,
      );
      expect(find.text('No cards in this deck'), findsNothing);
    });

    testWidgets('retry reloads a deck that needed a download', (tester) async {
      await setupTestEnvironment();
      final harness = FakeDeckStudyBlocHarness(
        deckId: emptySessionDeck.id,
        loadResults: const [
          DeckStudyLoadResult(cardDetail: null, needsDownload: true),
          DeckStudyLoadResult(cardDetail: null),
        ],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: emptySessionDeck),
          overrides: [
            currentDeckProvider.overrideWithValue(emptySessionDeck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final loadsBefore = harness.repository.loadCalls;

      await tester.tap(find.widgetWithText(AppButton, 'Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(harness.repository.loadCalls, loadsBefore + 1);
      expect(
        find.text(
          'Connect to the internet to download this deck for offline study',
        ),
        findsNothing,
      );
      expect(find.text('No cards in this deck'), findsOneWidget);
    });

    testWidgets('retry reloads after the next card failed to load', (
      tester,
    ) async {
      await setupTestEnvironment();
      final harness = FakeDeckStudyBlocHarness(
        deckId: emptySessionDeck.id,
        loadResults: const [
          DeckStudyLoadResult(cardDetail: null, loadFailed: true),
          DeckStudyLoadResult(cardDetail: null),
        ],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: emptySessionDeck),
          overrides: [
            currentDeckProvider.overrideWithValue(emptySessionDeck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Could not load the next card'), findsOneWidget);
      expect(find.text('No cards in this deck'), findsNothing);

      await tester.tap(find.widgetWithText(AppButton, 'Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Could not load the next card'), findsNothing);
      expect(find.text('No cards in this deck'), findsOneWidget);
    });

    testWidgets('a failed load under a tag filter can clear the filter', (
      tester,
    ) async {
      // A phone in landscape: the message must scroll instead of overflowing.
      tester.view.physicalSize = const Size(667, 375);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await setupTestEnvironment();
      final harness = FakeDeckStudyBlocHarness(
        deckId: emptySessionDeck.id,
        deckTags: const [Tag(id: 'tag-1', name: 'Grammar', description: '')],
        loadResults: const [
          DeckStudyLoadResult(cardDetail: null),
          DeckStudyLoadResult(cardDetail: null, loadFailed: true),
          DeckStudyLoadResult(cardDetail: null),
        ],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: emptySessionDeck),
          overrides: [
            currentDeckProvider.overrideWithValue(emptySessionDeck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pump();
      harness.bloc.add(const DeckStudyTagFilterChanged('tag-1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final clearFilter = find.widgetWithText(AppButton, 'Clear filter');
      await tester.ensureVisible(clearFilter);
      await tester.tap(clearFilter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(harness.repository.loadTagIds, [null, 'tag-1', null]);
      expect(find.text('No cards in this deck'), findsOneWidget);
    });

    testWidgets(
      'shows the same empty message when a stocked deck can serve no card',
      (tester) async {
        await setupTestEnvironment();
        // Cards exist but none can be served (e.g. all hidden). Being caught up
        // on reviews never reaches this state — the server keeps serving the
        // most urgent card — so there is no separate caught-up message.
        final deck = sampleDeck(cardsCount: 50);
        final harness = FakeDeckStudyBlocHarness(
          deckId: deck.id,
          loadResults: const [DeckStudyLoadResult(cardDetail: null)],
        );
        addTearDown(() async {
          await harness.dispose();
          tearDownTestEnvironment();
        });

        await tester.pumpWidget(
          buildTestableWidgetWithOverrides(
            DeckViewScreen(deck: deck),
            overrides: [
              currentDeckProvider.overrideWithValue(deck),
              deckStudyBlocProvider.overrideWithValue(harness.bloc),
            ],
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('No cards in this deck'), findsOneWidget);
      },
    );

    testWidgets(
      'keeps showing a study card when session studied count reaches deck total',
      (tester) async {
        await setupTestEnvironment();
        final deck = sampleDeck(cardsCount: 1);
        final harness = FakeDeckStudyBlocHarness(
          deckId: deck.id,
          loadResults: [
            DeckStudyLoadResult(cardDetail: sampleCardDetail()),
            DeckStudyLoadResult(cardDetail: sampleCardDetail()),
          ],
        );
        addTearDown(() async {
          await harness.dispose();
          tearDownTestEnvironment();
        });

        await tester.pumpWidget(
          buildTestableWidgetWithOverrides(
            DeckViewScreen(deck: deck),
            overrides: [
              currentDeckProvider.overrideWithValue(deck),
              deckStudyBlocProvider.overrideWithValue(harness.bloc),
            ],
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Show Answer'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(Slider));
        await tester.pumpAndSettle();

        expect(find.text('All Caught Up!'), findsNothing);
        expect(find.text('Review Again'), findsNothing);
        expect(find.text('Show Answer'), findsOneWidget);
      },
    );

    testWidgets('shows empty tag filter message instead of all caught up', (
      tester,
    ) async {
      await setupTestEnvironment();
      final deck = sampleDeck(cardsCount: 5);
      const grammarTag = Tag(id: 'tag1', name: 'Grammar', description: '');
      final harness = FakeDeckStudyBlocHarness(
        deckId: deck.id,
        deckTags: const [grammarTag],
        loadResults: [
          DeckStudyLoadResult(cardDetail: sampleCardDetail()),
          const DeckStudyLoadResult(cardDetail: null),
        ],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: deck),
          overrides: [
            currentDeckProvider.overrideWithValue(deck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await _selectStudyTagFilter(tester, 'Grammar');
      await tester.pumpAndSettle();

      expect(find.text('No cards with tag "Grammar"'), findsOneWidget);
      expect(find.text('All Caught Up!'), findsNothing);
      expect(find.text('Clear filter'), findsOneWidget);
    });

    testWidgets('dismissing tag filter sheet keeps current selection', (
      tester,
    ) async {
      await setupTestEnvironment();
      final deck = sampleDeck(cardsCount: 5);
      const grammarTag = Tag(id: 'tag1', name: 'Grammar', description: '');
      final harness = FakeDeckStudyBlocHarness(
        deckId: deck.id,
        deckTags: const [grammarTag],
        loadResults: [
          DeckStudyLoadResult(cardDetail: sampleCardDetail()),
          const DeckStudyLoadResult(cardDetail: null),
          const DeckStudyLoadResult(cardDetail: null),
        ],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: deck),
          overrides: [
            currentDeckProvider.overrideWithValue(deck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await _selectStudyTagFilter(tester, 'Grammar');
      await tester.pumpAndSettle();
      final loadsAfterSelect = harness.repository.loadCalls;

      await tester.tap(find.byKey(const Key('deck_study_tag_filter')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(harness.repository.loadCalls, loadsAfterSelect);
      expect(find.text('No cards with tag "Grammar"'), findsOneWidget);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Grammar'))
            .selected,
        isTrue,
      );
    });

    testWidgets('selecting All in tag filter sheet clears active filter', (
      tester,
    ) async {
      await setupTestEnvironment();
      final deck = sampleDeck(cardsCount: 5);
      const grammarTag = Tag(id: 'tag1', name: 'Grammar', description: '');
      final harness = FakeDeckStudyBlocHarness(
        deckId: deck.id,
        deckTags: const [grammarTag],
        loadResults: [
          DeckStudyLoadResult(cardDetail: sampleCardDetail()),
          const DeckStudyLoadResult(cardDetail: null),
          DeckStudyLoadResult(cardDetail: sampleCardDetail()),
        ],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: deck),
          overrides: [
            currentDeckProvider.overrideWithValue(deck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await _selectStudyTagFilter(tester, 'Grammar');
      await tester.pumpAndSettle();
      expect(find.text('No cards with tag "Grammar"'), findsOneWidget);

      await tester.tap(find.byKey(const Key('deck_study_tag_filter')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('All'),
        ),
      );
      await tester.pumpAndSettle();

      expect(harness.repository.loadTagIds, [null, 'tag1', null]);
      expect(find.text('No cards with tag "Grammar"'), findsNothing);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'All'))
            .selected,
        isTrue,
      );
    });

    testWidgets('selecting All still works when search has no matches', (
      tester,
    ) async {
      await setupTestEnvironment();
      final deck = sampleDeck(cardsCount: 5);
      const grammarTag = Tag(id: 'tag1', name: 'Grammar', description: '');
      final harness = FakeDeckStudyBlocHarness(
        deckId: deck.id,
        deckTags: const [grammarTag],
        loadResults: [
          DeckStudyLoadResult(cardDetail: sampleCardDetail()),
          const DeckStudyLoadResult(cardDetail: null),
          DeckStudyLoadResult(cardDetail: sampleCardDetail()),
        ],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: deck),
          overrides: [
            currentDeckProvider.overrideWithValue(deck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await _selectStudyTagFilter(tester, 'Grammar');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('deck_study_tag_filter')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        ),
        'zzz-no-match',
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('All'),
        ),
      );
      await tester.pumpAndSettle();

      expect(harness.repository.loadTagIds, [null, 'tag1', null]);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'All'))
            .selected,
        isTrue,
      );
    });

    testWidgets('shows due count and clearing progress bar', (tester) async {
      await setupTestEnvironment();
      final deck = sampleDeck(cardsCount: 5);
      final harness = FakeDeckStudyBlocHarness(
        deckId: deck.id,
        loadResults: [
          DeckStudyLoadResult(
            cardDetail: sampleCardDetail(),
            refreshedDueCardsCount: 5,
          ),
        ],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: deck),
          overrides: [
            currentDeckProvider.overrideWithValue(deck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Due cards'), findsOneWidget);
      expect(find.text('0/5 (0%)'), findsOneWidget);
      final indicator = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      // At session start, live due == target → 0% cleared.
      expect(indicator.value, 0.0);
      expect(indicator.valueColor!.value, AppThemeTokens.verifiedLight);
    });

    testWidgets(
      'due progress bar fills as live due drops toward frozen target',
      (tester) async {
        await setupTestEnvironment();
        final deck = sampleDeck(cardsCount: 10);
        final harness = FakeDeckStudyBlocHarness(
          deckId: deck.id,
          loadResults: [
            DeckStudyLoadResult(
              cardDetail: sampleCardDetail(),
              refreshedDueCardsCount: 4,
            ),
            DeckStudyLoadResult(
              cardDetail: sampleCardDetail(),
              refreshedDueCardsCount: 1,
            ),
          ],
        );
        addTearDown(() async {
          await harness.dispose();
          tearDownTestEnvironment();
        });

        await tester.pumpWidget(
          buildTestableWidgetWithOverrides(
            DeckViewScreen(deck: deck),
            overrides: [
              currentDeckProvider.overrideWithValue(deck),
              deckStudyBlocProvider.overrideWithValue(harness.bloc),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('0/4 (0%)'), findsOneWidget);
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .value,
          0.0,
        );

        await tester.tap(find.text('Show Answer'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(Slider));
        await tester.pumpAndSettle();

        expect(find.text('3/4 (75%)'), findsOneWidget);
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .value,
          closeTo(0.75, 0.000001),
        );
      },
    );

    testWidgets(
      'due progress bar does not reset when live due spikes above target',
      (tester) async {
        await setupTestEnvironment();
        final deck = sampleDeck(cardsCount: 10);
        final harness = FakeDeckStudyBlocHarness(
          deckId: deck.id,
          loadResults: [
            DeckStudyLoadResult(
              cardDetail: sampleCardDetail(),
              refreshedDueCardsCount: 5,
            ),
            DeckStudyLoadResult(
              cardDetail: sampleCardDetail(),
              refreshedDueCardsCount: 2,
            ),
            DeckStudyLoadResult(
              cardDetail: sampleCardDetail(),
              refreshedDueCardsCount: 7,
            ),
          ],
        );
        addTearDown(() async {
          await harness.dispose();
          tearDownTestEnvironment();
        });

        await tester.pumpWidget(
          buildTestableWidgetWithOverrides(
            DeckViewScreen(deck: deck),
            overrides: [
              currentDeckProvider.overrideWithValue(deck),
              deckStudyBlocProvider.overrideWithValue(harness.bloc),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('0/5 (0%)'), findsOneWidget);

        await tester.tap(find.text('Show Answer'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(Slider));
        await tester.pumpAndSettle();

        // liveDue 5→2 → 3 cleared (liveCleared beats cardsStudied=1).
        expect(find.text('3/5 (60%)'), findsOneWidget);

        await tester.tap(find.text('Show Answer'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(Slider));
        await tester.pumpAndSettle();

        // liveDue spiked to 7 (> target). Without a review-count floor the bar
        // would show 0/5; floor keeps progress from cardsStudied=2.
        expect(find.text('0/5 (0%)'), findsNothing);
        expect(find.text('2/5 (40%)'), findsOneWidget);
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .value,
          closeTo(0.4, 0.000001),
        );
      },
    );

    testWidgets('uses tag-scoped live due for progress when filter is active', (
      tester,
    ) async {
      await setupTestEnvironment();
      final deck = sampleDeck(cardsCount: 2387);
      const grammarTag = Tag(id: 'tag1', name: 'Grammar', description: '');
      final harness = FakeDeckStudyBlocHarness(
        deckId: deck.id,
        deckTags: const [grammarTag],
        loadResults: [
          const DeckStudyLoadResult(
            cardDetail: null,
            refreshedCardsCount: 12,
            refreshedDueCardsCount: 3,
          ),
          DeckStudyLoadResult(
            cardDetail: sampleCardDetail(),
            refreshedCardsCount: 12,
            refreshedDueCardsCount: 3,
          ),
        ],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: deck),
          overrides: [
            currentDeckProvider.overrideWithValue(deck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await _selectStudyTagFilter(tester, 'Grammar');
      await tester.pumpAndSettle();

      expect(find.text('0/3 (0%)'), findsOneWidget);
      expect(find.text('0/2387 (0%)'), findsNothing);
    });

    testWidgets(
      'bottom action follows card side between show answer and the scale',
      (tester) async {
        await setupTestEnvironment();
        final deck = sampleDeck(cardsCount: 2);
        final harness = FakeDeckStudyBlocHarness(
          deckId: deck.id,
          loadResults: [
            DeckStudyLoadResult(cardDetail: sampleCardDetail()),
            DeckStudyLoadResult(cardDetail: sampleCardDetail()),
          ],
        );
        addTearDown(() async {
          await harness.dispose();
          tearDownTestEnvironment();
        });

        await tester.pumpWidget(
          buildTestableWidgetWithOverrides(
            DeckViewScreen(deck: deck),
            overrides: [
              currentDeckProvider.overrideWithValue(deck),
              deckStudyBlocProvider.overrideWithValue(harness.bloc),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Show Answer'), findsOneWidget);
        expect(find.byType(Slider), findsNothing);
        expect(find.text('Hard'), findsNothing);
        expect(find.text('Easy'), findsNothing);

        await tester.tap(find.text('Show Answer'));
        await tester.pumpAndSettle();

        expect(find.text('Show Answer'), findsNothing);
        expect(find.byType(Slider), findsOneWidget);
        expect(find.text('Tap anywhere on the scale'), findsOneWidget);
        expect(find.text('Hard'), findsOneWidget);
        expect(find.text('Easy'), findsOneWidget);

        await tester.tap(find.byType(Slider));
        await tester.pumpAndSettle();

        expect(find.text('Show Answer'), findsOneWidget);
        expect(find.byType(Slider), findsNothing);
        expect(find.text('Hard'), findsNothing);
        expect(find.text('Easy'), findsNothing);
      },
    );
  });
}
