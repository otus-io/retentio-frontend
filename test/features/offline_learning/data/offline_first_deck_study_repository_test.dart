import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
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
  }) => OfflineFirstDeckStudyRepository(
    store: s ?? Future.value(store),
    remote: remote,
    remoteMediaUrl: (id) => 'https://host/api/media/$id',
    onLocalChange: () => changes++,
    refreshLocalCopy: refreshLocalCopy,
    isOnline: () async => online,
    nowSec: () => _now,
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
}
