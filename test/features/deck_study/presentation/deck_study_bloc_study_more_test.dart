import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/data/daily_log.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/models/tag.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/card_test_samples.dart';
import '../../../helpers/fake_deck_study_bloc.dart';

const _more = StudyMore(
  unseen: 5,
  ahead: 3,
  seen: 9,
  deckDue: 0,
  deckUnseen: 5,
  nextDueIn: 480,
);
const _done = DeckStudyLoadResult(
  cardDetail: null,
  refreshedDueCardsCount: 0,
  more: _more,
);
const _none = DeckStudyLoadResult(cardDetail: null);
const _failed = DeckStudyLoadResult(cardDetail: null, loadFailed: true);
const _preview = PostponePreview(
  latestReview: 1000,
  breakSteps: 1,
  options: [
    PostponeOption(dueReviews: 30, dueNew: 0),
    PostponeOption(dueReviews: 10, dueNew: 0),
  ],
);

DeckStudyLoadResult _card(String id, {String? next, int due = 1}) =>
    DeckStudyLoadResult(
      cardDetail: sampleCardDetail(id: id),
      nextCardDetail: next == null ? null : sampleCardDetail(id: next),
      refreshedDueCardsCount: due,
    );

void main() {
  late DateTime now;
  late FakeDeckStudyBlocHarness harness;
  DeckStudyState state() => harness.bloc.state;
  String? shown() => state().cardDetail?.card.id;
  List<StudyMode?> modes() => harness.repository.loadModes;

  Future<void> send(DeckStudyEvent event) async {
    harness.bloc.add(event);
    await pumpEventQueue();
  }

  Future<void> open(List<DeckStudyLoadResult> results) async {
    harness = FakeDeckStudyBlocHarness(
      deckId: 'd1',
      loadResults: results,
      startImmediately: false,
      now: () => now,
    );
    addTearDown(harness.dispose);
    harness.repository.postponePreview = () async => _preview;
    await send(const DeckStudyStarted());
  }

  Future<void> review() => send(const DeckStudyNextCardRequested());
  Future<void> study(StudyMode mode, {int batchSize = 0}) =>
      send(DeckStudyMoreRequested(mode, batchSize: batchSize));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 12, 28, 9);
  });

  test('a missing meta.more shows no done screen', () async {
    await open([_none]);
    expect(state().done, isNull);
    expect(modes(), [StudyMode.due]);
  });

  test('the countdown leaves out the time since the response', () async {
    DeckStudyLoadResult answered(int secondsAgo) => DeckStudyLoadResult(
      cardDetail: null,
      more: _more,
      sinceResponse: _Elapsed(Duration(seconds: secondsAgo)),
    );
    await open([answered(30), answered(500)]);
    expect(state().done!.more, _more.after(const Duration(seconds: 30)));
    expect(state().done!.more.nextDueIn, 450);

    harness.bloc.markReturned();
    await pumpEventQueue();
    expect(state().done!.more.nextDueIn, 0);
  });

  group('celebration', () {
    test(
      'plays after the last due card, once a day per deck and tag',
      () async {
        await open([_card('a'), _done, _card('b'), _done, _card('c'), _done]);
        await review();
        expect(state().done!.isCelebrated, isTrue);

        await send(const DeckStudyDueRequested());
        await review();
        expect(state().done!.isCelebrated, isFalse);

        await send(const DeckStudyTagFilterChanged('t1'));
        await review();
        expect(state().done!.isCelebrated, isTrue);

        now = now.add(const Duration(days: 1));
        await open([_card('a'), _done]);
        await review();
        expect(state().done!.isCelebrated, isTrue);
      },
    );

    test('does not play without a review', () async {
      await open([_done]);
      expect(state().done!.isCelebrated, isFalse);

      await open([_card('a'), _done]);
      await send(const DeckStudyNextCardRequested(hideCurrentCard: true));
      expect(state().done!.isCelebrated, isFalse);
    });

    test('is skipped when the day cannot be saved', () async {
      harness = FakeDeckStudyBlocHarness(
        deckId: 'd1',
        loadResults: [_card('a'), _done],
        celebrationLog: const _BrokenLog(),
      );
      addTearDown(harness.dispose);
      await pumpEventQueue();
      await review();
      expect(state().done!.isCelebrated, isFalse);
    });
  });

  group('studying more', () {
    test(
      'keeps its mode and returns to due cards when none are left',
      () async {
        await open([_done, _card('a', next: 'b'), _card('b'), _none, _done]);
        await study(StudyMode.ahead);
        expect(shown(), 'a');
        expect(state().done, isNull);

        await review();
        expect(shown(), 'b');
        await review();
        expect(state().mode, StudyMode.due);
        expect(state().done!.more, _more);
        expect(state().done!.isCelebrated, isFalse);
        expect(modes(), [
          StudyMode.due,
          StudyMode.ahead,
          StudyMode.ahead,
          StudyMode.ahead,
          StudyMode.due,
        ]);
      },
    );

    test('review again repeats a single card until stopped', () async {
      await open([_done, _card('a'), _card('a'), _card('a'), _done]);
      await study(StudyMode.again);
      await review();
      await review();
      expect(shown(), 'a');
      expect(state().mode, StudyMode.again);

      await send(const DeckStudyDueRequested());
      expect(state().mode, StudyMode.due);
      expect(state().done, isNotNull);
    });

    group('review again', () {
      (int, int) progress() => (state().batchReviewed, state().batchSize);
      DeckStudyLoadResult unseen(String id) {
        final detail = sampleCardDetail(id: id);
        return DeckStudyLoadResult(
          cardDetail: detail.copyWith(
            card: detail.card.copyWith(lastReview: 1000, dueDate: 1001),
          ),
        );
      }

      test('counts each card once', () async {
        await open([_done, _card('a'), _card('b'), _card('a'), _card('b')]);
        await study(StudyMode.again);
        expect(progress(), (0, 9));
        await review();
        expect(progress(), (1, 9));
        await review();
        await review();
        expect(progress(), (2, 9));
      });

      test('choosing it again starts over', () async {
        await open([_done, _card('a'), _card('b'), _done, _card('a')]);
        await study(StudyMode.again);
        await review();
        await send(const DeckStudyDueRequested());
        await study(StudyMode.again);
        expect(progress(), (0, 9));
      });

      test('hidden and deleted cards leave the total', () async {
        await open([_done, _card('a'), _card('a'), _card('b'), _card('c')]);
        await study(StudyMode.again);
        await review();
        await send(const DeckStudyNextCardRequested(hideCurrentCard: true));
        expect(progress(), (0, 8));
        await send(const DeckStudyDeleteCardRequested('b'));
        expect(progress(), (0, 7));
        await send(const DeckStudyDeleteCardRequested('other'));
        expect(progress(), (0, 7));
      });

      test('a card deleted after a reload replaced it leaves', () async {
        await open([_done, _card('a'), _card('b'), _card('c')]);
        await study(StudyMode.again);
        final asked = state().cardDetail!.card;
        await send(const DeckStudyLocalCopyResynced());
        expect(shown(), 'b');
        await send(DeckStudyDeleteCardRequested(asked.id, card: asked));
        expect(progress(), (0, 8));
      });

      test('an unseen card joins the total when reviewed', () async {
        await open([_done, unseen('a'), unseen('b'), _card('c')]);
        await study(StudyMode.again);
        await send(const DeckStudyNextCardRequested(hideCurrentCard: true));
        expect(progress(), (0, 9));
        await review();
        expect(progress(), (1, 10));
      });
    });

    test('learning stops at the chosen number of reviews', () async {
      await open([
        _done,
        _card('a', next: 'b'),
        _card('b', next: 'c'),
        _card('c', next: 'd'),
        _card('due', due: 4),
      ]);
      await study(StudyMode.unseen, batchSize: 2);
      await send(const DeckStudyNextCardRequested(hideCurrentCard: true));
      expect((shown(), state().batchReviewed), ('b', 0));
      await review();
      expect((shown(), state().batchReviewed), ('c', 1));

      await review();
      expect(shown(), 'due');
      expect(state().mode, StudyMode.due);
      expect(state().prefetchedCard, isNull);
      expect(state().sessionDueTarget, 4);
      expect(state().cardsStudied, 0);
    });

    test('a deleted card does not count', () async {
      await open([_done, _card('a'), _card('b')]);
      await study(StudyMode.unseen, batchSize: 2);
      await send(const DeckStudyDeleteCardRequested('a'));
      expect((shown(), state().batchReviewed), ('b', 0));
      expect(harness.repository.deletedCardIds, ['a']);
    });

    test('delete requests for different cards are not equal', () {
      const request = DeckStudyDeleteCardRequested('a');
      expect(request, isNot(const DeckStudyDeleteCardRequested('b')));
    });

    test('a second tap does not start over', () async {
      await open([_done, _card('a'), _card('b')]);
      harness.bloc.add(const DeckStudyMoreRequested(StudyMode.ahead));
      await study(StudyMode.ahead);
      expect(shown(), 'a');
      expect(harness.repository.loadCalls, 2);
    });

    test('a failed load keeps the mode for the retry', () async {
      await open([_done, _failed, _card('a')]);
      await study(StudyMode.ahead);
      expect(state().loadFailed, isTrue);
      await send(const DeckStudyStarted());
      expect(shown(), 'a');
      expect(modes().last, StudyMode.ahead);
    });

    test('a change of tag goes to the due cards of that tag', () async {
      await open([_done, _card('a', next: 'b'), _done]);
      await study(StudyMode.ahead);
      await send(const DeckStudyTagFilterChanged('t1'));
      expect(state().done, isNotNull);
      expect(state().prefetchedCard, isNull);
      expect(harness.repository.loadTagIds.last, 't1');
      expect(modes().last, StudyMode.due);
    });

    test('a late lookahead of an earlier mode is dropped', () async {
      await open([_done, _card('a', next: 'b'), _done]);
      await study(StudyMode.ahead);
      final late = Completer<DeckStudyLoadResult>();
      harness.repository.loadGate = late.future;
      await review();
      harness.repository.loadGate = Future.value(_done);
      await send(const DeckStudyDueRequested());

      late.complete(_card('x', next: 'y'));
      await pumpEventQueue();
      expect(state().done, isNotNull);
      expect(state().prefetchedCard, isNull);
    });
  });

  group('coming back', () {
    Future<void> leaveFor(Duration away) async {
      harness.bloc.markLeft();
      now = now.add(away);
      harness.bloc.markReturned();
      await pumpEventQueue();
    }

    test('after 12 hours ends studying more', () async {
      await open([_done, _card('a'), _card('due')]);
      await study(StudyMode.unseen, batchSize: 3);
      await leaveFor(const Duration(hours: 11, minutes: 59));
      expect(shown(), 'a');

      await leaveFor(const Duration(hours: 12));
      expect((shown(), state().mode), ('due', StudyMode.due));
    });

    test('without having left changes nothing', () async {
      await open([_done, _card('a')]);
      await study(StudyMode.ahead);
      harness.bloc.markReturned();
      await pumpEventQueue();
      expect(harness.repository.loadCalls, 2);
    });

    test('counts the time away also behind a slow request', () async {
      await open([_done, _card('a')]);
      await study(StudyMode.unseen, batchSize: 3);
      final slow = Completer<DeckStudyLoadResult>();
      harness.repository.loadGate = slow.future;
      await review();
      await leaveFor(const Duration(hours: 13));
      await leaveFor(const Duration(seconds: 2));

      harness.repository.loadGate = null;
      slow.complete(_card('b'));
      await pumpEventQueue();
      expect(state().mode, StudyMode.due);
    });

    test('shows a retry screen when the due cards cannot be loaded', () async {
      await open([_done, _card('a'), _failed]);
      await study(StudyMode.ahead);
      await leaveFor(const Duration(hours: 12));
      expect(shown(), isNull);
      expect(state().loadFailed, isTrue);
    });

    test('updates the counts of the done screen', () async {
      const fresh = StudyMore(
        unseen: 1,
        ahead: 0,
        seen: 2,
        deckDue: 0,
        deckUnseen: 1,
        nextDueIn: 60,
      );
      await open([
        _card('a'),
        _done,
        const DeckStudyLoadResult(cardDetail: null, more: fresh),
        _failed,
        _card('b'),
        _none,
      ]);
      await review();
      final before = state().done!;
      await leaveFor(const Duration(minutes: 1));
      expect(state().done!.more, fresh);
      expect(state().done!.isCelebrated, isTrue);
      expect(state().done!.load, isNot(before.load));

      await leaveFor(const Duration(seconds: 20));
      expect(state().done!.more, fresh.after(const Duration(seconds: 20)));
      expect(state().done!.isCelebrated, isTrue);

      await leaveFor(const Duration(minutes: 1));
      expect(state().done!.isCardDue, isTrue);
      expect(shown(), isNull);

      await leaveFor(const Duration(minutes: 1));
      expect(state().done, isNull);
    });

    test('counts down the time away before the answer arrives', () async {
      await open([_done]);
      harness.repository.loadGate = Completer<DeckStudyLoadResult>().future;
      now = now.add(const Duration(minutes: 5));
      await leaveFor(const Duration(minutes: 1));
      expect(state().done!.more.nextDueIn, 120);

      final kept = state();
      await leaveFor(const Duration(hours: -1));
      expect(state(), kept);

      await leaveFor(const Duration(hours: 2));
      expect(state().done!.more.nextDueIn, 0);
    });

    test(
      'starts the countdown over again when a slow answer arrives',
      () async {
        await open([_done]);
        final slow = Completer<DeckStudyLoadResult>();
        harness.repository.loadGate = slow.future;
        await leaveFor(const Duration(minutes: 1));
        final corrected = state().done!;
        expect(corrected.more.nextDueIn, 420);

        slow.complete(_done);
        await pumpEventQueue();
        expect(state().done!.more, _more);
        expect(state().done!.load, isNot(corrected.load));
      },
    );

    test('drops an answer that arrives after the user moved on', () async {
      await open([_done]);
      final late = Completer<DeckStudyLoadResult>();
      harness.repository.loadGate = late.future;
      await leaveFor(const Duration(minutes: 1));

      harness.repository.loadGate = Future.value(_card('a'));
      await study(StudyMode.ahead);
      late.complete(_done);
      await pumpEventQueue();
      expect(shown(), 'a');
      expect(state().done, isNull);
    });

    test('drops a prompt that is ready after the user moved on', () async {
      const suggested = DeckStudyLoadResult(
        cardDetail: null,
        more: _more,
        postponeSuggested: true,
      );
      await open([_done, suggested, _card('a')]);
      final late = Completer<PostponePreview?>();
      harness.repository.postponePreview = () => late.future;
      await leaveFor(const Duration(minutes: 1));
      await study(StudyMode.ahead);
      late.complete(_preview);
      await pumpEventQueue();
      expect(state().postponePreview, isNull);
      expect(shown(), 'a');
    });

    test('shows a suggested prompt, whose answer reloads the cards', () async {
      const suggested = DeckStudyLoadResult(
        cardDetail: null,
        more: _more,
        postponeSuggested: true,
      );
      await open([_done, suggested, _card('a')]);
      await leaveFor(const Duration(minutes: 1));
      expect(state().postponePreview, _preview);

      await send(const DeckStudyPostponeDeclined());
      expect(state().postponePreview, isNull);
      expect(shown(), 'a');
    });
  });

  group('tags', () {
    const saved = Tag(id: 't1', name: 'Saved', description: '');
    const fresh = Tag(id: 't1', name: 'Fresh', description: '');
    const other = Tag(id: 't2', name: 'Other', description: '');

    test('saved ones show first and stay when the refresh fails', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      final refresh = Completer<List<Tag>>();
      harness.repository
        ..savedTags = [saved]
        ..loadTags = () => refresh.future;
      await send(const DeckStudyStarted());
      expect(state().deckTags, [saved]);

      refresh.completeError(StateError('offline'));
      await pumpEventQueue();
      expect(state().deckTags, [saved]);
    });

    test('fresh ones replace the saved ones', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      harness.repository
        ..savedTags = [saved]
        ..loadTags = () async => [fresh];
      await send(const DeckStudyStarted());
      expect(state().deckTags, [fresh]);
    });

    test('are refreshed when an edit reloads the card', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      harness.repository.loadTags = () async => [saved];
      await send(const DeckStudyStarted());
      expect(state().deckTags, [saved]);

      harness.repository.loadTags = () async => [fresh];
      await send(const DeckStudyReloadRequested());
      expect(state().deckTags, [fresh]);
    });

    test('an older answer does not replace a newer one', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      final older = Completer<List<Tag>>();
      harness.repository.loadTags = () => older.future;
      await send(const DeckStudyStarted());

      harness.repository.loadTags = () async => [fresh];
      await send(const DeckStudyReloadRequested());
      older.complete([saved]);
      await pumpEventQueue();
      expect(state().deckTags, [fresh]);
    });

    test('an older answer shows when the newer one failed', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      final older = Completer<List<Tag>>();
      harness.repository.loadTags = () => older.future;
      await send(const DeckStudyStarted());

      harness.repository.loadTags = () async => throw StateError('offline');
      await send(const DeckStudyReloadRequested());
      older.complete([saved]);
      await pumpEventQueue();
      expect(state().deckTags, [saved]);
    });

    test('an older answer does not replace a newer empty one', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      final older = Completer<List<Tag>>();
      harness.repository.loadTags = () => older.future;
      await send(const DeckStudyStarted());

      harness.repository.loadTags = () async => [];
      await send(const DeckStudyReloadRequested());
      older.complete([saved]);
      await pumpEventQueue();
      expect(state().deckTags, isEmpty);
    });

    test('removing the last one clears the list and its filter', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      harness.repository.loadTags = () async => [saved];
      await send(const DeckStudyStarted());
      await send(const DeckStudyTagFilterChanged('t1'));
      expect(harness.repository.loadTagIds.last, 't1');

      harness.repository.loadTags = () async => [];
      await send(const DeckStudyTagsRequested());
      expect(state().deckTags, isEmpty);
      expect(state().activeTagId, isNull);
      expect(harness.repository.loadTagIds.last, isNull);
    });

    for (final savedTags in [
      <Tag>[],
      [other],
    ]) {
      test('starting again keeps the filter (saved: $savedTags)', () async {
        harness = FakeDeckStudyBlocHarness(
          deckId: 'd1',
          startImmediately: false,
        );
        addTearDown(harness.dispose);
        harness.repository.loadTags = () async => [saved];
        await send(const DeckStudyStarted());
        await send(const DeckStudyTagFilterChanged('t1'));

        harness.repository
          ..savedTags = savedTags
          ..loadTags = () async => throw StateError('offline');
        await send(const DeckStudyStarted());
        expect(state().deckTags, isNotEmpty);
        expect(state().activeTagId, 't1');
      });
    }

    test('starting again does not drop an answer on its way', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      final slow = Completer<List<Tag>>();
      harness.repository.loadTags = () => slow.future;
      await send(const DeckStudyStarted());

      harness.repository.loadTags = () async => throw StateError('offline');
      await send(const DeckStudyStarted());
      slow.complete([saved]);
      await pumpEventQueue();
      expect(state().deckTags, [saved]);
    });

    test('unreadable saved ones do not stop the refresh', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      harness.repository
        ..savedTagsError = StateError('store')
        ..loadTags = () async => [fresh];
      await send(const DeckStudyStarted());
      expect(state().deckTags, [fresh]);
    });

    test('a filter missing from newer saved ones is still removed', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      harness.repository
        ..savedTags = [saved]
        ..loadTags = () async => throw StateError('offline');
      await send(const DeckStudyStarted());
      await send(const DeckStudyTagFilterChanged('t1'));

      harness.repository
        ..savedTags = []
        ..loadTags = () async => [];
      await send(const DeckStudyStarted());
      expect(state().activeTagId, isNull);
    });

    test('one removed while its pick waits is not studied', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      harness.repository.loadTags = () async => [saved];
      await send(const DeckStudyStarted());

      final slowCard = Completer<DeckStudyLoadResult>();
      harness.repository
        ..loadTags = (() async => [])
        ..loadGate = slowCard.future;
      await send(const DeckStudyReloadRequested());
      await send(const DeckStudyTagFilterChanged('t1'));
      slowCard.complete(_done);
      await pumpEventQueue();
      expect(state().deckTags, isEmpty);
      expect(state().activeTagId, isNull);
      expect(harness.repository.loadTagIds, everyElement(isNull));
    });

    test('one that is back in time stays the filter', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      harness.repository.loadTags = () async => [saved];
      await send(const DeckStudyStarted());
      await send(const DeckStudyTagFilterChanged('t1'));

      await send(const DeckStudyActiveTagRemoved('t1'));
      expect(state().activeTagId, 't1');
    });

    test('a removed one does not undo a newer pick', () async {
      harness = FakeDeckStudyBlocHarness(deckId: 'd1', startImmediately: false);
      addTearDown(harness.dispose);
      harness.repository.loadTags = () async => [saved, other];
      await send(const DeckStudyStarted());
      await send(const DeckStudyTagFilterChanged('t2'));
      final loads = harness.repository.loadCalls;

      await send(const DeckStudyActiveTagRemoved('t1'));
      expect(state().activeTagId, 't2');
      expect(harness.repository.loadCalls, loads);
    });
  });

  test('events and states compare by value', () {
    expect(
      const DeckStudyMoreRequested(StudyMode.unseen, batchSize: 2),
      isNot(const DeckStudyMoreRequested(StudyMode.unseen, batchSize: 3)),
    );
    expect(
      const StudyDone(more: _more, load: 1),
      isNot(const StudyDone(more: _more, load: 2)),
    );
  });
}

class _Elapsed extends Fake implements Stopwatch {
  _Elapsed(this.elapsed);

  @override
  final Duration elapsed;
}

class _BrokenLog extends DailyLog {
  const _BrokenLog() : super('broken');

  @override
  Future<void> add(String id, DateTime now) async =>
      throw StateError('storage full');
}
