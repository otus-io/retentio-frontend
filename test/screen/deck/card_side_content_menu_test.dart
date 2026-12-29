import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_bloc.dart';
import 'package:retentio/features/tags/tag_manager_cubit.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/screen/deck/card_widgets/card_audio.dart';
import 'package:retentio/screen/deck/card_widgets/card_side_content.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/fact_widgets/fact_edit.dart';
import 'package:retentio/screen/deck/providers/deck_scope.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/card_test_samples.dart';
import '../../helpers/fake_deck_study_bloc.dart';
import '../../helpers/fake_fact_api_interceptor.dart';
import '../../helpers/test_wrapper.dart';

void main() {
  group('CardSideContent menu', () {
    testWidgets('shows Hide, Edit Fact, and Delete entries', (tester) async {
      await setupTestEnvironment();
      final harness = FakeDeckStudyBlocHarness(
        deckId: sampleDeck().id,
        loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          const Scaffold(
            body: SizedBox(
              width: 420,
              height: 420,
              child: CardSideContent(isFront: true),
            ),
          ),
          overrides: [
            currentDeckProvider.overrideWithValue(sampleDeck()),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hello'), findsWidgets);

      await tester.tap(find.byIcon(LucideIcons.ellipsis));
      await tester.pumpAndSettle();

      expect(find.text('Hide Card'), findsOneWidget);
      expect(find.text('Edit Card'), findsOneWidget);
      expect(find.text('Delete Card'), findsOneWidget);
    });

    testWidgets('hide button explains itself until told not to', (
      tester,
    ) async {
      await setupTestEnvironment();
      final harness = FakeDeckStudyBlocHarness(
        deckId: sampleDeck().id,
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
          const Scaffold(
            body: SizedBox(
              width: 420,
              height: 420,
              child: CardSideContent(isFront: true),
            ),
          ),
          overrides: [
            currentDeckProvider.overrideWithValue(sampleDeck()),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final hideButton = find.byTooltip('Hide Card');
      final button = tester.getRect(hideButton);
      expect(button.shortestSide, greaterThanOrEqualTo(44));

      // Cancelling neither hides the card nor remembers the checkbox.
      await tester.tap(hideButton);
      await tester.pumpAndSettle();
      expect(find.text('Hide this card?'), findsOneWidget);
      await tester.tap(find.text("Don't show this again"));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(harness.repository.hideSubmitCalls, 0);

      // Hiding without the checkbox keeps the dialog for next time.
      await tester.tap(hideButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hide Card'));
      await tester.pumpAndSettle();
      expect(harness.repository.hideSubmitCalls, 1);

      await tester.tap(hideButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text("Don't show this again"));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hide Card'));
      await tester.pumpAndSettle();
      expect(harness.repository.hideSubmitCalls, 2);

      // From now on one tap is enough.
      await tester.tap(hideButton);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(harness.repository.hideSubmitCalls, 3);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('skip_hide_card_confirm'), isTrue);
    });

    late FakeFactApiInterceptor api;
    const flagFailed = 'Something went wrong. Please try again later.';

    Future<FakeDeckStudyBlocHarness> pumpMenu(
      WidgetTester tester,
      Deck deck, {
      bool openMenu = true,
      ValueNotifier<bool>? cardShown,
    }) async {
      await setupTestEnvironment();
      final interceptor = api = attachFakeFactApiInterceptor();
      final harness = FakeDeckStudyBlocHarness(
        deckId: deck.id,
        loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
      );
      addTearDown(() async {
        detachFakeFactApiInterceptor(interceptor);
        await harness.dispose();
        tearDownTestEnvironment();
      });
      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          BlocProvider<DeckStudyBloc>.value(
            value: harness.bloc,
            child: Scaffold(
              body: ValueListenableBuilder(
                valueListenable: cardShown ?? ValueNotifier(true),
                builder: (_, shown, _) => SizedBox(
                  width: 420,
                  height: 420,
                  child: shown ? const CardSideContent(isFront: true) : null,
                ),
              ),
            ),
          ),
          overrides: [
            currentDeckProvider.overrideWithValue(deck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();
      if (openMenu) {
        await tester.tap(find.byIcon(LucideIcons.ellipsis));
        await tester.pumpAndSettle();
      }
      return harness;
    }

    testWidgets('menu Hide always asks, and can turn the dialog back on', (
      tester,
    ) async {
      final harness = await pumpMenu(tester, sampleDeck(), openMenu: false);
      SharedPreferences.setMockInitialValues({'skip_hide_card_confirm': true});

      Future<void> openFromMenu() async {
        await tester.tap(find.byIcon(LucideIcons.ellipsis));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hide Card'));
        await tester.pumpAndSettle();
        expect(find.text('Hide this card?'), findsOneWidget);
      }

      bool ticked() =>
          tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value!;

      // The dialog shows although it is turned off, with the box ticked.
      await openFromMenu();
      expect(ticked(), isTrue);
      await tester.tap(find.text('Hide Card'));
      await tester.pumpAndSettle();
      expect(harness.repository.hideSubmitCalls, 1);

      // Unticking sticks even when the card is not hidden.
      await openFromMenu();
      expect(ticked(), isTrue);
      await tester.tap(find.text("Don't show this again"));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(harness.repository.hideSubmitCalls, 1);

      await tester.tap(find.byTooltip('Hide Card'));
      await tester.pumpAndSettle();
      expect(find.text('Hide this card?'), findsOneWidget);
      expect(ticked(), isFalse);
      expect(harness.repository.hideSubmitCalls, 1);
    });

    testWidgets('Delete card confirm calls delete on repository', (
      tester,
    ) async {
      await setupTestEnvironment();
      final harness = FakeDeckStudyBlocHarness(
        deckId: sampleDeck().id,
        loadResults: [
          DeckStudyLoadResult(cardDetail: sampleCardDetail()),
          const DeckStudyLoadResult(cardDetail: null, refreshedCardsCount: 0),
        ],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          const Scaffold(
            body: SizedBox(
              width: 420,
              height: 420,
              child: CardSideContent(isFront: true),
            ),
          ),
          overrides: [
            currentDeckProvider.overrideWithValue(sampleDeck()),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(LucideIcons.ellipsis));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Card').first);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.text('Delete Card').last);
      await tester.pumpAndSettle();

      expect(harness.repository.deleteCalls, 1);
    });

    Future<void> expectFactEditOpen(WidgetTester tester) async {
      expect(find.byType(FactEdit), findsOneWidget);
      final tags = tester
          .element(find.byType(FactEdit))
          .read<TagManagerCubit>();
      expect(tags.deckId, isNotEmpty);
      await tester.pumpAndSettle();
    }

    testWidgets('edit button opens the fact editor in one tap', (tester) async {
      final harness = await pumpMenu(tester, sampleDeck(), openMenu: false);
      await tester.tap(find.byTooltip('Edit Card'));
      await tester.pumpAndSettle();
      await expectFactEditOpen(tester);
      final loadsBefore = harness.repository.loadCalls;
      final saved = tester.widget<FactEdit>(find.byType(FactEdit)).onSaved();
      await tester.pumpAndSettle();
      await saved;
      expect(harness.repository.loadCalls, greaterThan(loadsBefore));
    });

    testWidgets('saved tag changes refresh the study tags', (tester) async {
      final harness = await pumpMenu(tester, sampleDeck(), openMenu: false);
      await tester.tap(find.byTooltip('Edit Card'));
      await tester.pumpAndSettle();
      const added = Tag(id: 't-new', name: 'New', description: '');
      harness.repository
        ..loadTags = (() async => [added])
        ..resyncResult = true;
      final loadsBefore = harness.repository.loadCalls;

      tester.widget<FactEdit>(find.byType(FactEdit)).onTagsSaved!();
      await tester.pumpAndSettle();
      expect(harness.bloc.state.deckTags, [added]);
      expect(harness.repository.resynced, hasLength(1));
      // The card on screen stays: the user may be rating it.
      expect(harness.repository.loadCalls, loadsBefore);
    });

    testWidgets('an edit is saved after the card behind it is gone', (
      tester,
    ) async {
      await setupTestEnvironment();
      final interceptor = attachFakeFactApiInterceptor();
      final harness = FakeDeckStudyBlocHarness(
        deckId: sampleDeck().id,
        loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
      );
      final showsCard = ValueNotifier(true);
      addTearDown(() async {
        showsCard.dispose();
        detachFakeFactApiInterceptor(interceptor);
        await harness.dispose();
        tearDownTestEnvironment();
      });
      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          Scaffold(
            body: ValueListenableBuilder(
              valueListenable: showsCard,
              builder: (_, shows, _) => shows
                  ? const CardSideContent(isFront: true)
                  : const SizedBox.shrink(),
            ),
          ),
          overrides: [
            currentDeckProvider.overrideWithValue(sampleDeck()),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit Card'));
      await tester.pumpAndSettle();
      final loadsBefore = harness.repository.loadCalls;

      showsCard.value = false;
      await tester.pumpAndSettle();
      final saved = tester.widget<FactEdit>(find.byType(FactEdit)).onSaved();
      await tester.pumpAndSettle();
      await saved;

      expect(harness.repository.loadCalls, greaterThan(loadsBefore));
    });

    testWidgets('a card is deleted after a reload removed it from view', (
      tester,
    ) async {
      await setupTestEnvironment();
      final harness = FakeDeckStudyBlocHarness(
        deckId: sampleDeck().id,
        loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
      );
      final showsCard = ValueNotifier(true);
      addTearDown(() async {
        showsCard.dispose();
        await harness.dispose();
        tearDownTestEnvironment();
      });
      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          Scaffold(
            body: ValueListenableBuilder(
              valueListenable: showsCard,
              builder: (_, shows, _) => shows
                  ? const CardSideContent(isFront: true)
                  : const SizedBox.shrink(),
            ),
          ),
          overrides: [
            currentDeckProvider.overrideWithValue(sampleDeck()),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(LucideIcons.ellipsis));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Card').first);
      await tester.pumpAndSettle();

      showsCard.value = false;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Card').last);
      await tester.pumpAndSettle();

      expect(harness.repository.deletedCardIds, [sampleCardDetail().card.id]);
    });

    testWidgets('menu Edit Fact opens the fact editor', (tester) async {
      await pumpMenu(tester, sampleDeck());
      await tester.tap(find.text('Edit Card'));
      await tester.pumpAndSettle();
      await expectFactEditOpen(tester);
    });

    testWidgets('the author flags the card for a recheck', (tester) async {
      final deck = sampleDeck();
      await pumpMenu(tester, deck);
      expect(find.text('Report issue'), findsNothing);
      await tester.tap(find.text('Flag for recheck'));
      await tester.pumpAndSettle();
      expect(api.signOffDeletes, [
        '/api/decks/${deck.id}/facts/${sampleCardDetail().card.factId}'
            '/quality/sign-offs',
      ]);
      expect(find.text('Card is back in Quality Check'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));

      api.signOffDeleteFails = true;
      await tester.tap(find.byIcon(LucideIcons.ellipsis));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Flag for recheck'));
      await tester.pumpAndSettle();
      expect(api.signOffDeletes, hasLength(2));
      expect(find.text('Card is back in Quality Check'), findsNothing);
      expect(find.text(flagFailed), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    for (final fails in [false, true]) {
      final message = fails ? flagFailed : 'Card is back in Quality Check';

      testWidgets('reports a flag after the card has gone (fails: $fails)', (
        tester,
      ) async {
        final shown = ValueNotifier(true);
        await pumpMenu(tester, sampleDeck(), cardShown: shown);
        api.signOffDeleteFails = fails;
        final gate = api.signOffDeleteGate = Completer<void>();
        await tester.tap(find.text('Flag for recheck'));
        await tester.pumpAndSettle();
        expect(api.signOffDeletes, hasLength(1));
        shown.value = false;
        await tester.pumpAndSettle();
        expect(find.byType(CardSideContent), findsNothing);

        gate.complete();
        await tester.pumpAndSettle();
        expect(find.text(message), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
      });

      testWidgets('a flag ending after the page has gone is quiet '
          '(fails: $fails)', (tester) async {
        await pumpMenu(tester, sampleDeck());
        api.signOffDeleteFails = fails;
        final gate = api.signOffDeleteGate = Completer<void>();
        await tester.tap(find.text('Flag for recheck'));
        await tester.pumpAndSettle();
        await tester.pumpWidget(const MaterialApp(home: SizedBox()));

        gate.complete();
        await tester.pumpAndSettle();
        expect(find.text(message), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('importers report instead of flagging', (tester) async {
      await pumpMenu(tester, sampleDeck(sourceDeckId: 'src-1'));
      expect(find.text('Report issue'), findsOneWidget);
      expect(find.text('Flag for recheck'), findsNothing);
    });

    testWidgets('Report issue > Fix it yourself opens the fact editor', (
      tester,
    ) async {
      await pumpMenu(tester, sampleDeck(sourceDeckId: 'src-1'));
      await tester.tap(find.text('Report issue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fix it yourself'));
      await tester.pumpAndSettle();
      await expectFactEditOpen(tester);
    });

    CardDetail detailWith(List<Map<String, String>> items, {int fields = 1}) {
      final side = [
        for (var i = 0; i < fields; i++) {'field': 'Field $i', 'items': items},
      ];
      return CardDetail.fromJson({
        'urgency': 0.5,
        'card': {
          'id': 'card-1',
          'fact_id': 'fact-1',
          'template': [
            [0],
            [1],
          ],
          'front': side,
          'back': side,
        },
      });
    }

    const text = {'type': 'text', 'value': 'Hello'};
    const audio = {'type': 'audio', 'value': 'a.mp3'};

    Future<void> pumpSide(
      WidgetTester tester,
      CardDetail detail, {
      required bool isFront,
    }) async {
      await setupTestEnvironment();
      final harness = FakeDeckStudyBlocHarness(
        deckId: sampleDeck().id,
        loadResults: [DeckStudyLoadResult(cardDetail: detail)],
      );
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });
      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          Scaffold(
            body: SizedBox(
              width: 420,
              height: 420,
              child: StaticCardAudioScope(
                child: CardSideContent(isFront: isFront),
              ),
            ),
          ),
          overrides: [
            currentDeckProvider.overrideWithValue(sampleDeck()),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final isFront in [true, false]) {
      for (final fields in [1, 6]) {
        final side = isFront ? 'front' : 'back';
        testWidgets(
          '$side, $fields field(s): edit, hide and menu sit top right',
          (tester) async {
            await pumpSide(
              tester,
              detailWith([text, audio], fields: fields),
              isFront: isFront,
            );

            final card = tester.getRect(find.byType(CardSideContent));
            final hide = tester.getRect(find.byTooltip('Hide Card'));
            final edit = tester.getRect(find.byTooltip('Edit Card'));
            final menu = tester.getRect(find.byTooltip('Card options'));
            expect(card.right - menu.right, lessThanOrEqualTo(4));
            expect(menu.left - hide.right, inInclusiveRange(0, 8));
            expect(hide.left - edit.right, inInclusiveRange(0, 8));
            expect(
              edit.center.dy,
              moreOrLessEquals(hide.center.dy, epsilon: 1),
            );
            expect(hide.top - card.top, lessThanOrEqualTo(4));
            expect(
              hide.center.dy,
              moreOrLessEquals(menu.center.dy, epsilon: 1),
            );
            // The card's text stays clear of the hide button's tap area.
            expect(
              tester.getTopLeft(find.text('Hello').first).dy,
              greaterThanOrEqualTo(hide.bottom),
            );
          },
        );
      }
    }

    testWidgets('multi-field back: audio icon lines up with column names', (
      tester,
    ) async {
      await pumpSide(
        tester,
        detailWith([text, audio], fields: 2),
        isFront: false,
      );

      expect(
        tester.getTopLeft(find.byIcon(LucideIcons.volume2).first).dx,
        tester
            .getTopLeft(
              find
                  .ancestor(
                    of: find.text('FIELD 0'),
                    matching: find.byType(Row),
                  )
                  .first,
            )
            .dx,
      );
    });
  });
}
