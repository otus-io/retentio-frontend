import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/screen/deck/deck_widgets/card_list_sheets.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_menu.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/widgets/app_toast.dart';

import '../../../helpers/card_test_samples.dart';
import '../../../helpers/fake_deck_study_bloc.dart';
import '../../../helpers/test_wrapper.dart';

CardSlot _slot(String type, String value) => CardSlot(
  field: '',
  items: [Item(type: type, value: value)],
);

Card _card(
  String id,
  String front, {
  bool hidden = false,
  int last = 1,
  int due = 2,
}) => sampleCardDetail(id: id).card.copyWith(
  front: [front.isEmpty ? _slot('audio', 'a1') : _slot('text', front)],
  back: [_slot('text', '$front-back')],
  hidden: hidden,
  lastReview: last,
  dueDate: due,
);

class _ReadOnlyLog extends RecentReviewLog {
  const _ReadOnlyLog();

  @override
  Future<void> update(String deckId, RecentReview review) =>
      throw StateError('disk full');
}

void main() {
  const log = RecentReviewLog();
  final deck = sampleDeck();
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  late FakeDeckStudyBlocHarness harness;

  setUp(setupTestEnvironment);
  tearDown(() {
    AppToast.dismiss();
    tearDownTestEnvironment();
  });

  RecentReview review(String id, {int ago = 120}) => RecentReview(
    cardId: id,
    reviewedAt: now - ago,
    interval: 86400,
    lastReviewBefore: now - ago - 86400,
    dueDateBefore: now - ago,
  );
  Card reviewed(String id, {int ago = 120}) =>
      _card(id, id, last: now - ago, due: now - ago + 86400);

  Future<void> open(WidgetTester tester, String item) async {
    await tester.pumpWidget(
      buildTestableWidget(
        RepositoryProvider<DeckStudyRepository>.value(
          value: harness.repository,
          child: BlocProvider<DeckStudyBloc>.value(
            value: harness.bloc,
            child: Scaffold(body: DeckMenu(deck: deck)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DeckMenu));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpAndSettle();
  }

  void study(List<DeckStudyLoadResult> loads) {
    harness = FakeDeckStudyBlocHarness(deckId: deck.id, loadResults: loads);
    addTearDown(harness.dispose);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('sheet_close_button')));
    await tester.pumpAndSettle();
  }

  group('hidden cards', () {
    testWidgets('lists them by front and unhides one', (tester) async {
      study([const DeckStudyLoadResult(cardDetail: null)]);
      harness.repository.cards = () async => [
        _card('y', 'yawn', hidden: true),
        _card('a', 'abandon', hidden: true),
        _card('v', 'visible'),
        _card('m', '', hidden: true),
      ];
      await open(tester, 'Hidden cards');

      expect(find.text('visible'), findsNothing);
      expect(find.text('Audio · -back'), findsOneWidget);
      expect(find.text('abandon-back'), findsNothing);
      expect(
        tester.getTopLeft(find.text('abandon')).dy,
        lessThan(tester.getTopLeft(find.text('yawn')).dy),
      );

      await tester.tap(find.text('Unhide').first);
      await tester.pumpAndSettle();
      final request = harness.repository.submitRequests.single;
      expect((request.cardId, request.hidden), ('a', false));
      expect(find.text('abandon'), findsNothing);

      // Nothing was left to study, so the unhidden card may be due now.
      expect(harness.repository.loadModes.last, StudyMode.due);
      expect(harness.repository.loadCalls, 2);
    });

    testWidgets('the card on screen stays after a change', (tester) async {
      study([DeckStudyLoadResult(cardDetail: sampleCardDetail())]);
      harness.repository.cards = () async => [_card('a', 'x', hidden: true)];
      await open(tester, 'Hidden cards');
      await tester.tap(find.text('Unhide'));
      await tester.pumpAndSettle();
      expect(find.text('No hidden cards'), findsOneWidget);

      await close(tester);
      expect(harness.bloc.state.cardDetail?.card.id, 'card-test-1');
    });

    testWidgets('a result after closing is still handled', (tester) async {
      study([const DeckStudyLoadResult(cardDetail: null)]);
      harness.repository.cards = () async => [_card('a', 'x', hidden: true)];
      for (final saved in [true, false]) {
        final answer = Completer<bool>();
        harness.repository.submitAnswer = answer.future;
        await open(tester, 'Hidden cards');
        final loads = harness.repository.loadCalls;
        await tester.tap(find.text('Unhide'));
        await tester.pump();
        await close(tester);
        answer.complete(saved);
        await tester.pump();
        await tester.pump();

        expect(harness.repository.loadCalls, saved ? loads + 1 : loads);
        expect(
          find.text('Could not save the change. Please try again.'),
          saved ? findsNothing : findsOneWidget,
        );
      }
      await tester.pumpAndSettle(const Duration(seconds: 3));
    });

    testWidgets('a side without text names its media', (tester) async {
      study([const DeckStudyLoadResult(cardDetail: null)]);
      harness.repository.cards = () async => [
        _card('a', '', hidden: true).copyWith(
          front: [_slot('video', 'v1'), _slot('image', 'i1')],
          back: [_slot('audio', 'a1')],
        ),
        _card('b', '', hidden: true).copyWith(front: [], back: []),
      ];
      await open(tester, 'Hidden cards');
      expect(find.text('Image · Video'), findsOneWidget);
      expect(find.text('—'), findsOneWidget, reason: 'nothing was loaded');
    });

    testWidgets('the back tells cards with the same front apart', (
      tester,
    ) async {
      study([const DeckStudyLoadResult(cardDetail: null)]);
      Card bank(String id, String back) =>
          _card(id, 'bank', hidden: true).copyWith(back: [_slot('text', back)]);
      harness.repository.cards = () async => [
        bank('a', 'money'),
        bank('b', 'river'),
        _card('c', 'abandon', hidden: true),
      ];
      await open(tester, 'Hidden cards');
      expect(find.text('bank'), findsNWidgets(2));
      expect(find.text('money'), findsOneWidget);
      expect(find.text('river'), findsOneWidget);
      expect(find.text('abandon-back'), findsNothing);
    });

    testWidgets('furigana markup is shown as text', (tester) async {
      study([const DeckStudyLoadResult(cardDetail: null)]);
      harness.repository.cards = () async => [
        _card('a', '[[漢字|かんじ]]を', hidden: true),
      ];
      await open(tester, 'Hidden cards');
      expect(find.text('漢字を'), findsOneWidget);
    });

    testWidgets('a card that could not be unhidden comes back', (tester) async {
      study([const DeckStudyLoadResult(cardDetail: null)]);
      harness.repository
        ..submitShouldSucceed = false
        ..cards = () async => [_card('a', 'abandon', hidden: true)];
      await open(tester, 'Hidden cards');
      await tester.tap(find.text('Unhide'));
      await tester.pump();
      await tester.pump();

      expect(find.text('abandon'), findsOneWidget);
      expect(
        find.text('Could not save the change. Please try again.'),
        findsOneWidget,
      );
      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(harness.repository.loadCalls, 1);
    });

    testWidgets('a failed load can be retried', (tester) async {
      study([const DeckStudyLoadResult(cardDetail: null)]);
      harness.repository.cards = () async => throw StateError('offline');
      await open(tester, 'Hidden cards');
      expect(find.text('Could not load the cards'), findsOneWidget);

      harness.repository.cards = () async => [_card('a', 'x', hidden: true)];
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('x'), findsOneWidget);
    });
  });

  group('recent reviews', () {
    testWidgets('corrects an answer on its original scale', (tester) async {
      await log.add(deck.id, review('old', ago: 7200));
      await log.add(deck.id, review('gone'));
      await log.add(deck.id, review('new'));
      study([DeckStudyLoadResult(cardDetail: sampleCardDetail())]);
      harness.repository.cards = () async => [
        reviewed('old', ago: 7200),
        reviewed('new'),
      ];
      await open(tester, 'Recent reviews');
      expect(
        tester.getTopLeft(find.text('new')).dy,
        lessThan(tester.getTopLeft(find.text('old')).dy),
      );
      expect(find.text('2 hr ago'), findsOneWidget);
      expect(find.textContaining(' min ago'), findsOneWidget);
      expect(find.text('1 day'), findsNWidgets(2));
      expect(find.textContaining('-back'), findsNothing);

      await tester.tap(find.text('new'));
      await tester.pumpAndSettle();
      final scale = tester.widget<IntervalScale>(find.byType(IntervalScale));
      expect((scale.min, scale.value, scale.max), (43200, 86400, 345600));

      // Going back changes nothing.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(harness.repository.submitRequests, isEmpty);

      await tester.tap(find.text('new'));
      await tester.pumpAndSettle();
      final slider = tester.getRect(find.byType(Slider));
      await tester.tapAt(slider.centerRight - const Offset(26, 0));
      await tester.pumpAndSettle();

      final request = harness.repository.submitRequests.single;
      expect(request.cardId, 'new');
      expect(request.lastReviewSeconds, now - 120);
      expect(request.expectedDueDate, now - 120 + 86400);
      expect(request.intervalSeconds, greaterThan(300000));
      final saved = await log.load(deck.id);
      expect(saved.first.interval, request.intervalSeconds);
      expect(find.byType(IntervalScale), findsNothing);
    });

    testWidgets('the same answer is not sent', (tester) async {
      await log.add(deck.id, review('a'));
      study([DeckStudyLoadResult(cardDetail: sampleCardDetail())]);
      harness.repository.cards = () async => [reviewed('a')];
      await open(tester, 'Recent reviews');
      await tester.tap(find.text('a'));
      await tester.pumpAndSettle();
      tester.widget<IntervalScale>(find.byType(IntervalScale)).onCommit();
      await tester.pumpAndSettle();

      expect(find.byType(IntervalScale), findsNothing);
      expect(harness.repository.submitRequests, isEmpty);
    });

    testWidgets('a correction that failed is reported', (tester) async {
      await log.add(deck.id, review('a'));
      study([DeckStudyLoadResult(cardDetail: sampleCardDetail())]);
      harness.repository
        ..submitShouldSucceed = false
        ..cards = () async => [reviewed('a')];
      await open(tester, 'Recent reviews');
      await tester.tap(find.text('a'));
      await tester.pumpAndSettle();
      final scale = tester.widget<IntervalScale>(find.byType(IntervalScale));
      scale.onChanged(200000);
      await tester.pump();
      tester.widget<IntervalScale>(find.byType(IntervalScale)).onCommit();
      await tester.pump();
      await tester.pump();

      expect(
        find.text('Could not save the change. Please try again.'),
        findsOneWidget,
      );
      expect((await log.load(deck.id)).single.interval, 86400);
      await tester.pumpAndSettle(const Duration(seconds: 3));
    });

    testWidgets('a correction whose response was lost is kept', (tester) async {
      await log.add(deck.id, review('a'));
      await log.add(deck.id, review('b'));
      study([DeckStudyLoadResult(cardDetail: sampleCardDetail())]);
      var a = reviewed('a');
      harness.repository
        ..submitShouldSucceed = false
        ..cards = () async => [a, reviewed('b')];
      await open(tester, 'Recent reviews');
      await tester.tap(find.text('a'));
      await tester.pumpAndSettle();
      expect(harness.repository.loadCalls, 1);
      a = a.copyWith(dueDate: a.lastReview + 4 * 86400);
      tester
          .widget<IntervalScale>(find.byType(IntervalScale))
          .onCommit(4 * 86400);
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.text('4 days'), findsOneWidget);
      expect(find.textContaining('changed since'), findsNothing);
      expect((await log.load(deck.id)).map((r) => r.interval), [
        86400,
        4 * 86400,
      ]);
      expect(harness.repository.loadCalls, 2, reason: 'next card is reloaded');
    });

    testWidgets('a correction that is not logged returns to the list', (
      tester,
    ) async {
      await log.add(deck.id, review('a'));
      study([DeckStudyLoadResult(cardDetail: sampleCardDetail())]);
      var a = reviewed('a');
      final found = <String>[];
      harness.repository.cards = () async => [a];
      await tester.pumpWidget(
        buildTestableWidget(
          Scaffold(
            body: RecentReviewsSheet(
              deckId: deck.id,
              repository: harness.repository,
              log: const _ReadOnlyLog(),
              onFoundSaved: found.add,
              save: (request) async {
                a = a.copyWith(dueDate: a.lastReview + 4 * 86400);
                return true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('a'));
      await tester.pumpAndSettle();
      tester
          .widget<IntervalScale>(find.byType(IntervalScale))
          .onCommit(4 * 86400);
      await tester.pumpAndSettle();

      expect(find.byType(IntervalScale), findsNothing);
      expect(find.text('4 days'), findsOneWidget);
      expect(found, isEmpty, reason: 'the save reported it already');
    });

    testWidgets('a front without text is followed by the back', (tester) async {
      await log.add(deck.id, review('a'));
      study([DeckStudyLoadResult(cardDetail: sampleCardDetail())]);
      harness.repository.cards = () async => [
        reviewed('a').copyWith(front: [_slot('audio', 'a1')]),
      ];
      await open(tester, 'Recent reviews');
      expect(find.text('Audio · a-back'), findsOneWidget);
    });

    testWidgets('a card changed since cannot be opened', (tester) async {
      await log.add(deck.id, review('a'));
      study([DeckStudyLoadResult(cardDetail: sampleCardDetail())]);
      harness.repository.cards = () async => [reviewed('a', ago: 60)];
      await open(tester, 'Recent reviews');
      expect(find.textContaining('changed since'), findsOneWidget);
      await tester.tap(find.text('a'));
      await tester.pumpAndSettle();
      expect(find.byType(IntervalScale), findsNothing);
    });

    testWidgets('leaves out the card on screen', (tester) async {
      await log.add(deck.id, review('card-test-1', ago: -30));
      study([DeckStudyLoadResult(cardDetail: sampleCardDetail())]);
      harness.repository.cards = () async => [
        reviewed('card-test-1', ago: -30),
      ];
      await open(tester, 'Recent reviews');
      expect(find.text('No recent reviews on this device'), findsOneWidget);
    });

    testWidgets('a review ahead of the clock has no negative age', (
      tester,
    ) async {
      // Far enough ahead that the time the test takes does not matter.
      await log.add(deck.id, review('a', ago: -86400));
      study([DeckStudyLoadResult(cardDetail: sampleCardDetail())]);
      harness.repository.cards = () async => [reviewed('a', ago: -86400)];
      await open(tester, 'Recent reviews');
      expect(find.textContaining('0 sec ago'), findsOneWidget);
    });

    testWidgets('a change saved after closing does not fail', (tester) async {
      await log.add(deck.id, review('a', ago: -30));
      study([DeckStudyLoadResult(cardDetail: sampleCardDetail())]);
      harness.repository.cards = () async => [reviewed('a', ago: -30)];
      final gate = Completer<bool>();
      harness.repository.submitAnswer = gate.future;
      await open(tester, 'Recent reviews');
      await tester.tap(find.text('a'));
      await tester.pumpAndSettle();
      tester.widget<IntervalScale>(find.byType(IntervalScale)).onCommit(90000);
      await tester.pump();
      await close(tester);
      gate.completeError(StateError('store closed'));
      await tester.pump();
      await tester.pump();
      expect(
        find.text('Could not save the change. Please try again.'),
        findsOneWidget,
      );
      await tester.pumpAndSettle(const Duration(seconds: 3));
    });
  });

  group('a card changed outside of the study', () {
    DeckStudyLoadResult loaded(String id, [String? next]) =>
        DeckStudyLoadResult(
          cardDetail: sampleCardDetail(id: id),
          nextCardDetail: next == null ? null : sampleCardDetail(id: next),
        );
    Future<void> change(String id) async {
      await Future<void>.delayed(Duration.zero);
      harness.bloc.add(DeckStudyCardChanged(id));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }

    test('events for the same card are equal', () {
      // Not const, which would make them identical.
      final ids = ['a', 'a', 'b'];
      final [a, same, other] = [for (final id in ids) DeckStudyCardChanged(id)];
      expect(a, same);
      expect(a, isNot(other));
    });

    test('replaces the next card and keeps the current one', () async {
      study([loaded('a', 'b'), loaded('a', 'c')]);
      await change('b');
      expect(harness.bloc.state.cardDetail?.card.id, 'a');
      expect(harness.bloc.state.prefetchedCard?.card.id, 'c');
    });

    test('drops the next card while the postpone prompt is open', () async {
      final latest = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 5 * 86400;
      study([
        DeckStudyLoadResult(
          cardDetail: sampleCardDetail(id: 'a'),
          nextCardDetail: sampleCardDetail(id: 'b'),
          postponeSuggested: true,
          latestReview: latest,
        ),
      ]);
      harness.repository.postponePreview = () async => PostponePreview(
        latestReview: latest,
        breakSteps: 1,
        options: const [
          PostponeOption(dueReviews: 9, dueNew: 0),
          PostponeOption(dueReviews: 1, dueNew: 0),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(harness.bloc.state.prefetchedCard?.card.id, 'b');

      await change('b');
      expect(harness.bloc.state.postponePreview, isNotNull);
      expect(harness.bloc.state.cardDetail?.card.id, 'a');
      expect(harness.bloc.state.prefetchedCard, isNull);
    });

    test('loads the current card again behind the postpone prompt', () async {
      final latest = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 5 * 86400;
      DeckStudyLoadResult due(int dueDate) {
        final detail = sampleCardDetail(id: 'a');
        return DeckStudyLoadResult(
          cardDetail: detail.copyWith(
            card: detail.card.copyWith(lastReview: latest, dueDate: dueDate),
          ),
          postponeSuggested: true,
          latestReview: latest,
        );
      }

      study([due(latest + 1000), due(latest + 2000)]);
      harness.repository.postponePreview = () async => PostponePreview(
        latestReview: latest,
        breakSteps: 1,
        options: const [
          PostponeOption(dueReviews: 9, dueNew: 0),
          PostponeOption(dueReviews: 1, dueNew: 0),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(harness.bloc.state.postponePreview, isNotNull);

      await change('a');
      expect(harness.bloc.state.postponePreview, isNotNull);
      harness.bloc
        ..add(const DeckStudyPostponeDeclined())
        ..add(const DeckStudyNextCardRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final request = harness.repository.submitRequests.single;
      expect(request.intervalSeconds, 4000, reason: 'twice the new interval');
      expect((await log.load(deck.id)).single.dueDateBefore, latest + 2000);
    });

    test('a failed load behind the postpone prompt offers it again', () async {
      final latest = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 5 * 86400;
      final due = DeckStudyLoadResult(
        cardDetail: sampleCardDetail(id: 'a'),
        postponeSuggested: true,
        latestReview: latest,
      );
      study([
        due,
        const DeckStudyLoadResult(cardDetail: null, loadFailed: true),
        due,
      ]);
      harness.repository.postponePreview = () async => PostponePreview(
        latestReview: latest,
        breakSteps: 1,
        options: const [
          PostponeOption(dueReviews: 9, dueNew: 0),
          PostponeOption(dueReviews: 1, dueNew: 0),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(harness.bloc.state.postponePreview, isNotNull);

      await change('a');
      expect(harness.bloc.state.loadFailed, isTrue);
      harness.bloc.add(const DeckStudyReloadRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(harness.bloc.state.cardDetail?.card.id, 'a');
      expect(harness.bloc.state.postponePreview, isNotNull);
    });

    test('loads the current card again when it changed', () async {
      study([loaded('a'), loaded('d')]);
      await change('a');
      expect(harness.bloc.state.cardDetail?.card.id, 'd');
    });
  });

  group('study log', () {
    Future<void> answer({bool hide = false}) async {
      study([DeckStudyLoadResult(cardDetail: sampleCardDetail())]);
      await Future<void>.delayed(Duration.zero);
      harness.bloc.add(DeckStudyNextCardRequested(hideCurrentCard: hide));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }

    test('a review is logged with the schedule from before', () async {
      await answer();
      final request = harness.repository.submitRequests.single;
      final logged = (await log.load(deck.id)).single;
      expect(logged.cardId, 'card-test-1');
      expect(logged.reviewedAt, request.lastReviewSeconds);
      expect(logged.interval, request.intervalSeconds);
      expect((logged.lastReviewBefore, logged.dueDateBefore), (1, 9999999999));
    });

    test('a hide is not logged', () async {
      await answer(hide: true);
      expect(harness.repository.hideSubmitCalls, 1);
      expect(await log.load(deck.id), isEmpty);
    });

    test('a log that cannot be saved does not stop the study', () async {
      final repository = FakeDeckStudyRepository(
        loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
      );
      final bloc = DeckStudyBloc(
        deckId: deck.id,
        getNextDueCardUseCase: GetNextDueCardUseCase(repository),
        submitCardReviewUseCase: SubmitCardReviewUseCase(repository),
        deleteStudyCardUseCase: DeleteStudyCardUseCase(repository),
        loadDeckTagsUseCase: LoadDeckTagsUseCase(repository),
        postponeReviewsUseCase: PostponeReviewsUseCase(repository),
        recentReviewLog: const _BrokenLog(),
      )..add(const DeckStudyStarted());
      addTearDown(bloc.close);
      await Future<void>.delayed(Duration.zero);
      bloc.add(const DeckStudyNextCardRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repository.reviewSubmitCalls, 1);
      expect(repository.loadCalls, 2);
    });
  });
}

class _BrokenLog extends RecentReviewLog {
  const _BrokenLog();

  @override
  Future<void> add(String deckId, RecentReview review) =>
      throw StateError('no storage');
}
