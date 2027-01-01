import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/features/deck_study/domain/usecases/delete_study_card_usecase.dart';
import 'package:retentio/features/deck_study/domain/usecases/get_next_due_card_usecase.dart';
import 'package:retentio/features/deck_study/domain/usecases/load_deck_tags_usecase.dart';
import 'package:retentio/features/deck_study/domain/usecases/postpone_reviews_usecase.dart';
import 'package:retentio/features/deck_study/domain/usecases/submit_card_review_usecase.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_bloc.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_event.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/screen/deck/card_widgets/card_audio.dart';
import 'package:retentio/screen/deck/card_widgets/card_flip.dart';
import 'package:retentio/screen/deck/deck_view_screen.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_study_card_stage.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/providers/deck_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/card_test_samples.dart';
import '../../../helpers/fake_deck_study_bloc.dart';
import '../../../helpers/test_wrapper.dart';

const _leaving = Key('study_card_leaving');
const _hiding = Key('study_card_hiding');

/// Holds every load after the first until [gate] completes.
class _GatedRepository extends FakeDeckStudyRepository {
  _GatedRepository({super.loadResults});

  final gate = Completer<void>();

  /// When set, holds every submit until completed.
  Completer<void>? submitGate;
  Object? submitError;

  @override
  Future<bool> submitCard(DeckStudySubmitRequest request) async {
    final result = await super.submitCard(request);
    if (submitError != null) throw submitError!;
    await submitGate?.future;
    return result;
  }

  @override
  Future<DeckStudyLoadResult> loadNextDueCard({
    required String deckId,
    String? tagId,
    StudyMode? mode,
  }) async {
    if (loadCalls > 0) await gate.future;
    return super.loadNextDueCard(deckId: deckId, tagId: tagId, mode: mode);
  }
}

Future<FakeDeckStudyBlocHarness> _pumpStudy(
  WidgetTester tester, {
  List<DeckStudyLoadResult>? loadResults,
  bool submitShouldSucceed = true,
  bool showAnswer = true,
}) async {
  await setupTestEnvironment();
  final deck = sampleDeck(cardsCount: 3);
  final harness = FakeDeckStudyBlocHarness(
    deckId: deck.id,
    submitShouldSucceed: submitShouldSucceed,
    loadResults:
        loadResults ??
        [
          DeckStudyLoadResult(cardDetail: sampleCardDetail(id: 'card-a')),
          DeckStudyLoadResult(cardDetail: sampleCardDetail(id: 'card-b')),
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
  if (showAnswer) {
    await tester.tap(find.text('Show Answer'));
    await tester.pumpAndSettle();
  }
  return harness;
}

/// A point on the slider track at [t] (0 = hard … 1 = easy).
Offset _trackPoint(WidgetTester tester, double t) {
  final rect = tester.getRect(find.byType(Slider));
  // The track is inset by half the 64px thumb on each side.
  return Offset(rect.left + 32 + (rect.width - 64) * t, rect.center.dy);
}

bool _labelShown(WidgetTester tester) {
  final theme = tester.widget<SliderTheme>(
    find.ancestor(of: find.byType(Slider), matching: find.byType(SliderTheme)),
  );
  return (theme.data.thumbShape as dynamic).showLabel as bool;
}

double _leavingDx(WidgetTester tester) {
  final translate = tester.widget<Transform>(
    find
        .descendant(of: find.byKey(_leaving), matching: find.byType(Transform))
        .first,
  );
  return translate.transform.getTranslation().x;
}

void main() {
  group('tap-to-review interval scale', () {
    testWidgets('equal bounds never report another interval', (tester) async {
      await setupTestEnvironment();
      addTearDown(tearDownTestEnvironment);
      final changed = <double>[];
      final committed = <double?>[];
      await tester.pumpWidget(
        buildTestableWidget(
          Scaffold(
            body: IntervalScale(
              min: 600,
              max: 600,
              value: 600,
              onChanged: changed.add,
              onCommit: ([value]) => committed.add(value),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tapAt(_trackPoint(tester, 1));
      await tester.pumpAndSettle();

      expect(changed, isNotEmpty);
      expect(changed.toSet(), {600});
      expect(committed, [600]);
    });

    testWidgets('draws the eyes and mouth in dark ink', (tester) async {
      await _pumpStudy(tester);

      bool inked(Symbol method, Symbol drawn, List<dynamic> args) =>
          method == drawn &&
          (args.last as Paint).color.toARGB32() == intervalFaceInk.toARGB32();
      expect(
        find.byType(Slider),
        paints
          ..something((method, args) => inked(method, #drawCircle, args))
          ..something((method, args) => inked(method, #drawCircle, args))
          ..something((method, args) => inked(method, #drawPath, args)),
      );
    });

    testWidgets('tapping the hard end submits a short interval and flies '
        'the card left', (tester) async {
      final harness = await _pumpStudy(tester);
      final state = harness.bloc.state;

      await tester.tapAt(_trackPoint(tester, 0));
      await tester.pump();
      await tester.pump(studyCardExitDuration ~/ 2);

      expect(harness.repository.submitRequests, hasLength(1));
      final submitted = harness.repository.submitRequests.single;
      expect(submitted.cardId, 'card-a');
      expect(submitted.intervalSeconds, state.minInterval.round());
      expect(find.byKey(_leaving), findsOneWidget);
      expect(_leavingDx(tester), lessThan(0));
      expect(
        find.descendant(
          of: find.byKey(_leaving),
          matching: find.byType(StaticCardAudioScope),
        ),
        findsOneWidget,
      );

      await tester.pumpAndSettle();
      expect(find.byKey(_leaving), findsNothing);
      expect(harness.bloc.state.cardDetail?.card.id, 'card-b');
      expect(find.text('Show Answer'), findsOneWidget);
    });

    testWidgets('tapping the easy end flies the card right', (tester) async {
      final harness = await _pumpStudy(tester);
      final state = harness.bloc.state;

      await tester.tapAt(_trackPoint(tester, 1));
      await tester.pump();
      await tester.pump(studyCardExitDuration ~/ 2);

      expect(
        harness.repository.submitRequests.single.intervalSeconds,
        state.maxInterval.round(),
      );
      expect(_leavingDx(tester), greaterThan(0));
      await tester.pumpAndSettle();
    });

    testWidgets('tapping the thumb accepts the default interval', (
      tester,
    ) async {
      final harness = await _pumpStudy(tester);
      final mid = harness.bloc.state.midInterval;
      final state = harness.bloc.state;
      final t =
          (mid - state.minInterval) / (state.maxInterval - state.minInterval);

      await tester.tapAt(_trackPoint(tester, t));
      await tester.pumpAndSettle();

      // The tap snaps to a division; it still submits the exact default.
      final submitted = harness.repository.submitRequests.single;
      expect(submitted.intervalSeconds, mid.round());
    });

    testWidgets('dragging submits once, on release', (tester) async {
      final harness = await _pumpStudy(tester);

      final gesture = await tester.startGesture(_trackPoint(tester, 0.2));
      await tester.pump();
      await gesture.moveTo(_trackPoint(tester, 0.6));
      await tester.pump();
      expect(harness.repository.submitRequests, isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.repository.submitRequests, hasLength(1));
    });

    testWidgets('shows the interval only after a press is held', (
      tester,
    ) async {
      final harness = await _pumpStudy(tester);
      expect(_labelShown(tester), isFalse);

      final gesture = await tester.startGesture(_trackPoint(tester, 0.5));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_labelShown(tester), isFalse);

      await tester.pump(intervalHoldRevealDelay);
      expect(_labelShown(tester), isTrue);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.repository.submitRequests, hasLength(1));
    });

    testWidgets('a failed submit brings the card and the scale back', (
      tester,
    ) async {
      final harness = await _pumpStudy(tester, submitShouldSucceed: false);

      await tester.tapAt(_trackPoint(tester, 0.5));
      await tester.pumpAndSettle();

      expect(harness.repository.submitRequests, hasLength(1));
      expect(find.byKey(_leaving), findsNothing);
      expect(find.text('World'), findsWidgets);
      final opacity = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byType(Slider),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(opacity.opacity, 1);

      await tester.tapAt(_trackPoint(tester, 0.5));
      await tester.pumpAndSettle();
      expect(harness.repository.submitRequests, hasLength(2));
      // Let the error toasts time out.
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('the same card served again shows once it reloads', (
      tester,
    ) async {
      final harness = await _pumpStudy(
        tester,
        loadResults: [
          DeckStudyLoadResult(cardDetail: sampleCardDetail(id: 'card-a')),
        ],
      );

      await tester.tapAt(_trackPoint(tester, 0.5));
      await tester.pumpAndSettle();

      expect(harness.repository.submitRequests, hasLength(1));
      expect(harness.bloc.state.cardDetail?.card.id, 'card-a');
      expect(find.text('Show Answer'), findsOneWidget);
      expect(find.text('Hello'), findsWidgets);
    });

    testWidgets('keyboard: arrows move without submitting, Enter submits', (
      tester,
    ) async {
      final harness = await _pumpStudy(tester);
      final before = harness.bloc.state.selectedInterval;

      // Tab lands on the slider; keyboard focus shows the interval.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      var tabs = 1;
      while (!_labelShown(tester) && tabs < 10) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        tabs++;
      }
      expect(_labelShown(tester), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(harness.repository.submitRequests, isEmpty);
      final moved = harness.bloc.state.selectedInterval;
      expect(moved, greaterThan(before));

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(harness.repository.submitRequests, isEmpty);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      // Committed: further Enter presses are ignored while it submits.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(harness.repository.submitRequests, hasLength(1));
      expect(
        harness.repository.submitRequests.single.intervalSeconds,
        moved.round(),
      );
    });

    testWidgets('keeps the stage with a spinner while the next card loads', (
      tester,
    ) async {
      await setupTestEnvironment();
      final deck = sampleDeck(cardsCount: 3);
      final repository = _GatedRepository(
        loadResults: [
          DeckStudyLoadResult(cardDetail: sampleCardDetail(id: 'card-a')),
          DeckStudyLoadResult(cardDetail: sampleCardDetail(id: 'card-b')),
        ],
      );
      final bloc = DeckStudyBloc(
        deckId: deck.id,
        getNextDueCardUseCase: GetNextDueCardUseCase(repository),
        submitCardReviewUseCase: SubmitCardReviewUseCase(repository),
        deleteStudyCardUseCase: DeleteStudyCardUseCase(repository),
        loadDeckTagsUseCase: LoadDeckTagsUseCase(repository),
        postponeReviewsUseCase: PostponeReviewsUseCase(repository),
      )..add(const DeckStudyStarted());
      addTearDown(() async {
        await bloc.close();
        tearDownTestEnvironment();
      });
      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: deck),
          overrides: [
            currentDeckProvider.overrideWithValue(deck),
            deckStudyBlocProvider.overrideWithValue(bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show Answer'));
      await tester.pumpAndSettle();

      await tester.tapAt(_trackPoint(tester, 0.5));
      await tester.pump();
      await tester.pump();

      expect(bloc.state.isLoading, isTrue);
      expect(find.byType(DeckStudyCardStage), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(_leaving), findsOneWidget);

      repository.gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(bloc.state.cardDetail?.card.id, 'card-b');
    });

    testWidgets('a screen reader double-tap submits the chosen interval', (
      tester,
    ) async {
      final harness = await _pumpStudy(tester);
      final selected = harness.bloc.state.selectedInterval;

      final node = tester.getSemantics(find.byType(Slider));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.increase),
        isTrue,
      );
      tester.semantics.tap(find.semantics.byPredicate((n) => n.id == node.id));
      await tester.pumpAndSettle();

      expect(harness.repository.submitRequests, hasLength(1));
      expect(
        harness.repository.submitRequests.single.intervalSeconds,
        selected.round(),
      );
    });

    testWidgets('a press the slider ignores cannot turn a key step into a '
        'review', (tester) async {
      final harness = await _pumpStudy(tester);

      final gesture = await tester.startGesture(
        _trackPoint(tester, 0.5),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await gesture.up();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      var tabs = 1;
      while (!_labelShown(tester) && tabs < 10) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        tabs++;
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(harness.repository.submitRequests, isEmpty);
    });

    testWidgets('a cancelled press neither submits nor keeps the label', (
      tester,
    ) async {
      final harness = await _pumpStudy(tester);

      final gesture = await tester.startGesture(_trackPoint(tester, 0.3));
      await tester.pump(intervalHoldRevealDelay * 2);
      expect(_labelShown(tester), isTrue);

      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(_labelShown(tester), isFalse);
      expect(harness.repository.submitRequests, isEmpty);
    });

    testWidgets(
      'a collapsed range centres the thumb and submits its interval',
      (tester) async {
        // A future last_review (overflow card served early) gives urgency 0,
        // so min = mid = max = the current interval.
        final json = {
          'urgency': 0.0,
          'card': {
            'id': 'card-collapsed',
            'fact_id': 'fact-test-1',
            'hidden': false,
            'created_at': 1,
            'last_review': 9999990000,
            'due_date': 9999999999,
            'template': [
              [0],
              [1],
            ],
            'front': [
              {
                'field': 'Front',
                'items': [
                  {'type': 'text', 'value': 'Hello'},
                ],
              },
            ],
            'back': [
              {
                'field': 'Back',
                'items': [
                  {'type': 'text', 'value': 'World'},
                ],
              },
            ],
          },
        };
        final harness = await _pumpStudy(
          tester,
          loadResults: [
            DeckStudyLoadResult(cardDetail: CardDetail.fromJson(json)),
          ],
        );
        final state = harness.bloc.state;
        expect(state.maxInterval, state.minInterval);

        final slider = tester.widget<Slider>(find.byType(Slider));
        expect(slider.value, state.minInterval + 0.5);

        await tester.tapAt(_trackPoint(tester, 0.9));
        await tester.pumpAndSettle();
        expect(
          harness.repository.submitRequests.single.intervalSeconds,
          state.minInterval.round(),
        );
      },
    );

    Future<void> focusScale(WidgetTester tester) async {
      var tabs = 0;
      while (!_labelShown(tester) && tabs < 10) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        tabs++;
      }
      expect(_labelShown(tester), isTrue);
    }

    testWidgets('a second commit before the rebuild is ignored', (
      tester,
    ) async {
      final harness = await _pumpStudy(tester);
      final node = tester.getSemantics(find.byType(Slider));
      final finder = find.semantics.byPredicate((n) => n.id == node.id);

      tester.semantics.tap(finder);
      tester.semantics.tap(finder);
      await tester.pumpAndSettle();

      expect(harness.repository.submitRequests, hasLength(1));
    });

    testWidgets('Enter right after an arrow step submits the new value', (
      tester,
    ) async {
      final harness = await _pumpStudy(tester);
      await focusScale(tester);
      final before = harness.bloc.state.selectedInterval;

      // No frame between the two keys: the widget still holds the old value.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      final moved = harness.bloc.state.selectedInterval;
      expect(moved, greaterThan(before));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(
        harness.repository.submitRequests.single.intervalSeconds,
        moved.round(),
      );
    });

    testWidgets('an arrow step while a press is held does not submit', (
      tester,
    ) async {
      final harness = await _pumpStudy(tester);
      await focusScale(tester);

      final gesture = await tester.startGesture(_trackPoint(tester, 0.3));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(harness.repository.submitRequests, isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.repository.submitRequests, hasLength(1));
    });
  });

  group('hiding a card', () {
    /// Taps hide with the explanation dialog already turned off.
    Future<void> tapHide(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'skip_hide_card_confirm': true});
      await tester.tap(find.byTooltip('Hide Card').hitTestable());
      await tester.pump();
      await tester.pump();
    }

    Finder inHiding(Finder matching) =>
        find.descendant(of: find.byKey(_hiding), matching: matching);

    Future<(_GatedRepository, DeckStudyBloc)> pumpGated(
      WidgetTester tester, {
      String nextId = 'card-b',
    }) async {
      await setupTestEnvironment();
      final repository = _GatedRepository(
        loadResults: [
          DeckStudyLoadResult(cardDetail: sampleCardDetail(id: 'card-a')),
          DeckStudyLoadResult(cardDetail: sampleCardDetail(id: nextId)),
        ],
      );
      final bloc = DeckStudyBloc(
        deckId: 'deck-test-1',
        getNextDueCardUseCase: GetNextDueCardUseCase(repository),
        submitCardReviewUseCase: SubmitCardReviewUseCase(repository),
        deleteStudyCardUseCase: DeleteStudyCardUseCase(repository),
        loadDeckTagsUseCase: LoadDeckTagsUseCase(repository),
        postponeReviewsUseCase: PostponeReviewsUseCase(repository),
      )..add(const DeckStudyStarted());
      addTearDown(() async {
        await bloc.close();
        tearDownTestEnvironment();
      });
      final deck = sampleDeck(cardsCount: 3);
      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: deck),
          overrides: [
            currentDeckProvider.overrideWithValue(deck),
            deckStudyBlocProvider.overrideWithValue(bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();
      return (repository, bloc);
    }

    testWidgets('from the front keeps the field tab and never shows the '
        'answer or a spinner', (tester) async {
      await _pumpStudy(
        tester,
        showAnswer: false,
        loadResults: [
          DeckStudyLoadResult(cardDetail: sampleMultiFieldCardDetail()),
          DeckStudyLoadResult(cardDetail: sampleCardDetail(id: 'card-b')),
        ],
      );
      await tester.tap(find.text('Reading'));
      await tester.pumpAndSettle();

      await tapHide(tester);
      await tester.pump(studyCardHideDuration ~/ 2);

      expect(inHiding(find.text('ˈbenɪfɪt')), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final flip = tester.widget<CardFlip>(inHiding(find.byType(CardFlip)));
      expect(flip.flipCardController!.isFront, isTrue);
      // Up and smaller, never sideways: that would read as a rating.
      final move = tester
          .widget<Transform>(inHiding(find.byType(Transform)).first)
          .transform
          .getTranslation();
      expect(move.x, 0);
      expect(move.y, lessThan(0));
      // Clearly smaller while still solid, with the next card not in yet.
      expect(
        tester.widget<Opacity>(inHiding(find.byType(Opacity)).first).opacity,
        1,
      );
      expect(
        tester
            .widget<Transform>(inHiding(find.byType(Transform)).at(1))
            .transform
            .entry(0, 0),
        moreOrLessEquals(0.65, epsilon: 0.01),
      );
      final next = find.ancestor(
        of: find.text('Hello'),
        matching: find.byType(Opacity),
      );
      expect(tester.widget<Opacity>(next.last).opacity, lessThan(0.1));

      await tester.pumpAndSettle();
      expect(find.byKey(_hiding), findsNothing);
      expect(find.text('Hello').hitTestable(), findsOneWidget);
    });

    testWidgets('from the back leaves without flipping; the next card shows '
        'its front', (tester) async {
      await _pumpStudy(tester);

      await tapHide(tester);
      await tester.pump(studyCardHideDuration ~/ 2);

      final flip = tester.widget<CardFlip>(inHiding(find.byType(CardFlip)));
      expect(flip.flipCardController!.isFront, isFalse);
      final back = tester.renderObject<RenderBox>(inHiding(find.text('World')));
      final width =
          back.localToGlobal(Offset(back.size.width, 0)).dx -
          back.localToGlobal(Offset.zero).dx;
      // Shrunk evenly, not turned edge-on by a flip.
      expect(width, moreOrLessEquals(back.size.width * 0.65, epsilon: 1));

      await tester.pumpAndSettle();
      expect(find.text('Show Answer'), findsOneWidget);
    });

    testWidgets('the scale cannot rate the next card while a hide is sent', (
      tester,
    ) async {
      final (repository, bloc) = await pumpGated(tester);
      repository.gate.complete();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show Answer'));
      await tester.pumpAndSettle();
      final scale = _trackPoint(tester, 0);
      repository.submitGate = Completer<void>();

      await tapHide(tester);
      await tester.tapAt(scale);
      await tester.pump();
      repository.submitGate!.complete();
      await tester.pumpAndSettle();

      expect(repository.hideSubmitCalls, 1);
      expect(repository.reviewSubmitCalls, 0);
      expect(bloc.state.cardDetail?.card.id, 'card-b');
    });

    testWidgets('a rating tapped before the scale redraws is dropped too', (
      tester,
    ) async {
      final (repository, bloc) = await pumpGated(tester);
      repository.gate.complete();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show Answer'));
      await tester.pumpAndSettle();
      final scale = _trackPoint(tester, 0);
      repository.submitGate = Completer<void>();

      bloc.add(
        const DeckStudyNextCardRequested(
          hideCurrentCard: true,
          cardId: 'card-a',
        ),
      );
      await tester.idle();
      expect(bloc.state.isHide, isTrue);
      // No pump: the scale on screen still accepts the tap.
      await tester.tapAt(scale);
      repository.submitGate!.complete();
      await tester.pumpAndSettle();

      expect(repository.hideSubmitCalls, 1);
      expect(repository.reviewSubmitCalls, 0);
      expect(bloc.state.cardDetail?.card.id, 'card-b');
    });

    testWidgets('a rating tapped during a load never rates the new card', (
      tester,
    ) async {
      final (repository, bloc) = await pumpGated(tester);
      await tester.tap(find.text('Show Answer'));
      await tester.pumpAndSettle();
      final scale = _trackPoint(tester, 0);

      bloc.add(const DeckStudyReloadRequested());
      await tester.idle();
      expect(bloc.state.isLoading, isTrue);
      // No pump: the scale on screen still accepts the tap.
      await tester.tapAt(scale);
      repository.gate.complete();
      await tester.pumpAndSettle();

      expect(repository.reviewSubmitCalls, 0);
      expect(bloc.state.cardDetail?.card.id, 'card-b');
      expect(bloc.state.selectedInterval, bloc.state.midInterval);
    });

    testWidgets('a rating tapped before the new card is drawn is dropped', (
      tester,
    ) async {
      final (repository, bloc) = await pumpGated(tester);
      await tester.tap(find.text('Show Answer'));
      await tester.pumpAndSettle();
      final scale = _trackPoint(tester, 0);

      repository.gate.complete();
      bloc.add(const DeckStudyReloadRequested());
      await tester.idle();
      expect(bloc.state.cardDetail?.card.id, 'card-b');
      await tester.tapAt(scale);
      await tester.pumpAndSettle();

      expect(repository.reviewSubmitCalls, 0);
      expect(bloc.state.selectedInterval, bloc.state.midInterval);
    });

    for (final (name, reloadedId, hides) in [
      ('still hides the same card', 'card-a', 1),
      ('leaves a different card alone', 'card-b', 0),
    ]) {
      testWidgets('a reload behind the open dialog $name', (tester) async {
        final (repository, bloc) = await pumpGated(tester, nextId: reloadedId);
        await tester.tap(find.byTooltip('Hide Card').hitTestable());
        await tester.pumpAndSettle();
        expect(find.text('Hide this card?'), findsOneWidget);

        bloc.add(const DeckStudyReloadRequested());
        await tester.pump();
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        repository.gate.complete();
        await tester.pumpAndSettle();
        expect(bloc.state.cardDetail?.card.id, reloadedId);
        await tester.tap(find.text('Hide Card'));
        await tester.pumpAndSettle();

        expect(repository.hideSubmitCalls, hides);
      });
    }

    testWidgets('a hide confirmed during a reload spares the card it brings', (
      tester,
    ) async {
      final (repository, bloc) = await pumpGated(tester);
      await tester.tap(find.byTooltip('Hide Card').hitTestable());
      await tester.pumpAndSettle();
      bloc.add(const DeckStudyReloadRequested());
      await tester.pump();
      await tester.pump();

      await tester.tap(find.text('Hide Card'));
      await tester.pump();
      repository.gate.complete();
      await tester.pumpAndSettle();

      expect(bloc.state.cardDetail?.card.id, 'card-b');
      expect(repository.hideSubmitCalls, 0);
    });

    testWidgets('a hide that throws brings the card and the scale back', (
      tester,
    ) async {
      final (repository, bloc) = await pumpGated(tester);
      repository.gate.complete();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show Answer'));
      await tester.pumpAndSettle();
      repository.submitError = Exception('store failed');

      await tapHide(tester);
      await tester.pumpAndSettle(const Duration(seconds: 5));

      expect(bloc.state.cardDetail?.card.id, 'card-a');
      expect(find.text('World').hitTestable(), findsOneWidget);
      expect(find.byType(Slider).hitTestable(), findsOneWidget);
    });

    testWidgets('a double tap hides only one card', (tester) async {
      final harness = await _pumpStudy(tester, showAnswer: false);
      final hide = tester.getCenter(find.byTooltip('Hide Card').hitTestable());

      await tapHide(tester);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(hide);
      await tester.pumpAndSettle();

      expect(harness.repository.hideSubmitCalls, 1);
      expect(harness.bloc.state.cardDetail?.card.id, 'card-b');
      expect(find.byTooltip('Hide Card').hitTestable(), findsOneWidget);
    });

    testWidgets('a slow load shows the spinner only once the card is gone', (
      tester,
    ) async {
      final (repository, bloc) = await pumpGated(tester);

      await tapHide(tester);
      await tester.pump(studyCardHideDuration ~/ 2);
      expect(find.byKey(_hiding), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await tester.pump(studyCardHideDuration);
      await tester.pump();
      expect(find.byKey(_hiding), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      repository.gate.complete();
      await tester.pumpAndSettle();
      expect(bloc.state.cardDetail?.card.id, 'card-b');
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('a failed hide brings the card back on the same side', (
      tester,
    ) async {
      final harness = await _pumpStudy(tester, submitShouldSucceed: false);

      await tapHide(tester);
      await tester.pump();
      expect(find.byKey(_hiding), findsNothing);
      await tester.pump(const Duration(milliseconds: 500));

      expect(harness.bloc.state.cardDetail?.card.id, 'card-a');
      expect(find.text('World').hitTestable(), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  });
}
