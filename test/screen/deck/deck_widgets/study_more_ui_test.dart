import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/screen/deck/deck_view_screen.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_study_card_stage.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/deck_widgets/study_confetti.dart';
import 'package:retentio/screen/deck/deck_widgets/study_done_screen.dart';
import 'package:retentio/screen/deck/deck_widgets/study_more_header.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/widgets/app_button.dart';

import '../../../helpers/card_test_samples.dart';
import '../../../helpers/fake_deck_study_bloc.dart';
import '../../../helpers/test_wrapper.dart';

StudyMore _more({
  int unseen = 34,
  int ahead = 12,
  int seen = 30,
  int deckDue = 0,
  int deckUnseen = 34,
  int nextDueIn = 480,
}) => StudyMore(
  unseen: unseen,
  ahead: ahead,
  seen: seen,
  deckDue: deckDue,
  deckUnseen: deckUnseen,
  nextDueIn: nextDueIn,
);

DeckStudyLoadResult _done([StudyMore? more]) =>
    DeckStudyLoadResult(cardDetail: null, more: more ?? _more());

DeckStudyLoadResult _card(String id, {String? next}) => DeckStudyLoadResult(
  cardDetail: sampleCardDetail(id: id),
  nextCardDetail: next == null ? null : sampleCardDetail(id: next),
);

void main() {
  group('StudyDoneScreen', () {
    late List<Object> taps;

    Future<void> pump(
      WidgetTester tester,
      StudyMore more, {
      int rate = 20,
      bool hasTag = false,
      int load = 1,
      bool isCelebrated = false,
      bool isCardDue = false,
      bool reducedMotion = false,
      Locale locale = const Locale('en'),
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      taps = [];
      await tester.pumpWidget(
        buildTestableWidget(
          locale: locale,
          themeMode: themeMode,
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: reducedMotion),
              child: Scaffold(
                body: StudyDoneScreen(
                  done: StudyDone(
                    more: more,
                    load: load,
                    isCelebrated: isCelebrated,
                    isCardDue: isCardDue,
                  ),
                  name: 'Chapter 3',
                  rate: rate,
                  hasTag: hasTag,
                  onContinue: () => taps.add('continue'),
                  onReview: taps.add,
                  onLearn: taps.add,
                  onStudyDeck: () => taps.add('deck'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> tap(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
    }

    testWidgets('shows the check on a tinted circle', (tester) async {
      await pump(tester, _more());

      final icon = find.byIcon(LucideIcons.circleCheckBig);
      final circle = tester.widget<Container>(
        find.ancestor(of: icon, matching: find.byType(Container)).first,
      );
      final decoration = circle.decoration! as BoxDecoration;
      final scheme = Theme.of(tester.element(icon)).colorScheme;
      expect(decoration.color, scheme.primaryContainer);
      expect(decoration.shape, BoxShape.circle);
    });

    testWidgets('offers every choice', (tester) async {
      await pump(tester, _more(deckDue: 45), hasTag: true);

      expect(find.text('No due cards left in Chapter 3'), findsOneWidget);
      expect(find.text('Next due card in 8 min'), findsOneWidget);
      expect(find.textContaining('Nice work'), findsNothing);
      expect(find.textContaining('every card'), findsNothing);
      expect(find.text('Review again'), findsNothing);
      for (final text in [
        'Keep reviewing',
        'Learn 10 new cards',
        '45 cards are due in the rest of the deck',
      ]) {
        await tap(tester, text);
      }
      expect(taps, [StudyMode.ahead, 10, 'deck']);
    });

    testWidgets('offers another round once everything was reviewed', (
      tester,
    ) async {
      await pump(tester, _more(unseen: 0, ahead: 0, deckUnseen: 50));

      expect(find.text("You've seen every card in Chapter 3"), findsOneWidget);
      expect(find.text('Keep reviewing'), findsNothing);
      expect(find.textContaining('Learn'), findsNothing);
      expect(find.textContaining('rest of the deck'), findsNothing);
      await tap(tester, 'Review again');
      expect(taps, [StudyMode.again]);
    });

    testWidgets('a new deck only offers unseen cards', (tester) async {
      await pump(tester, _more(ahead: 0, seen: 0));
      expect(find.text('Keep reviewing'), findsNothing);
      expect(find.text('Review again'), findsNothing);
      expect(find.text('Learn 10 new cards'), findsOneWidget);
    });

    testWidgets('highlights unseen cards over another round', (tester) async {
      AppButtonVariant variant(String label) => tester
          .widget<AppButton>(find.widgetWithText(AppButton, label))
          .variant;

      await pump(tester, _more(ahead: 0));
      expect(variant('Learn 10 new cards'), AppButtonVariant.primary);
      expect(variant('Review again'), AppButtonVariant.secondary);

      await pump(tester, _more());
      expect(variant('Keep reviewing'), AppButtonVariant.primary);
      expect(variant('Learn 10 new cards'), AppButtonVariant.secondary);

      await pump(tester, _more(unseen: 0, ahead: 0));
      expect(variant('Review again'), AppButtonVariant.primary);

      await pump(tester, _more(ahead: 0, seen: 0));
      expect(variant('Learn 10 new cards'), AppButtonVariant.primary);
    });

    testWidgets('unseen cards elsewhere show once the tag has none', (
      tester,
    ) async {
      const rest = '50 new cards in the rest of the deck';
      await pump(tester, _more(deckUnseen: 50), hasTag: true);
      expect(find.text(rest), findsNothing);
      await pump(tester, _more(unseen: 0, deckUnseen: 50), hasTag: true);
      expect(find.text(rest), findsOneWidget);
      await pump(
        tester,
        _more(unseen: 0, deckUnseen: 50, deckDue: 1),
        hasTag: true,
      );
      expect(find.text(rest), findsNothing);
      expect(
        find.text('1 card is due in the rest of the deck'),
        findsOneWidget,
      );
    });

    testWidgets('the scale ends at the rate or the unseen cards', (
      tester,
    ) async {
      Slider slider() => tester.widget<Slider>(find.byType(Slider));
      await pump(tester, _more());
      expect((slider().value, slider().max), (10, 20));
      await pump(tester, _more(unseen: 7));
      expect((slider().value, slider().max), (7, 7));
      await pump(tester, _more(), rate: 4);
      expect((slider().value, slider().max), (4, 4));
      await pump(tester, _more(unseen: 1));
      expect(find.byType(Slider), findsNothing);
      await tap(tester, 'Learn 1 new card');
      expect(taps, [1]);
    });

    testWidgets('the chosen number survives an update, within the maximum', (
      tester,
    ) async {
      await pump(tester, _more());
      tester.widget<Slider>(find.byType(Slider)).onChanged!(15);
      await tester.pump();
      await pump(tester, _more(unseen: 18), load: 2);
      expect(find.text('Learn 15 new cards'), findsOneWidget);
      await pump(tester, _more(unseen: 12), load: 3);
      expect(find.text('Learn 12 new cards'), findsOneWidget);
    });

    testWidgets('the scale has a name and moves one card per arrow key', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, _more());
      expect(
        tester.getSemantics(find.byType(Slider)),
        isSemantics(label: 'Learn new cards', value: '10 of 20'),
      );
      Focus.of(
        tester.element(
          find
              .descendant(
                of: find.byType(Slider),
                matching: find.byType(CompositedTransformTarget),
              )
              .first,
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('Learn 11 new cards'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('only Continue is left when the countdown ends', (
      tester,
    ) async {
      await pump(tester, _more(nextDueIn: 90), hasTag: true);
      await tester.pump(const Duration(seconds: 40));
      expect(find.text('Next due card in 50 sec'), findsOneWidget);

      // A new answer starts the countdown over.
      await pump(tester, _more(nextDueIn: 90), hasTag: true, load: 2);
      expect(find.text('Next due card in 2 min'), findsOneWidget);

      await tester.pump(const Duration(seconds: 90));
      for (final gone in ['Next due card', 'Keep', 'Learn']) {
        expect(find.textContaining(gone), findsNothing);
      }
      expect(find.textContaining('No due cards'), findsNothing);
      expect(find.text('A card is due in Chapter 3'), findsOneWidget);
      await tap(tester, 'Continue');
      expect(taps, ['continue']);
    });

    testWidgets('a card that became due offers Continue', (tester) async {
      await pump(tester, _more(), isCardDue: true);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('A card is due in Chapter 3'), findsOneWidget);
      expect(find.text('Keep reviewing'), findsNothing);
    });

    testWidgets('celebrates without blocking the buttons', (tester) async {
      await pump(tester, _more(), isCelebrated: true);
      expect(find.text('Nice work!'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(StudyConfetti), findsOneWidget);
      await tap(tester, 'Keep reviewing');
      expect(taps, [StudyMode.ahead]);
      await pump(
        tester,
        _more(),
        isCelebrated: true,
        themeMode: ThemeMode.dark,
      );
      // Ends by itself.
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('reduced motion shows only the line', (tester) async {
      await pump(tester, _more(), isCelebrated: true, reducedMotion: true);
      expect(find.text('Nice work!'), findsOneWidget);
      expect(find.byType(StudyConfetti), findsNothing);
    });

    for (final code in ['zh', 'ja']) {
      testWidgets('is translated to $code', (tester) async {
        await pump(
          tester,
          _more(deckDue: 45),
          hasTag: true,
          isCelebrated: true,
          locale: Locale(code),
        );
        final texts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data!.replaceAll('Chapter 3', ''));
        expect(texts.where(RegExp('[a-z]{4,}').hasMatch), isEmpty);
        expect(find.textContaining('45'), findsOneWidget);
        expect(
          find.textContaining(code == 'zh' ? '8 分钟' : '8 分'),
          findsOneWidget,
        );
        await pump(
          tester,
          _more(unseen: 0, ahead: 0, deckUnseen: 51),
          hasTag: true,
          locale: Locale(code),
        );
        expect(find.textContaining('51'), findsOneWidget);
        expect(find.textContaining('Chapter 3'), findsNWidgets(2));
      });
    }
  });

  group('study screen', () {
    const tags = [
      Tag(id: 't2', name: 'Chapter 2', description: ''),
      Tag(id: 't10', name: 'Chapter 10', description: ''),
    ];
    late FakeDeckStudyBlocHarness harness;

    Future<void> open(
      WidgetTester tester,
      List<DeckStudyLoadResult> results, {
      List<Tag> deckTags = tags,
      Locale locale = const Locale('en'),
    }) async {
      await setupTestEnvironment();
      addTearDown(tearDownTestEnvironment);
      harness = FakeDeckStudyBlocHarness(
        deckId: 'deck-test-1',
        loadResults: results,
        deckTags: deckTags,
      );
      addTearDown(harness.dispose);
      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          locale: locale,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DeckViewScreen(deck: sampleDeck()),
                ),
              ),
              child: const Text('open'),
            ),
          ),
          overrides: [deckStudyBlocProvider.overrideWithValue(harness.bloc)],
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text).last);
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    testWidgets('learns a batch with its own progress', (tester) async {
      await open(tester, [
        _done(),
        _card('a', next: 'b'),
        _card('b', next: 'c'),
        _done(),
      ]);
      expect(find.text('No due cards left in Test deck'), findsOneWidget);
      await tap(tester, 'Learn 10 new cards');
      expect(find.byType(DeckStudyCardStage), findsOneWidget);
      expect(find.text('0 of 10'), findsOneWidget);
      expect(find.text('Due cards'), findsNothing);

      harness.bloc.add(const DeckStudyNextCardRequested());
      await tester.pumpAndSettle();
      expect(find.text('1 of 10'), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.valueColor!.value, AppThemeTokens.verifiedLight);

      await tap(tester, 'Stop');
      expect(find.byType(StudyDoneScreen), findsOneWidget);
      expect(harness.repository.loadModes.last, StudyMode.due);
    });

    testWidgets('Keep reviewing shows no progress', (tester) async {
      await open(tester, [_done(), _card('a')]);
      await tap(tester, 'Keep reviewing');
      expect(find.byType(DeckStudyCardStage), findsOneWidget);
      expect(find.text('Keep reviewing'), findsOneWidget);
      expect(find.text('Stop'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('Review again counts the cards seen, without a bar', (
      tester,
    ) async {
      Future<void> review() async {
        harness.bloc.add(const DeckStudyNextCardRequested());
        await tester.pumpAndSettle();
      }

      await open(tester, [
        _done(_more(ahead: 0, seen: 2)),
        _card('a'),
        _card('b'),
        _card('a'),
      ]);
      await tap(tester, 'Review again');
      expect(find.text('Review again'), findsOneWidget);
      expect(find.text('0 of 2 cards seen'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      await review();
      expect(find.text('1 of 2 cards seen'), findsOneWidget);

      await review();
      expect(find.text("You've been through all 2 cards"), findsOneWidget);
      expect(find.textContaining('cards seen'), findsNothing);
      expect(find.byType(DeckStudyCardStage), findsOneWidget);

      await tap(tester, 'Stop');
      expect(harness.repository.loadModes.last, StudyMode.due);
    });

    for (final (code, one, some, all) in [
      (
        'en',
        '0 of 1 card seen',
        '23 of 200 cards seen',
        "You've been through the only card",
      ),
      ('zh', '已看 0/1 张', '已看 23/200 张', '1 张卡片已全部复习一遍'),
      ('ja', '1 枚中 0 枚を確認', '200 枚中 23 枚を確認', '1 枚すべてを一通り復習しました'),
    ]) {
      testWidgets('the count of Review again fits a small phone in $code', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(320, 600));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        Future<void> pumpHeader(int total, int count) => tester.pumpWidget(
          buildTestableWidgetWithOverrides(
            locale: Locale(code),
            StudyMoreHeader(
              state: DeckStudyState(
                deckId: 'd1',
                mode: StudyMode.again,
                batchSize: total,
                batchReviewed: count,
              ),
              onStop: () {},
            ),
          ),
        );
        for (final (total, count, text) in [
          (1, 0, one),
          (200, 23, some),
          (1, 1, all),
        ]) {
          await pumpHeader(total, count);
          expect(find.text(text), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        await pumpHeader(0, 0);
        expect(find.text(all), findsNothing);
      });
    }

    testWidgets('Continue goes to the due cards', (tester) async {
      await open(tester, [_done(_more(nextDueIn: 5)), _card('a')]);
      await tester.pump(const Duration(seconds: 5));
      await tap(tester, 'Continue');
      expect(find.text('Due cards'), findsOneWidget);
    });

    testWidgets('the rest of the deck clears the tag', (tester) async {
      await open(tester, [_done(_more(deckDue: 4))]);
      harness.bloc.add(const DeckStudyTagFilterChanged('t2'));
      await tester.pumpAndSettle();
      expect(find.text('No due cards left in Chapter 2'), findsOneWidget);
      await tap(tester, '4 cards are due in the rest of the deck');
      expect(harness.repository.loadTagIds, [null, 't2', null]);
    });

    testWidgets('the tag list opens at the current one and refreshes', (
      tester,
    ) async {
      await open(
        tester,
        [_done()],
        deckTags: [
          for (var i = 40; i > 0; i--)
            Tag(id: 't$i', name: 'Chapter $i', description: ''),
        ],
      );
      harness.bloc.add(const DeckStudyTagFilterChanged('t30'));
      await tester.pumpAndSettle();

      harness.repository.loadTags = () async => [
        for (var i = 41; i > 0; i--)
          Tag(id: 't$i', name: 'Chapter $i', description: ''),
      ];

      await tester.tap(find.byKey(const Key('deck_study_tag_filter')));
      await tester.pumpAndSettle();
      Finder tile(int i) => find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Chapter $i'),
      );
      expect(tile(30).hitTestable(), findsOneWidget);
      expect(tile(1).hitTestable(), findsNothing);
      expect(tile(41), findsOneWidget);
      expect(
        tester.getTopLeft(tile(31)).dy,
        greaterThan(tester.getTopLeft(tile(30)).dy),
      );

      // The current tag again only closes the list.
      await tester.tap(tile(30));
      await tester.pumpAndSettle();
      expect(harness.repository.loadTagIds, [null, 't30']);

      await tester.tap(find.byKey(const Key('deck_study_tag_filter')));
      await tester.pumpAndSettle();
      await tester.tap(tile(31));
      await tester.pumpAndSettle();
      expect(harness.repository.loadTagIds, [null, 't30', 't31']);
      expect(harness.repository.loadModes.last, StudyMode.due);
    });

    testWidgets('leaving the app for 12 hours is noticed', (tester) async {
      await open(tester, [_done(), _card('a')]);
      final loads = harness.repository.loadCalls;
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pumpAndSettle();
      expect(harness.repository.loadCalls, loads + 1);
      expect(find.text('Continue'), findsOneWidget);
    });
  });
}
