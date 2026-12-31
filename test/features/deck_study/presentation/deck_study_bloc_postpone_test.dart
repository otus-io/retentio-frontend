import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/data/postpone_prompt_log.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/card_test_samples.dart';
import '../../../helpers/fake_deck_study_bloc.dart';

const _preview = PostponePreview(
  latestReview: 1000,
  queueStart: 900,
  breakSteps: 1,
  options: [
    PostponeOption(dueReviews: 30, dueNew: 0),
    PostponeOption(dueReviews: 10, dueNew: 0),
  ],
);

class _BrokenLog extends PostponePromptLog {
  const _BrokenLog();

  @override
  Future<void> recordAnswer(String deckId, DateTime now) async =>
      throw StateError('storage full');
}

void main() {
  late DateTime now;
  late FakeDeckStudyBlocHarness harness;
  DeckStudyState state() => harness.bloc.state;

  int secondsAgo(Duration d) => now.subtract(d).millisecondsSinceEpoch ~/ 1000;

  DeckStudyLoadResult loaded(
    String id, {
    Duration since = const Duration(days: 10),
    bool suggested = true,
    int due = 30,
  }) => DeckStudyLoadResult(
    cardDetail: sampleCardDetail(id: id),
    refreshedDueCardsCount: due,
    latestReview: secondsAgo(since),
    postponeSuggested: suggested,
  );

  Future<void> open(
    List<DeckStudyLoadResult> results, {
    Future<PostponePreview?> Function()? preview,
    PostponePromptLog log = const PostponePromptLog(),
  }) async {
    harness = FakeDeckStudyBlocHarness(
      deckId: 'd1',
      loadResults: results,
      startImmediately: false,
      now: () => now,
      postponePromptLog: log,
    );
    addTearDown(harness.dispose);
    harness.repository.postponePreview = preview ?? () async => _preview;
    harness.bloc.add(const DeckStudyStarted());
    await pumpEventQueue();
  }

  Future<void> send(DeckStudyEvent event) async {
    harness.bloc.add(event);
    await pumpEventQueue();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 12, 27, 9);
  });

  group('on open', () {
    test('shows the prompt when suggested and blocks answers', () async {
      await open([loaded('a')]);

      expect(state().postponePreview, _preview);
      expect(state().isLoading, isFalse);
      await send(const DeckStudyNextCardRequested());
      expect(harness.repository.submitRequests, isEmpty);
    });

    test('asks for no preview when not suggested', () async {
      await open([loaded('a', suggested: false)]);

      expect(state().postponePreview, isNull);
      expect(harness.repository.previewCalls, 0);
    });

    test('studies on without a prompt when the preview fails', () async {
      await open([loaded('a')], preview: () async => throw StateError('x'));

      expect(state().postponePreview, isNull);
      expect(state().cardDetail!.card.id, 'a');
      expect(state().isLoading, isFalse);
    });

    testWidgets('waits a limited time for the preview', (tester) async {
      unawaited(
        open([loaded('a')], preview: () => Completer<PostponePreview>().future),
      );
      await tester.pump(
        DeckStudyBloc.postponePreviewTimeout - const Duration(seconds: 1),
      );
      expect(state().cardDetail, isNull);

      await tester.pump(const Duration(seconds: 2));
      expect(state().cardDetail!.card.id, 'a');
      expect(state().postponePreview, isNull);
    });

    test('asks once per deck per local day', () async {
      await open([loaded('a')]);
      await send(const DeckStudyPostponeDeclined());

      await open([loaded('a')]);
      expect(state().postponePreview, isNull);
      expect(harness.repository.previewCalls, 0);

      now = DateTime(2026, 12, 28, 0, 1);
      await open([loaded('a')]);
      expect(state().postponePreview, _preview);
    });

    test(
      'a changed tag filter or an edit does not bring up a prompt',
      () async {
        await open([loaded('a', suggested: false), loaded('a')]);

        await send(const DeckStudyTagFilterChanged('t1'));
        await send(const DeckStudyReloadRequested());

        expect(state().postponePreview, isNull);
      },
    );
  });

  for (final (name, failure) in [
    ('a failed', const DeckStudyLoadResult(cardDetail: null, loadFailed: true)),
    (
      'an offline',
      const DeckStudyLoadResult(cardDetail: null, needsDownload: true),
    ),
  ]) {
    test('$name first load leaves the prompt for the next one', () async {
      await open([failure, loaded('a')]);
      expect(state().postponePreview, isNull);

      await send(const DeckStudyTagFilterChanged('t1'));

      expect(state().postponePreview, _preview);
    });
  }

  group('answering', () {
    test('"Don\'t skip" shows the loaded card without a request', () async {
      await open([loaded('a')]);
      await send(const DeckStudyPostponeDeclined());

      expect(state().postponePreview, isNull);
      expect(state().cardDetail!.card.id, 'a');
      expect(harness.repository.postponeRequests, isEmpty);
      expect(harness.repository.loadCalls, 1);
    });

    test('"Skip time" reloads the card and starts over the counts', () async {
      await open([loaded('a'), loaded('b', due: 10)]);
      await send(const DeckStudyPostponeRequested(1));

      expect(harness.repository.postponeRequests, [
        (steps: 1, latestReview: 1000, queueStart: 900),
      ]);
      expect(state().postponePreview, isNull);
      expect(state().cardDetail!.card.id, 'b');
      expect(state().sessionDueTarget, 10);
      expect(state().isLoading, isFalse);

      await open([loaded('a')]);
      expect(state().postponePreview, isNull);
    });

    test('a conflict reloads and offers the prompt with new numbers', () async {
      await open([loaded('a'), loaded('b')]);
      const changed = PostponePreview(
        latestReview: 2000,
        breakSteps: 1,
        options: [
          PostponeOption(dueReviews: 20, dueNew: 0),
          PostponeOption(dueReviews: 5, dueNew: 0),
        ],
      );
      harness.repository
        ..postponeOutcome = (() async => PostponeOutcome.conflict)
        ..postponePreview = () async => changed;
      await send(const DeckStudyPostponeRequested(1));

      expect(state().postponePreview, changed);
      expect(state().cardDetail!.card.id, 'b');
      expect(state().errorMessage, isNull);
      expect(await const PostponePromptLog().isAnswered('d1', now), isFalse);

      harness.repository.postponeOutcome = () async => PostponeOutcome.applied;
      await send(const DeckStudyPostponeRequested(1));
      expect(harness.repository.postponeRequests.last.latestReview, 2000);
      expect(state().postponePreview, isNull);
    });

    test('a conflict closes the prompt when none is suggested now', () async {
      await open([loaded('a'), loaded('b', suggested: false)]);
      harness.repository.postponeOutcome = () async => PostponeOutcome.conflict;
      await send(const DeckStudyPostponeRequested(1));

      expect(state().postponePreview, isNull);
      expect(state().cardDetail!.card.id, 'b');
    });

    /// The deck after a conflict, with its latest review at [latestReview].
    DeckStudyLoadResult reloaded(int latestReview) => DeckStudyLoadResult(
      cardDetail: sampleCardDetail(id: 'b'),
      latestReview: latestReview,
      postponeSuggested: true,
    );

    test('a conflict does not ask again when it was applied before', () async {
      for (final log in [const PostponePromptLog(), const _BrokenLog()]) {
        SharedPreferences.setMockInitialValues({});
        await open([loaded('a'), reloaded(1000 + postponeStepSec)], log: log);
        harness.repository.postponeOutcome = () async => PostponeOutcome.failed;
        await send(const DeckStudyPostponeRequested(1));
        harness.repository.postponeOutcome = () async =>
            PostponeOutcome.conflict;
        await send(const DeckStudyPostponeRequested(1));

        expect(state().postponePreview, isNull);
        expect(state().cardDetail!.card.id, 'b');
        expect(
          await const PostponePromptLog().isAnswered('d1', now),
          log is! _BrokenLog,
        );
      }
    });

    for (final (name, queueStart, isApplied) in [
      ('was applied before', 900 + postponeStepSec, true),
      ('was refused', 900, false),
    ]) {
      test('a skip in a deck never reviewed that $name', () async {
        PostponePreview unseen(int queueStart) => PostponePreview(
          latestReview: null,
          queueStart: queueStart,
          breakSteps: 0,
          options: _preview.options,
        );
        final result = DeckStudyLoadResult(
          cardDetail: sampleCardDetail(id: 'a'),
          postponeSuggested: true,
        );
        await open([result, result], preview: () async => unseen(900));
        harness.repository
          ..postponeOutcome = (() async => PostponeOutcome.conflict)
          ..postponePreview = () async => unseen(queueStart);
        await send(const DeckStudyPostponeRequested(1));

        expect(harness.repository.postponeRequests, [
          (steps: 1, latestReview: null, queueStart: 900),
        ]);
        expect(state().postponePreview, isApplied ? isNull : unseen(900));
        expect(
          await const PostponePromptLog().isAnswered('d1', now),
          isApplied,
        );
      });
    }

    for (final (name, latest, queueStart) in [
      ('only unseen cards', 1000, 900 + postponeStepSec),
      ('seen cards', 1000 + postponeStepSec, 900),
    ]) {
      // The card response may still name the time of the last real review.
      test('the preview shows that $name were moved before', () async {
        await open([loaded('a'), reloaded(1000)]);
        harness.repository
          ..postponeOutcome = (() async => PostponeOutcome.conflict)
          ..postponePreview = () async => PostponePreview(
            latestReview: latest,
            queueStart: queueStart,
            breakSteps: 1,
            options: _preview.options,
          );
        await send(const DeckStudyPostponeRequested(1));

        expect(state().postponePreview, isNull);
        expect(state().cardDetail!.card.id, 'b');
        expect(await const PostponePromptLog().isAnswered('d1', now), isTrue);
      });
    }

    for (final (name, retried, latest) in [
      ('nothing was applied', 1, 1000),
      ('another amount was applied', 2, 1000 + postponeStepSec),
    ]) {
      test('a conflict after a failure asks again when $name', () async {
        await open([loaded('a'), reloaded(latest)]);
        harness.repository.postponeOutcome = () async => PostponeOutcome.failed;
        await send(const DeckStudyPostponeRequested(1));
        harness.repository.postponeOutcome = () async =>
            PostponeOutcome.conflict;
        await send(DeckStudyPostponeRequested(retried));

        expect(state().postponePreview, _preview);
        expect(await const PostponePromptLog().isAnswered('d1', now), isFalse);
      });
    }

    for (final (name, failure) in [
      ('failed', const DeckStudyLoadResult(cardDetail: null, loadFailed: true)),
      (
        'outdated',
        const DeckStudyLoadResult(cardDetail: null, localCopyOutdated: true),
      ),
    ]) {
      test('a $name reload after a conflict still offers it later', () async {
        await open([loaded('a'), failure, loaded('b')]);
        harness.repository.postponeOutcome = () async =>
            PostponeOutcome.conflict;
        await send(const DeckStudyPostponeRequested(1));
        expect(state().postponePreview, isNull);

        await send(const DeckStudyReloadRequested());
        expect(state().postponePreview, _preview);
      });
    }

    test('a failed request keeps the prompt for another try', () async {
      await open([loaded('a'), loaded('b')]);
      harness.repository.postponeOutcome = () async => PostponeOutcome.failed;
      await send(const DeckStudyPostponeRequested(1));
      expect(state().postponePreview, _preview);
      expect(state().errorMessage, 'postpone_failed');
      expect(state().isLoading, isFalse);

      harness.repository.postponeOutcome = () async => throw StateError('x');
      await send(const DeckStudyPostponeRequested(1));
      expect(state().postponePreview, _preview);
      expect(state().errorMessage, 'postpone_failed');

      // It may have been applied, so declining reloads too.
      await send(const DeckStudyPostponeDeclined());
      expect(state().postponePreview, isNull);
      expect(state().cardDetail!.card.id, 'b');
    });

    test('the answer is saved before the cards load again', () async {
      final gate = Completer<DeckStudyLoadResult>();
      await open([loaded('a')]);
      harness.repository.loadGate = gate.future;
      await send(const DeckStudyPostponeRequested(1));

      expect(state().isLoading, isTrue);
      expect(await const PostponePromptLog().isAnswered('d1', now), isTrue);
      gate.complete(loaded('b'));
      await pumpEventQueue();
      expect(state().cardDetail!.card.id, 'b');
    });

    test('an answer that cannot be saved still closes the prompt', () async {
      await open([loaded('a'), loaded('b')], log: const _BrokenLog());
      await send(const DeckStudyPostponeRequested(1));

      expect(state().postponePreview, isNull);
      expect(state().cardDetail!.card.id, 'b');
    });

    test('an edit while the prompt is open loads the preview again', () async {
      await open([loaded('a')]);
      const changed = PostponePreview(
        latestReview: 1000,
        breakSteps: 1,
        options: [
          PostponeOption(dueReviews: 31, dueNew: 0),
          PostponeOption(dueReviews: 11, dueNew: 0),
        ],
      );
      harness.repository.postponePreview = () async => changed;

      await send(const DeckStudyReloadRequested());

      expect(state().postponePreview, changed);
    });

    test('answers without a prompt do nothing', () async {
      await open([loaded('a', suggested: false)]);

      await send(const DeckStudyPostponeRequested(1));
      await send(const DeckStudyPostponeDeclined());

      expect(harness.repository.postponeRequests, isEmpty);
      expect(harness.repository.loadCalls, 1);
    });

    test('shows when the downloaded cards could not be updated', () async {
      await open([
        loaded('a'),
        const DeckStudyLoadResult(cardDetail: null, localCopyOutdated: true),
        loaded('b'),
      ]);
      await send(const DeckStudyPostponeRequested(1));
      expect(state().cardDetail, isNull);
      expect(state().localCopyOutdated, isTrue);

      await send(const DeckStudyStarted());
      expect(state().localCopyOutdated, isFalse);
      expect(state().cardDetail!.card.id, 'b');
    });
  });

  group('returning to the open deck', () {
    const recent = Duration(hours: 1);

    test('does nothing before three days without a review', () async {
      await open([loaded('a', since: recent, suggested: false)]);

      now = now.add(const Duration(days: 3, hours: -1, seconds: -1));
      await send(const DeckStudyReturned());

      expect(harness.repository.loadCalls, 1);
    });

    test('requests the card again before accepting an answer', () async {
      await open([loaded('a', since: recent, suggested: false), loaded('b')]);
      final states = <DeckStudyState>[];
      final sub = harness.bloc.stream.listen(states.add);
      addTearDown(sub.cancel);

      now = now.add(const Duration(days: 3, hours: -1));
      harness.bloc
        ..add(const DeckStudyReturned())
        ..add(const DeckStudyNextCardRequested());
      await pumpEventQueue();

      expect(states.first.isLoading, isTrue);
      expect(harness.repository.submitRequests, isEmpty);
      expect(state().postponePreview, _preview);
      expect(state().cardDetail!.card.id, 'b');
    });

    test(
      'a deck never reviewed goes by the last load that could prompt',
      () async {
        DeckStudyLoadResult unseen(String id, {required bool suggested}) =>
            DeckStudyLoadResult(
              cardDetail: sampleCardDetail(id: id),
              postponeSuggested: suggested,
            );
        await open([
          unseen('a', suggested: false),
          unseen('a', suggested: true),
          const DeckStudyLoadResult(cardDetail: null, loadFailed: true),
          unseen('b', suggested: true),
        ]);

        // Neither a short look at the app nor an edit restarts the three days.
        now = now.add(const Duration(days: 1));
        await send(const DeckStudyReloadRequested());
        for (final (wait, loads) in [
          (const Duration(days: 1), 2),
          (const Duration(days: 1, seconds: -1), 2),
          (const Duration(seconds: 1), 3),
          (const Duration(seconds: 10), 4),
        ]) {
          expect(state().postponePreview, isNull);
          now = now.add(wait);
          await send(DeckStudyReturned(away: wait));
          expect(harness.repository.loadCalls, loads);
        }

        expect(state().postponePreview, _preview);
        expect(state().cardDetail!.card.id, 'b');
      },
    );

    test('shows the new card when no prompt is suggested', () async {
      await open([
        loaded('a', since: recent, suggested: false),
        loaded('b', suggested: false),
      ]);

      now = now.add(const Duration(days: 5));
      await send(const DeckStudyReturned());

      expect(state().postponePreview, isNull);
      expect(state().cardDetail!.card.id, 'b');
    });

    for (final (name, failure) in [
      (
        'a failed request',
        const DeckStudyLoadResult(cardDetail: null, loadFailed: true),
      ),
      (
        'no connection',
        const DeckStudyLoadResult(cardDetail: null, needsDownload: true),
      ),
      (
        'an outdated copy',
        const DeckStudyLoadResult(cardDetail: null, localCopyOutdated: true),
      ),
    ]) {
      for (final (action, event) in [
        ('a retry', const DeckStudyStarted()),
        ('the next return', const DeckStudyReturned()),
        ('another tag', const DeckStudyTagFilterChanged('t1')),
      ]) {
        test('$name takes the old card away until $action works', () async {
          await open([
            DeckStudyLoadResult(
              cardDetail: sampleCardDetail(id: 'a'),
              nextCardDetail: sampleCardDetail(id: 'next'),
              latestReview: secondsAgo(recent),
            ),
            failure,
            loaded('b'),
          ]);

          now = now.add(const Duration(days: 5));
          await send(const DeckStudyReturned());
          expect(state().cardDetail, isNull);
          expect(state().prefetchedCard, isNull);
          expect(state().loadFailed, failure.loadFailed);
          expect(state().needsDownload, failure.needsDownload);
          expect(state().localCopyOutdated, failure.localCopyOutdated);
          expect(state().isLoading, isFalse);

          await send(event);
          expect(state().cardDetail!.card.id, 'b');
          expect(state().postponePreview, _preview);
        });
      }
    }

    test('an answer restarts the three days', () async {
      await open([loaded('a', suggested: false)]);
      now = now.add(const Duration(days: 1));
      harness.repository.loadError = StateError('offline');
      await send(const DeckStudyNextCardRequested());
      final calls = harness.repository.loadCalls;

      now = now.add(const Duration(days: 2));
      await send(const DeckStudyReturned());
      expect(harness.repository.loadCalls, calls);

      now = now.add(const Duration(days: 1));
      await send(const DeckStudyReturned());
      expect(harness.repository.loadCalls, calls + 1);
    });

    test('a refill for an earlier card does not age the break', () async {
      DeckStudyLoadResult card(String id, {String? next}) =>
          DeckStudyLoadResult(
            cardDetail: sampleCardDetail(id: id),
            nextCardDetail: next == null ? null : sampleCardDetail(id: next),
          );
      await open([card('a', next: 'b'), card('unused'), card('c')]);
      final refill = Completer<DeckStudyLoadResult>();
      harness.repository.loadGate = refill.future;
      await send(const DeckStudyNextCardRequested());
      harness.repository.loadGate = null;
      final afterA = secondsAgo(Duration.zero);
      now = now.add(const Duration(days: 1));
      await send(const DeckStudyNextCardRequested());
      expect(state().cardDetail!.card.id, 'c');
      refill.complete(
        DeckStudyLoadResult(
          cardDetail: sampleCardDetail(id: 'b'),
          latestReview: afterA,
        ),
      );
      await pumpEventQueue();
      final calls = harness.repository.loadCalls;

      now = now.add(const Duration(days: 2));
      await send(const DeckStudyReturned());

      expect(harness.repository.loadCalls, calls);
    });

    test('a refill from before a reload does not replace its cards', () async {
      DeckStudyLoadResult card(String id, String next) => DeckStudyLoadResult(
        cardDetail: sampleCardDetail(id: id),
        nextCardDetail: sampleCardDetail(id: next),
        latestReview: secondsAgo(Duration.zero),
      );
      await open([card('a', 'b'), card('unused', 'x'), card('b', 'new')]);
      final refill = Completer<DeckStudyLoadResult>();
      harness.repository.loadGate = refill.future;
      await send(const DeckStudyNextCardRequested());
      harness.repository.loadGate = null;

      now = now.add(const Duration(days: 5));
      await send(const DeckStudyReturned());
      expect(state().cardDetail!.card.id, 'b');
      expect(state().prefetchedCard!.card.id, 'new');

      refill.complete(card('b', 'old'));
      await pumpEventQueue();
      expect(state().prefetchedCard!.card.id, 'new');
    });

    for (final (name, check) in <(String, bool Function())>[
      ('changed', () => false),
      ('unreadable', () => throw StateError('store broken')),
    ]) {
      test('a prefetched card whose copy is $name is not shown', () async {
        await open([
          DeckStudyLoadResult(
            cardDetail: sampleCardDetail(id: 'a'),
            nextCardDetail: sampleCardDetail(id: 'b'),
          ),
          const DeckStudyLoadResult(cardDetail: null, localCopyOutdated: true),
        ]);
        harness.repository.cardCurrent = (_) => check();

        await send(const DeckStudyNextCardRequested());

        // The review itself counts; only the next card is taken away.
        expect(harness.repository.submitRequests.single.cardId, 'a');
        expect(state().cardDetail, isNull);
        expect(state().prefetchedCard, isNull);
        expect(state().localCopyOutdated, isTrue);
        expect(state().cardsStudied, 1);
      });
    }

    test('hiding a card leaves the break as it is', () async {
      await open([loaded('a', since: recent, suggested: false)]);
      now = now.add(const Duration(days: 2));
      harness.repository.loadError = StateError('offline');
      await send(const DeckStudyNextCardRequested(hideCurrentCard: true));
      final calls = harness.repository.loadCalls;

      now = now.add(const Duration(days: 1));
      await send(const DeckStudyReturned());
      expect(harness.repository.loadCalls, calls + 1);
    });

    test('checks once per day while the break lasts', () async {
      await open([loaded('a')]);
      await send(const DeckStudyPostponeDeclined());
      await send(const DeckStudyReturned());
      expect(harness.repository.loadCalls, 1);

      now = now.add(const Duration(days: 1));
      await send(const DeckStudyReturned());
      expect(harness.repository.loadCalls, 2);
      expect(state().postponePreview, _preview);
    });

    test('offers again the same day without touching the card', () async {
      await open([
        loaded('a'),
        loaded('a'),
        loaded('a'),
      ], preview: () async => null);
      final before = state();

      await send(const DeckStudyReturned());
      expect(state().cardDetail!.card.id, before.cardDetail!.card.id);
      expect(state().postponePreview, isNull);

      harness.repository.postponePreview = () async => _preview;
      await send(const DeckStudyReturned());
      expect(state().postponePreview, _preview);
      expect(state().cardDetail!.card.id, 'a');
      expect(harness.repository.loadCalls, 3);
    });

    test('offers a backlog again without a break', () async {
      await open([
        loaded('a', since: recent),
        loaded('a', since: recent),
      ], preview: () async => null);
      expect(state().postponePreview, isNull);

      harness.repository.postponePreview = () async => _preview;
      await send(const DeckStudyReturned());

      expect(state().postponePreview, _preview);
      expect(state().cardDetail!.card.id, 'a');
      expect(harness.repository.loadCalls, 2);
    });

    test('does not offer again after the break ended elsewhere', () async {
      await open([
        loaded('a'),
        loaded('a', since: recent, suggested: false),
      ], preview: () async => null);

      harness.repository.postponePreview = () async => _preview;
      await send(const DeckStudyReturned());

      expect(state().postponePreview, isNull);
      expect(state().cardDetail!.card.id, 'a');
    });

    for (final (name, failure) in const [
      ('fails', DeckStudyLoadResult(cardDetail: null, loadFailed: true)),
      (
        'is offline',
        DeckStudyLoadResult(cardDetail: null, needsDownload: true),
      ),
    ]) {
      test('keeps card and offer when the same-day reload $name', () async {
        await open([
          loaded('a'),
          failure,
          loaded('b'),
        ], preview: () async => null);
        final before = state();

        await send(const DeckStudyReturned());
        expect(state(), before);

        harness.repository.postponePreview = () async => _preview;
        await send(const DeckStudyReturned());
        expect(state().postponePreview, _preview);
        expect(state().cardDetail!.card.id, 'b');
      });
    }

    test('shows why a reload failed when no card is left', () async {
      await open([
        loaded('a'),
        const DeckStudyLoadResult(cardDetail: null, localCopyOutdated: true),
        const DeckStudyLoadResult(cardDetail: null, loadFailed: true),
      ], preview: () async => null);

      await send(const DeckStudyReturned());
      await send(const DeckStudyReturned());
      expect(state().loadFailed, isTrue);
      expect(state().localCopyOutdated, isFalse);
      expect(state().isLoading, isFalse);
    });

    test('shows edited content and keeps the chosen interval', () async {
      final edited = sampleCardDetail(id: 'a');
      await open([
        loaded('a'),
        DeckStudyLoadResult(
          cardDetail: edited.copyWith(
            card: edited.card.copyWith(
              front: edited.card.back,
              back: edited.card.front,
              template: const [
                [1],
                [0],
              ],
            ),
          ),
          latestReview: secondsAgo(const Duration(days: 10)),
          postponeSuggested: true,
        ),
      ], preview: () async => null);
      final before = state();
      final chosen = before.minInterval + 1;
      await send(DeckStudyIntervalSelected(chosen, cardId: 'a'));

      await send(const DeckStudyReturned());
      final card = state().cardDetail!.card;
      expect(card.front, same(edited.card.back));
      expect(card.back, same(edited.card.front));
      expect(card.template, const [
        [1],
        [0],
      ]);
      expect(state().selectedInterval, chosen);
      expect(state().cardsStudied, before.cardsStudied);
    });

    test('takes over the next card when the shown one is unchanged', () async {
      DeckStudyLoadResult withNext(String? next) => DeckStudyLoadResult(
        cardDetail: sampleCardDetail(id: 'a'),
        nextCardDetail: next == null ? null : sampleCardDetail(id: next),
        refreshedDueCardsCount: 30,
        latestReview: secondsAgo(const Duration(days: 10)),
        postponeSuggested: true,
      );
      await open([
        withNext('old'),
        withNext('new'),
        withNext(null),
      ], preview: () async => null);
      expect(state().prefetchedCard!.card.id, 'old');

      await send(const DeckStudyReturned());
      expect(state().cardDetail!.card.id, 'a');
      expect(state().prefetchedCard!.card.id, 'new');

      await send(const DeckStudyReturned());
      expect(state().prefetchedCard, isNull);
    });

    test('shows an outdated copy when the same-day reload finds one', () async {
      await open([
        loaded('a'),
        const DeckStudyLoadResult(cardDetail: null, localCopyOutdated: true),
      ], preview: () async => null);

      await send(const DeckStudyReturned());
      expect(state().localCopyOutdated, isTrue);
      expect(state().cardDetail, isNull);
    });

    test('shows the card left due after another device reviewed', () async {
      await open([
        loaded('a'),
        loaded('b', due: 29),
      ], preview: () async => null);

      await send(const DeckStudyReturned());
      expect(state().cardDetail!.card.id, 'b');
      expect(state().refreshedDueCardsCount, 29);
    });

    test('applies a refreshed schedule of the same card on return', () async {
      final refreshed = sampleCardDetail(id: 'a');
      await open([
        loaded('a'),
        DeckStudyLoadResult(
          cardDetail: refreshed.copyWith(
            card: refreshed.card.copyWith(dueDate: 100, lastReview: 50),
          ),
          refreshedDueCardsCount: 29,
          latestReview: secondsAgo(const Duration(days: 10)),
          postponeSuggested: true,
        ),
      ], preview: () async => null);

      await send(const DeckStudyReturned());
      expect(state().cardDetail!.card.dueDate, 100);
      expect(state().cardDetail!.card.lastReview, 50);
      expect(state().refreshedDueCardsCount, 29);
    });

    test('applies a hidden refresh of the same card on return', () async {
      await open([
        loaded('a'),
        DeckStudyLoadResult(
          cardDetail: sampleCardDetail(id: 'a', hidden: true),
          refreshedDueCardsCount: 29,
          latestReview: secondsAgo(const Duration(days: 10)),
          postponeSuggested: true,
        ),
      ], preview: () async => null);

      await send(const DeckStudyReturned());
      expect(state().cardDetail!.card.hidden, isTrue);
    });

    test('takes away a card that is no longer due on return', () async {
      await open([
        loaded('a'),
        const DeckStudyLoadResult(
          cardDetail: null,
          refreshedDueCardsCount: 0,
          postponeSuggested: false,
        ),
      ], preview: () async => null);

      await send(const DeckStudyReturned());
      expect(state().cardDetail, isNull);
      expect(state().refreshedDueCardsCount, 0);
    });

    test('holds answers while a pending preview loads', () async {
      await open([loaded('a'), loaded('a')], preview: () async => null);
      final gate = Completer<PostponePreview?>();
      harness.repository.postponePreview = () => gate.future;
      harness.bloc
        ..add(const DeckStudyReturned())
        ..add(const DeckStudyNextCardRequested());
      await pumpEventQueue();

      expect(state().isLoading, isFalse);
      expect(state().cardDetail!.card.id, 'a');
      expect(harness.repository.submitRequests, isEmpty);
      gate.complete(_preview);
      await pumpEventQueue();
      expect(state().postponePreview, _preview);
      expect(state().isLoading, isFalse);
    });

    test('an applied skip is recognized once a preview loads', () async {
      await open([loaded('a'), loaded('b', since: recent)]);
      harness.repository
        ..postponeOutcome = (() async => PostponeOutcome.conflict)
        ..postponePreview = () async => throw StateError('x');
      await send(const DeckStudyPostponeRequested(1));
      expect(state().postponePreview, isNull);

      harness.repository.postponePreview = () async => PostponePreview(
        latestReview: _preview.latestReview,
        queueStart: _preview.queueStart! + postponeStepSec,
        breakSteps: 1,
        options: _preview.options,
      );
      for (var i = 0; i < 2; i++) {
        await send(const DeckStudyReturned());
        expect(state().postponePreview, isNull);
      }
      expect(await const PostponePromptLog().isAnswered('d1', now), isTrue);
    });

    test('a refused skip is forgotten once none is suggested', () async {
      await open([
        loaded('a'),
        loaded('b', since: recent),
        loaded('b', since: recent, suggested: false),
        loaded('b'),
      ]);
      harness.repository
        ..postponeOutcome = (() async => PostponeOutcome.conflict)
        ..postponePreview = () async => throw StateError('x');
      await send(const DeckStudyPostponeRequested(1));
      await send(const DeckStudyReturned());
      expect(state().postponePreview, isNull);

      final later = PostponePreview(
        latestReview: _preview.latestReview,
        queueStart: _preview.queueStart! + postponeStepSec,
        breakSteps: 1,
        options: _preview.options,
      );
      harness.repository.postponePreview = () async => later;
      now = now.add(const Duration(days: 5));
      await send(const DeckStudyReturned());
      expect(state().postponePreview, later);
    });

    for (final since in [const Duration(days: 10), recent]) {
      test('a review ends a pending prompt, last one $since ago', () async {
        await open([loaded('a', since: since)], preview: () async => null);
        harness.repository.loadError = StateError('offline');
        await send(const DeckStudyNextCardRequested());

        harness.repository.postponePreview = () async => _preview;
        await send(const DeckStudyReturned());
        expect(state().postponePreview, isNull);
      });
    }

    test('starts the progress over', () async {
      await open([
        loaded('a', since: recent, suggested: false, due: 20),
        loaded('b', since: recent, suggested: false, due: 19),
        loaded('c', suggested: false, due: 300),
      ]);
      await send(const DeckStudyNextCardRequested());
      expect((state().cardsStudied, state().sessionDueTarget), (1, 20));

      now = now.add(const Duration(days: 5));
      await send(const DeckStudyReturned());

      expect((state().cardsStudied, state().sessionDueTarget), (0, 300));
    });

    test('a break answered on an earlier visit is not checked again', () async {
      await open([loaded('a')]);
      await send(const DeckStudyPostponeDeclined());
      await open([loaded('a')]);

      await send(const DeckStudyReturned());

      expect(harness.repository.loadCalls, 1);
    });
  });

  test('an interval for another card is not equal', () {
    expect(
      DeckStudyIntervalSelected(60, cardId: 'a'),
      isNot(DeckStudyIntervalSelected(60, cardId: 'b')),
    );
  });

  test('postpone events compare by value', () {
    expect(
      const DeckStudyPostponeRequested(2),
      const DeckStudyPostponeRequested(2),
    );
    expect(
      const DeckStudyPostponeRequested(2),
      isNot(const DeckStudyPostponeRequested(3)),
    );
  });
}
