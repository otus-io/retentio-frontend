import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/features/offline_learning/data/datasources/hive_offline_learning_store.dart';
import 'package:retentio/features/offline_learning/data/repositories/offline_first_deck_study_repository.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_fact.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/features/offline_learning/domain/repositories/offline_learning_store.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/models/tag.dart';

class _FakeRemote implements DeckStudyRepository {
  int loads = 0;
  int submits = 0;
  bool deleteResult = true;

  @override
  Future<bool> resyncLocalCopy(String deckId) async => false;

  @override
  Future<DeckStudyLoadResult> loadNextDueCard({
    required String deckId,
    String? tagId,
  }) async {
    loads++;
    return const DeckStudyLoadResult(cardDetail: null);
  }

  @override
  Future<bool> submitCard(DeckStudySubmitRequest request) async {
    submits++;
    return true;
  }

  @override
  Future<List<Tag>> loadDeckTags({required String deckId}) async => const [
    Tag(id: 't1', name: 'N5', description: ''),
  ];

  @override
  Future<bool> deleteCard({
    required String deckId,
    required String cardId,
  }) async => deleteResult;

  PostponePreview? preview;
  int previews = 0;
  PostponeOutcome outcome = PostponeOutcome.applied;
  int? movedAt;

  /// Runs while the postpone request is under way.
  Future<void> Function()? onPostpone;

  @override
  Future<PostponePreview?> loadPostponePreview(String deckId) async {
    previews++;
    return preview;
  }

  @override
  Future<PostponeResult> postpone({
    required String deckId,
    required int steps,
    required int latestReview,
  }) async {
    await onPostpone?.call();
    return (outcome: outcome, movedAt: movedAt);
  }
}

/// Fails the first deck lookup, then has no downloaded deck.
class _FlakyStore extends Fake implements OfflineLearningStore {
  int lookups = 0;

  @override
  Future<OfflineDeck?> getDeck(String id) async {
    if (++lookups == 1) throw StateError('read failed');
    return null;
  }
}

/// [_store] with [_onPutCards] running in place of a card write.
class _CardsHook extends Fake implements OfflineLearningStore {
  _CardsHook(this._store, this._onPutCards);

  final OfflineLearningStore _store;
  final Future<void> Function() _onPutCards;

  @override
  Future<OfflineDeck?> getDeck(String id) => _store.getDeck(id);

  @override
  Future<OfflineDeck?> updateDeck(
    String id,
    OfflineDeck? Function(OfflineDeck? current) change,
  ) => _store.updateDeck(id, change);

  @override
  Future<List<OfflineCard>> getCards(String id) => _store.getCards(id);

  @override
  Future<void> putCards(List<OfflineCard> cards) => _onPutCards();
}

const _now = 1000;

OfflineCard _card(String id, String factId, {int last = 0, int due = 2000}) =>
    OfflineCard(
      deckId: 'd1',
      id: id,
      factId: factId,
      template: const [
        [0],
        [1],
      ],
      lastReview: last,
      dueDate: due,
    );

void main() {
  late Directory dir;
  late HiveOfflineLearningStore store;
  late _FakeRemote remote;
  late int changes;
  late bool online;

  OfflineFirstDeckStudyRepository repo({
    Future<OfflineLearningStore?>? s,
    Future<bool> Function(String deckId)? refreshLocalCopy,
    Future<bool> Function(String deckId)? refreshLocalCards,
    Future<void> Function(String, Future<void> Function())? writeCards,
    void Function(String deckId)? onCardsMoved,
    Future<void> Function()? uploadQueue,
    int now = _now,
  }) => OfflineFirstDeckStudyRepository(
    store: s ?? Future.value(store),
    remote: remote,
    remoteMediaUrl: (id) => 'https://host/api/media/$id',
    onLocalChange: () => changes++,
    refreshLocalCopy: refreshLocalCopy,
    refreshLocalCards: refreshLocalCards,
    writeCards: writeCards,
    onCardsMoved: onCardsMoved,
    uploadQueue: uploadQueue,
    isOnline: () async => online,
    nowSec: () => now,
    newOperationId: () => 'op-1',
  );

  Future<void> seedReadyDeck() async {
    await store.putDeck(
      const OfflineDeck(
        id: 'd1',
        name: 'N5',
        fields: ['Word', 'Meaning'],
        downloadedAt: 1,
      ),
    );
    await store.putFacts(const [
      OfflineFact(
        deckId: 'd1',
        id: 'f1',
        entries: [
          FactEntry(text: '猫', audio: 'aud1'),
          FactEntry(text: 'cat', image: 'img1'),
        ],
        tagIds: ['t1'],
      ),
      OfflineFact(
        deckId: 'd1',
        id: 'f2',
        entries: [
          FactEntry(text: '犬'),
          FactEntry(text: 'dog'),
        ],
      ),
    ]);
    final audio = File('${dir.path}/aud1.mp3')..createSync();
    await store.putMediaPath('aud1', audio.path);
    await store.putMediaPath('img1', '${dir.path}/deleted.png');
  }

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('offline_repo');
    Hive.init(dir.path);
    store = await HiveOfflineLearningStore.open(accountId: 'u1');
    remote = _FakeRemote();
    changes = 0;
    online = true;
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    dir.deleteSync(recursive: true);
  });

  test('a failed deck lookup is tried again on the next load', () async {
    final repository = repo(s: Future.value(_FlakyStore()));

    await expectLater(
      repository.loadNextDueCard(deckId: 'd1'),
      throwsStateError,
    );
    await repository.loadNextDueCard(deckId: 'd1');

    expect(remote.loads, 1);
  });

  test('falls back to remote when the deck is not downloaded', () async {
    final r = repo();
    await r.loadNextDueCard(deckId: 'd1');
    expect(
      await r.submitCard(
        DeckStudySubmitRequest.hide(deckId: 'd1', cardId: 'c1'),
      ),
      isTrue,
    );
    await repo(s: Future.value(null)).loadNextDueCard(deckId: 'd1');
    expect(remote.loads, 2);
    expect(remote.submits, 1);
  });

  test('asks for a download when offline and not downloaded', () async {
    online = false;

    final result = await repo().loadNextDueCard(deckId: 'd1');

    expect(result.needsDownload, isTrue);
    expect(result.cardDetail, isNull);
    expect(remote.loads, 0);
  });

  test('offline, switches to a copy downloaded mid-session', () async {
    online = false;
    final r = repo();
    expect((await r.loadNextDueCard(deckId: 'd1')).needsDownload, isTrue);

    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1')]);
    final result = await r.loadNextDueCard(deckId: 'd1');

    expect(result.needsDownload, isFalse);
    expect(result.cardDetail!.card.id, 'c1');
    expect(remote.loads, 0);
  });

  test('online, switches to a copy that finished downloading', () async {
    final r = repo();
    await r.loadNextDueCard(deckId: 'd1');
    expect(remote.loads, 1);

    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1')]);
    final result = await r.loadNextDueCard(deckId: 'd1');
    final ok = await r.submitCard(
      DeckStudySubmitRequest.hide(deckId: 'd1', cardId: 'c1'),
    );

    expect(result.cardDetail!.card.id, 'c1');
    expect(ok, isTrue);
    expect(remote.loads, 1);
    expect(remote.submits, 0);
    expect(await store.getOperations(), hasLength(1));
  });

  test('a downloaded deck stays local for the session', () async {
    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1')]);
    final r = repo();
    await r.loadNextDueCard(deckId: 'd1');

    await store.putDeck(
      const OfflineDeck(id: 'd1', name: 'N5', fields: ['Word', 'Meaning']),
    );
    final result = await r.loadNextDueCard(deckId: 'd1');

    expect(result.cardDetail!.card.id, 'c1');
    expect(remote.loads, 0);
  });

  test('re-syncs a downloaded deck before dealing after a fact edit', () async {
    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1', due: 900)]);
    final refreshed = <String>[];
    final r = repo(
      refreshLocalCopy: (deckId) async {
        refreshed.add(deckId);
        await store.putDeck(
          const OfflineDeck(
            id: 'd1',
            name: 'N5',
            fields: ['Kanji', 'Meaning'],
            downloadedAt: 1,
          ),
        );
        await store.putFacts(const [
          OfflineFact(
            deckId: 'd1',
            id: 'f1',
            entries: [
              FactEntry(text: '猫!'),
              FactEntry(text: 'cat'),
            ],
          ),
        ]);
        return true;
      },
    );
    await r.loadNextDueCard(deckId: 'd1');
    expect(refreshed, isEmpty);

    expect(await r.resyncLocalCopy('d1'), isTrue);
    final card = (await r.loadNextDueCard(deckId: 'd1')).cardDetail!.card;

    expect(refreshed, ['d1']);
    expect(card.front.single.field, 'Kanji');
    expect(card.front.single.items.single.value, '猫!');
    expect(remote.loads, 0);
  });

  test('a refresh that did not complete is not reported as fresh', () async {
    await seedReadyDeck();

    final r = repo(refreshLocalCopy: (_) async => false);

    expect(await r.resyncLocalCopy('d1'), isFalse);
  });

  test('skips the re-sync offline or for a deck served remotely', () async {
    final refreshed = <String>[];
    Future<bool> refresh(String deckId) async {
      refreshed.add(deckId);
      return true;
    }

    expect(await repo().resyncLocalCopy('d1'), isFalse);
    expect(
      await repo(refreshLocalCopy: refresh).resyncLocalCopy('d1'),
      isFalse,
    );

    await seedReadyDeck();
    expect(await repo().resyncLocalCopy('d1'), isFalse);
    online = false;
    expect(
      await repo(refreshLocalCopy: refresh).resyncLocalCopy('d1'),
      isFalse,
    );

    expect(refreshed, isEmpty);
  });

  test('deals card and lookahead locally with media and counts', () async {
    await seedReadyDeck();
    await store.putCards([
      _card('c1', 'f1', due: 900),
      _card('c2', 'f2', due: 4000),
      _card('c3', 'missing-fact'),
    ]);

    final result = await repo().loadNextDueCard(deckId: 'd1');

    expect(remote.loads, 0);
    final card = result.cardDetail!.card;
    expect(card.id, 'c1');
    expect(card.front.single.field, 'Word');
    expect(card.front.single.items.map((i) => i.value), [
      '猫',
      '${dir.path}/aud1.mp3',
    ]);
    expect(card.back.single.items.last.value, 'https://host/api/media/img1');
    expect(result.nextCardDetail!.card.id, 'c2');
    expect(result.refreshedCardsCount, isNull);
    expect(result.refreshedDueCardsCount, 1);
  });

  test('imported deck resolves media by pinned version', () async {
    await seedReadyDeck();
    await store.putFacts(const [
      OfflineFact(
        deckId: 'd1',
        id: 'f1',
        entries: [
          FactEntry(text: '猫', audio: 'aud1'),
          FactEntry(image: 'img1', video: 'vid1'),
        ],
        mediaVersions: {'aud1': 5, 'img1': 3, 'vid1': 2},
      ),
    ]);
    final pinned = File('${dir.path}/aud1_v5.mp3')..createSync();
    await store.putMediaPath('aud1?v=5', pinned.path);
    await store.putCards([_card('c1', 'f1', due: 900)]);

    final card = (await repo().loadNextDueCard(deckId: 'd1')).cardDetail!.card;

    expect(card.front.single.items.last.value, pinned.path);
    expect(card.back.single.items.map((i) => i.value), [
      'https://host/api/media/img1?v=3',
      'https://host/api/media/vid1?v=2',
    ]);
  });

  test('tag filter keeps only cards of tagged facts', () async {
    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1'), _card('c2', 'f2', due: 1100)]);

    final result = await repo().loadNextDueCard(deckId: 'd1', tagId: 't1');

    expect(result.cardDetail!.card.id, 'c1');
    expect(result.nextCardDetail, isNull);
    expect(result.refreshedCardsCount, 1);
    expect(result.refreshedDueCardsCount, 0);
  });

  test('clamps a future last review and saves it', () async {
    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1', last: 1500, due: 1501)]);

    final result = await repo().loadNextDueCard(deckId: 'd1');

    expect(result.cardDetail!.card.lastReview, _now);
    expect((await store.getCards('d1')).single.lastReview, _now);
  });

  test('empty deck returns no card and total counts', () async {
    await seedReadyDeck();
    final result = await repo().loadNextDueCard(deckId: 'd1');
    expect(result.cardDetail, isNull);
    expect(result.refreshedCardsCount, 0);
    expect(result.refreshedDueCardsCount, 0);
  });

  test(
    'a review made after going offline uses a copy downloaded meanwhile',
    () async {
      final r = repo();
      await r.loadNextDueCard(deckId: 'd1');
      await seedReadyDeck();
      await store.putCards([_card('c1', 'f1')]);
      online = false;

      final ok = await r.submitCard(
        DeckStudySubmitRequest.hide(deckId: 'd1', cardId: 'c1'),
      );

      expect(ok, isTrue);
      expect(remote.submits, 0);
      expect(await store.getOperations(), hasLength(1));
    },
  );

  test(
    'a review offline without a download still goes to the remote',
    () async {
      online = false;

      await repo().submitCard(
        DeckStudySubmitRequest.hide(deckId: 'd1', cardId: 'c1'),
      );

      expect(remote.submits, 1);
    },
  );

  test('review updates the card and queues one operation', () async {
    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1')]);

    final ok = await repo().submitCard(
      DeckStudySubmitRequest.review(
        deckId: 'd1',
        cardId: 'c1',
        intervalSeconds: 600,
        lastReviewSeconds: 5000,
      ),
    );

    expect(ok, isTrue);
    expect(changes, 1);
    final card = (await store.getCards('d1')).single;
    expect(card.lastReview, _now);
    expect(card.dueDate, _now + 600);
    expect(card.dirty, isTrue);
    final op = (await store.getOperations()).single;
    expect(op.operationId, 'op-1');
    expect(op.type, StudySyncType.review);
    expect(op.toPatchBody(), {
      'card_id': 'c1',
      'interval': 600,
      'last_review': _now,
    });
  });

  test('hide marks the card hidden and queues a hide operation', () async {
    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1')]);

    await repo().submitCard(
      DeckStudySubmitRequest.hide(deckId: 'd1', cardId: 'c1'),
    );

    expect((await store.getCards('d1')).single.hidden, isTrue);
    expect((await store.getOperations()).single.toPatchBody(), {
      'card_id': 'c1',
      'hidden': true,
    });
  });

  test('submit for an unknown card fails without queueing', () async {
    await seedReadyDeck();
    final ok = await repo().submitCard(
      DeckStudySubmitRequest.hide(deckId: 'd1', cardId: 'nope'),
    );
    expect(ok, isFalse);
    expect(await store.getOperations(), isEmpty);
    expect(changes, 0);
  });

  test('default clock and id generator queue a usable operation', () async {
    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1')]);
    final r = OfflineFirstDeckStudyRepository(
      store: Future.value(store),
      remote: remote,
      remoteMediaUrl: (id) => id,
    );

    await r.submitCard(DeckStudySubmitRequest.hide(deckId: 'd1', cardId: 'c1'));

    final op = (await store.getOperations()).single;
    expect(op.operationId, startsWith('op-'));
    expect(op.createdAt, greaterThan(_now));
  });

  test(
    'delete removes the local card only when the server deleted it',
    () async {
      await store.putCards([_card('c1', 'f1'), _card('c2', 'f1')]);
      final r = repo();

      remote.deleteResult = false;
      expect(await r.deleteCard(deckId: 'd1', cardId: 'c1'), isFalse);
      expect(await store.getCards('d1'), hasLength(2));

      remote.deleteResult = true;
      expect(await r.deleteCard(deckId: 'd1', cardId: 'c1'), isTrue);
      expect((await store.getCards('d1')).single.id, 'c2');
    },
  );

  test('tags come from the remote repository', () async {
    final tags = await repo().loadDeckTags(deckId: 'd1');
    expect(tags.single.id, 't1');
  });

  test('downloaded decks cache tags online and serve them offline', () async {
    await seedReadyDeck();
    final r = repo();

    expect((await r.loadDeckTags(deckId: 'd1')).single.id, 't1');
    expect((await store.getDeck('d1'))!.tags.single.name, 'N5');

    online = false;
    expect((await r.loadDeckTags(deckId: 'd1')).single.id, 't1');
  });

  group('postpone', () {
    const day = Duration.secondsPerDay;
    const now = 100 * day;
    const latest = now - 3 * day;

    /// Rate 1, so three due cards are worth a prompt: c1 is unseen, c2 is a
    /// late review, c3 holds the latest review and is due now.
    final duePile = [
      _card('c1', 'f1', last: 50 * day, due: 50 * day + 1),
      _card('c2', 'f1', last: 40 * day, due: 60 * day),
      _card('c3', 'f2', last: latest, due: now),
    ];

    PostponePreview preview({
      int latestReview = latest,
      List<int> due = const [3, 1],
    }) => PostponePreview(
      latestReview: latestReview,
      breakSteps: 1,
      options: [for (final n in due) PostponeOption(dueReviews: n, dueNew: 0)],
    );

    StudySyncOperation op(String deckId, StudySyncStatus status) =>
        StudySyncOperation(
          operationId: 'q-$deckId',
          sequence: 1,
          deckId: deckId,
          cardId: 'c1',
          type: StudySyncType.review,
          createdAt: 1,
          interval: 60,
          lastReview: 1,
          status: status,
        );

    Future<void> seed([List<OfflineCard>? cards]) async {
      await seedReadyDeck();
      await store.putDeck(
        const OfflineDeck(
          id: 'd1',
          name: 'N5',
          fields: ['Word', 'Meaning'],
          rate: 1,
          downloadedAt: 1,
        ),
      );
      await store.putCards(cards ?? duePile);
    }

    Future<PostponeOutcome> skip(
      OfflineFirstDeckStudyRepository r, {
      int steps = 1,
    }) async => (await r.postpone(
      deckId: 'd1',
      steps: steps,
      latestReview: latest,
    )).outcome;

    Future<bool> isOutdated() async =>
        (await store.getDeck('d1'))!.cardsOutdated;

    test('suggests at three days away and three days of due cards', () async {
      await seed();
      final result = await repo(now: now).loadNextDueCard(deckId: 'd1');
      expect(result.latestReview, latest);
      expect(result.postponeSuggested, isTrue);

      // The whole deck counts, not only the filtered cards.
      final tagged = await repo(
        now: now,
      ).loadNextDueCard(deckId: 'd1', tagId: 't1');
      expect(tagged.postponeSuggested, isTrue);
    });

    for (final (name, change) in [
      (
        'a review under three days ago',
        _card('c3', 'f2', last: latest + 1, due: now),
      ),
      ('too few due cards', _card('c3', 'f2', last: latest, due: now + 1)),
    ]) {
      test('$name suggests nothing', () async {
        await seed([...duePile.take(2), change]);

        final result = await repo(now: now).loadNextDueCard(deckId: 'd1');

        expect(result.postponeSuggested, isFalse);
      });
    }

    test('a hidden card counts as a review but not as due', () async {
      await seed([
        ...duePile,
        _card('c4', 'f1', last: now - 60, due: now).copyWith(hidden: true),
      ]);
      final recent = await repo(now: now).loadNextDueCard(deckId: 'd1');
      expect(recent.latestReview, now - 60);

      await store.putCards([
        _card('c4', 'f1', last: latest - 1, due: now).copyWith(hidden: true),
        duePile[1].copyWith(hidden: true),
      ]);
      final hidden = await repo(now: now).loadNextDueCard(deckId: 'd1');
      expect(hidden.latestReview, latest);
      expect(hidden.postponeSuggested, isFalse);
    });

    test('a deck never reviewed has no latest review', () async {
      await seed([duePile.first]);

      final result = await repo(now: now).loadNextDueCard(deckId: 'd1');

      expect(result.latestReview, isNull);
      expect(result.postponeSuggested, isFalse);
    });

    test('offline there is no preview and no upload', () async {
      await seed();
      online = false;
      var uploads = 0;
      remote.preview = preview();

      final r = repo(now: now, uploadQueue: () async => uploads++);

      expect(await r.loadPostponePreview('d1'), isNull);
      expect(uploads + remote.previews, 0);
    });

    for (final status in StudySyncStatus.values) {
      test('no preview while a $status review is still queued', () async {
        await seed();
        await store.updateOperation(op('d1', status));
        remote.preview = preview();

        expect(await repo(now: now).loadPostponePreview('d1'), isNull);
        expect(remote.previews, 0);
      });
    }

    test('previews after the upload emptied the queue of the deck', () async {
      await seed();
      await store.updateOperation(op('d1', StudySyncStatus.pending));
      await store.updateOperation(op('d2', StudySyncStatus.failed));
      remote.preview = preview();

      final r = repo(
        now: now,
        uploadQueue: () => store.removeOperation('q-d1'),
      );

      expect(await r.loadPostponePreview('d1'), remote.preview);
    });

    test('the server preview must also call for a prompt', () async {
      await seed();
      final r = repo(now: now);
      for (final p in [
        null,
        preview(latestReview: now - 60), // studied on another device
        preview(due: [2, 1]),
        preview(due: [3, 3]),
      ]) {
        remote.preview = p;
        expect(await r.loadPostponePreview('d1'), isNull, reason: '$p');
      }
    });

    test('without a local copy the server alone decides', () async {
      remote.preview = preview(due: [1, 0]);

      expect(await repo(now: now).loadPostponePreview('d1'), remote.preview);
      expect(
        await repo(s: Future.value(null), now: now).loadPostponePreview('d1'),
        remote.preview,
      );
    });

    test('marks the copy before sending, then deals the new cards', () async {
      await seed();
      bool? markedWhileSending;
      remote.onPostpone = () async => markedWhileSending = await isOutdated();
      final r = repo(
        now: now,
        refreshLocalCards: (_) async {
          await store.putCards([
            duePile[1].copyWith(lastReview: now, dueDate: now + 20 * day),
          ]);
          return true;
        },
      );

      expect(await skip(r), PostponeOutcome.applied);
      expect(markedWhileSending, isTrue);
      expect(await isOutdated(), isTrue);

      final result = await r.loadNextDueCard(deckId: 'd1');
      expect(result.cardDetail, isNotNull);
      expect(result.refreshedDueCardsCount, 2);
      expect(await isOutdated(), isFalse);
    });

    test('a deck opened again waits for the request to finish', () async {
      await seed();
      final answered = Completer<void>();
      var downloads = 0;
      remote
        ..movedAt = now
        ..onPostpone = () => answered.future;
      final reopened = repo(
        now: now,
        refreshLocalCards: (_) async {
          downloads++;
          return true;
        },
      );

      final skipping = skip(repo(now: now), steps: 4);
      await pumpEventQueue();
      final loading = reopened.loadNextDueCard(deckId: 'd1');
      await pumpEventQueue();
      expect(downloads, 0);

      answered.complete();
      await skipping;
      expect((await loading).latestReview, latest + 2 * day);
      expect(downloads, 0);

      // Without an answer it downloads, but only afterwards.
      final lost = Completer<void>();
      remote
        ..movedAt = null
        ..outcome = PostponeOutcome.failed
        ..onPostpone = () => lost.future;
      final failing = skip(repo(now: now));
      await pumpEventQueue();
      final retried = reopened.loadNextDueCard(deckId: 'd1');
      await pumpEventQueue();
      expect(downloads, 0);
      lost.complete();
      await failing;
      await retried;
      expect(downloads, 1);
    });

    test('a postpone waits for a card download that has started', () async {
      await seed();
      await store.putDeck(
        (await store.getDeck('d1'))!.copyWith(cardsOutdated: true),
      );
      final downloaded = Completer<bool>();
      var sent = false;
      remote.onPostpone = () async => sent = true;
      final loading = repo(
        now: now,
        refreshLocalCards: (_) => downloaded.future,
      ).loadNextDueCard(deckId: 'd1');
      await pumpEventQueue();

      final skipping = skip(repo(now: now));
      await pumpEventQueue();
      expect(sent, isFalse);

      downloaded.complete(true);
      await loading;
      await skipping;
      expect(sent, isTrue);
      // The download finished first, so it cannot clear the new mark.
      expect(await isOutdated(), isTrue);
    });

    test('serves no old card until a download succeeds', () async {
      await seed();
      remote.outcome = PostponeOutcome.failed;
      var downloads = 0;
      var works = false;
      Future<bool> refresh(String _) async {
        downloads++;
        return works;
      }

      final r = repo(now: now, refreshLocalCards: refresh);
      expect(await skip(r), PostponeOutcome.failed);
      final result = await r.loadNextDueCard(deckId: 'd1');
      expect(result.cardDetail, isNull);
      expect(result.localCopyOutdated, isTrue);
      expect(downloads, 1);

      online = false;
      expect((await r.loadNextDueCard(deckId: 'd1')).localCopyOutdated, isTrue);
      expect(downloads, 1);

      // Also after an app restart.
      online = true;
      final reopened = repo(now: now, refreshLocalCards: refresh);
      expect(
        (await reopened.loadNextDueCard(deckId: 'd1')).localCopyOutdated,
        isTrue,
      );
      works = true;
      expect(
        (await reopened.loadNextDueCard(deckId: 'd1')).cardDetail,
        isNotNull,
      );
    });

    group('with the server time', () {
      setUp(() => remote.movedAt = now);

      test('moves the local cards without waiting for a download', () async {
        await seed();
        final moved = <String>[];
        var downloads = 0;
        final r = repo(
          now: now,
          onCardsMoved: moved.add,
          refreshLocalCards: (_) async {
            downloads++;
            return true;
          },
        );

        expect(await skip(r, steps: 4), PostponeOutcome.applied);
        final result = await r.loadNextDueCard(deckId: 'd1');

        expect(await isOutdated(), isFalse);
        expect(result.cardDetail, isNotNull);
        expect(result.latestReview, latest + 2 * day);
        // c3 is no longer due; c1 and c2 were later than two days.
        expect(result.refreshedDueCardsCount, 2);
        expect(downloads, 0);
        expect(moved, ['d1']);
      });

      test('writes nothing once the deck is being removed', () async {
        await seed();
        final before = [for (final c in await store.getCards('d1')) c.dueDate];

        await skip(repo(now: now, writeCards: (_, _) async {}), steps: 4);

        expect([for (final c in await store.getCards('d1')) c.dueDate], before);
        expect(await isOutdated(), isTrue);
      });

      test('does not move cards a refresh already brought', () async {
        await seed();
        final moved = duePile[2].copyWith(
          lastReview: latest + day,
          dueDate: now + day,
        );
        remote.onPostpone = () => store.putCards([moved]);

        await skip(repo(now: now));

        expect((await store.getCard('d1', 'c3'))!.dueDate, now + day);
        expect(await isOutdated(), isTrue);
      });

      test('keeps the mark without a study-ready copy', () async {
        await skip(repo(now: now));
        expect(await isOutdated(), isTrue);

        remote.onPostpone = () => store.removeDeck('d1');
        await skip(repo(now: now));
        expect(await store.getDeck('d1'), isNull);
      });

      test('keeps deck changes made while the cards are saved', () async {
        await seed();
        const renamed = OfflineDeck(
          id: 'd1',
          name: 'N4',
          fields: ['Word', 'Meaning'],
          rate: 1,
          downloadedAt: 1,
          cardsOutdated: true,
        );
        final changing = _CardsHook(store, () => store.putDeck(renamed));
        await skip(repo(s: Future.value(changing), now: now));
        expect((await store.getDeck('d1'))!.name, 'N4');
        expect(await isOutdated(), isFalse);

        await seed();
        final removing = _CardsHook(store, () => store.removeDeck('d1'));
        await skip(repo(s: Future.value(removing), now: now));
        expect(await store.getDeck('d1'), isNull);
      });

      test(
        'a failed local write leaves the download to the next load',
        () async {
          await seed();
          final r = repo(
            s: Future.value(
              _CardsHook(store, () => throw StateError('disk full')),
            ),
            now: now,
          );

          expect(await skip(r), PostponeOutcome.applied);
          expect(await isOutdated(), isTrue);
        },
      );
    });

    test('without a downloader the outdated copy stays unused', () async {
      await seed();
      final r = repo(now: now);
      await skip(r);

      expect((await r.loadNextDueCard(deckId: 'd1')).localCopyOutdated, isTrue);
    });

    test('a deck removed while refreshing is not written back', () async {
      await seed();
      final r = repo(
        now: now,
        refreshLocalCards: (_) async {
          await store.removeDeck('d1');
          return true;
        },
      );
      await skip(r);

      await r.loadNextDueCard(deckId: 'd1');

      expect(await store.getDeck('d1'), isNull);
    });

    test('keeps the mark for a first download still running', () async {
      final r = repo(now: now);
      await skip(r);

      expect((await store.getDeck('d1'))!.isReady, isFalse);
      expect(await isOutdated(), isTrue);
      await r.loadNextDueCard(deckId: 'd1');
      expect(remote.loads, 1);
    });

    test('offline nothing is sent and the copy stays usable', () async {
      await seed();
      online = false;
      var sent = false;
      remote.onPostpone = () async => sent = true;
      final r = repo(now: now);

      expect(await skip(r), PostponeOutcome.failed);
      expect(sent, isFalse);
      expect((await r.loadNextDueCard(deckId: 'd1')).cardDetail, isNotNull);
    });

    test('does not wait for the queue of other decks', () async {
      await seed();
      await store.updateOperation(op('d2', StudySyncStatus.pending));
      remote.preview = preview();
      var uploads = 0;

      final r = repo(now: now, uploadQueue: () async => uploads++);

      expect(await r.loadPostponePreview('d1'), remote.preview);
      expect(uploads, 0);
    });

    test('without a store the request is still sent', () async {
      expect(
        await skip(repo(s: Future.value(null), now: now)),
        PostponeOutcome.applied,
      );
    });
  });
}
