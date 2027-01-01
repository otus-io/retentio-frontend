import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/features/offline_learning/data/datasources/hive_offline_learning_store.dart';
import 'package:retentio/features/offline_learning/data/offline_package_downloader.dart';
import 'package:retentio/features/offline_learning/data/remote_offline_package_data_source.dart';
import 'package:retentio/features/offline_learning/data/repositories/offline_first_deck_study_repository.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_fact.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/features/offline_learning/domain/repositories/offline_learning_store.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/models/tag.dart';

import '../../../helpers/card_test_samples.dart';

class _FakeRemote implements DeckStudyRepository {
  int loads = 0;
  final List<StudyMode?> modes = [];
  int submits = 0;
  bool deleteResult = true;

  @override
  Future<bool> resyncLocalCopy(String deckId) async => false;

  @override
  Future<bool> isCardCurrent(String deckId, Card card) async => true;

  @override
  Future<DeckStudyLoadResult> loadNextDueCard({
    required String deckId,
    String? tagId,
    StudyMode? mode,
  }) async {
    loads++;
    modes.add(mode);
    return const DeckStudyLoadResult(cardDetail: null);
  }

  @override
  Future<List<Card>> loadCards(
    String deckId,
    bool Function(Card card) test,
  ) async => [sampleCardDetail().card].where(test).toList();

  @override
  Future<bool> submitCard(DeckStudySubmitRequest request) async {
    submits++;
    return true;
  }

  @override
  Future<List<Tag>> savedDeckTags(String deckId) async => const [];

  @override
  Future<List<Tag>> loadDeckTags({required String deckId}) => tagAnswers.isEmpty
      ? Future.value(const [Tag(id: 't1', name: 'N5', description: '')])
      : tagAnswers.removeAt(0).future;

  /// Answers the next tag loads, in the order they are asked.
  final List<Completer<List<Tag>>> tagAnswers = [];

  @override
  Future<bool> deleteCard({
    required String deckId,
    required String cardId,
  }) async => deleteResult;

  PostponePreview? preview;
  int previews = 0;
  int postpones = 0;
  PostponeOutcome outcome = PostponeOutcome.applied;

  /// Runs while the postpone request is under way.
  Future<void> Function()? onPostpone;

  @override
  Future<PostponePreview?> loadPostponePreview(String deckId) async {
    previews++;
    return preview;
  }

  @override
  Future<PostponeOutcome> postpone({
    required String deckId,
    required int steps,
    required int? latestReview,
    required int? queueStart,
  }) async {
    postpones++;
    await onPostpone?.call();
    return outcome;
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

/// Every read finds the cards moved since the one before.
class _MovingCardsStore extends _GatedCardsStore {
  _MovingCardsStore(super._store);

  int reads = 0;

  @override
  Future<List<OfflineCard>> getCards(String deckId) async {
    reads++;
    return [
      for (final c in await _store.getCards(deckId))
        c.copyWith(dueDate: c.dueDate + reads),
    ];
  }
}

/// Holds back the first read of the cards until [gate] completes.
class _GatedCardsStore extends Fake implements OfflineLearningStore {
  _GatedCardsStore(this._store);

  final OfflineLearningStore _store;
  final reading = Completer<void>();
  final gate = Completer<void>();

  @override
  Future<OfflineDeck?> getDeck(String deckId) => _store.getDeck(deckId);

  @override
  Future<List<OfflineFact>> getFacts(String deckId) => _store.getFacts(deckId);

  @override
  Future<List<OfflineCard>> getCards(String deckId) async {
    final cards = await _store.getCards(deckId);
    if (!reading.isCompleted) {
      reading.complete();
      await gate.future;
    }
    return cards;
  }

  @override
  Future<String?> getMediaPath(String mediaId) => _store.getMediaPath(mediaId);

  @override
  Future<int> nextSequence() => _store.nextSequence();

  @override
  Future<void> applyLocalChange(
    List<OfflineCard> cards,
    StudySyncOperation op,
  ) => _store.applyLocalChange(cards, op);

  @override
  Future<void> applyDeckChange(
    String deckId,
    (List<OfflineCard>, StudySyncOperation?)? Function(
      OfflineDeck? deck,
      List<OfflineCard> cards,
    )
    change,
  ) => _store.applyDeckChange(deckId, change);
}

/// Accepts a change, then fails to write it.
class _FailingWriteStore extends _GatedCardsStore {
  _FailingWriteStore(super._store);

  @override
  Future<void> applyDeckChange(
    String deckId,
    (List<OfflineCard>, StudySyncOperation?)? Function(
      OfflineDeck? deck,
      List<OfflineCard> cards,
    )
    change,
  ) async {
    change(await getDeck(deckId), await _store.getCards(deckId));
    throw StateError('disk full');
  }
}

/// Holds the card read until [gate] completes, after the row is copied.
class _GatedGetCardStore extends Fake implements OfflineLearningStore {
  _GatedGetCardStore(this._store);

  final OfflineLearningStore _store;
  final reading = Completer<void>();
  final gate = Completer<void>();

  @override
  Future<OfflineDeck?> getDeck(String deckId) => _store.getDeck(deckId);

  @override
  Future<OfflineCard?> getCard(String deckId, String cardId) async {
    final card = await _store.getCard(deckId, cardId);
    if (!reading.isCompleted) {
      reading.complete();
      await gate.future;
    }
    return card;
  }

  @override
  Future<int> nextSequence() => _store.nextSequence();

  @override
  Future<void> applyLocalChange(
    List<OfflineCard> cards,
    StudySyncOperation op,
  ) => _store.applyLocalChange(cards, op);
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
    Object Function(String deckId)? removalsOf,
    bool Function(String deckId)? mayStillPostpone,
    Future<PostponeOutcome> Function(
      String deckId,
      Future<PostponeOutcome> Function() send,
    )?
    trackPostpone,
    int now = _now,
  }) => OfflineFirstDeckStudyRepository(
    store: s ?? Future.value(store),
    remote: remote,
    remoteMediaUrl: (id) => 'https://host/api/media/$id',
    onLocalChange: () => changes++,
    refreshLocalCopy: refreshLocalCopy,
    refreshLocalCards: refreshLocalCards,
    writeCards: writeCards,
    removalsOf: removalsOf,
    trackPostpone: trackPostpone,
    mayStillPostpone: mayStillPostpone,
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
    expect(op.toBody(), {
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
    expect((await store.getOperations()).single.toBody(), {
      'card_id': 'c1',
      'hidden': true,
    });
  });

  test('unhide shows the card again and queues it', () async {
    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1').copyWith(hidden: true)]);

    await repo().submitCard(
      DeckStudySubmitRequest.hide(deckId: 'd1', cardId: 'c1', hidden: false),
    );

    expect((await store.getCards('d1')).single.hidden, isFalse);
    expect((await store.getOperations()).single.toBody(), {
      'card_id': 'c1',
      'hidden': false,
    });
  });

  test('a correction keeps the time of the review', () async {
    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1', last: 500, due: 1100)]);
    final card = (await repo().loadCards('d1', (_) => true)).single;
    final request = DeckStudySubmitRequest.correction(
      deckId: 'd1',
      card: card,
      intervalSeconds: 900,
    );

    expect(await repo().submitCard(request), isTrue);

    final saved = (await store.getCards('d1')).single;
    expect((saved.lastReview, saved.dueDate, saved.dirty), (500, 1400, true));
    final op = (await store.getOperations()).single;
    expect(op.isCorrection, isTrue);
    expect(op.toBody(), {'card_id': 'c1', 'interval': 900, 'last_review': 500});

    // The card has another due date now.
    expect(await repo().submitCard(request), isFalse);
    expect(await store.getOperations(), hasLength(1));
  });

  test('outdated cards are neither listed nor corrected', () async {
    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1', last: 500, due: 1100)]);
    final r = repo();
    final card = (await r.loadCards('d1', (_) => true)).single;
    await store.updateDeck('d1', (d) => d?.copyWith(cardsOutdated: true));

    await expectLater(r.loadCards('d1', (_) => true), throwsStateError);
    final saved = await r.submitCard(
      DeckStudySubmitRequest.correction(
        deckId: 'd1',
        card: card,
        intervalSeconds: 900,
      ),
    );
    expect(saved, isFalse);
    expect(await store.getOperations(), isEmpty);

    // Downloading the cards again makes them usable.
    final refreshed = await repo(
      refreshLocalCards: (_) async => true,
    ).loadCards('d1', (_) => true);
    expect(refreshed.single.id, 'c1');
  });

  test('loadCards fails when the deck is removed meanwhile', () async {
    await seedReadyDeck();
    final r = repo(mayStillPostpone: (_) => false);
    await r.loadCards('d1', (_) => true);
    await store.removeDeck('d1');
    await expectLater(r.loadCards('d1', (_) => true), throwsStateError);
  });

  test('loadCards reads the local copy, or the server without one', () async {
    expect(
      (await repo().loadCards('d1', (_) => true)).single.id,
      'card-test-1',
    );

    await seedReadyDeck();
    await store.putCards([
      _card('c1', 'f1').copyWith(hidden: true),
      _card('c2', 'f2'),
      _card('c3', 'missing').copyWith(hidden: true),
    ]);
    final cards = await repo().loadCards('d1', (c) => c.hidden);
    expect(cards.single.id, 'c1');
    expect(cards.single.front.single.items.first.value, '猫');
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

  test('submit fails when the write fails', () async {
    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1')]);

    final ok = await repo(
      s: Future.value(_FailingWriteStore(store)),
      // The session only logs a failed write.
      writeCards: (_, write) => write().catchError((_) {}),
    ).submitCard(DeckStudySubmitRequest.hide(deckId: 'd1', cardId: 'c1'));

    expect(ok, isFalse);
    expect(await store.getOperations(), isEmpty);
    expect(changes, 0);
  });

  test('submit writes nothing when the deck is being removed', () async {
    await seedReadyDeck();
    await store.putCards([_card('c1', 'f1')]);
    var removals = 0;

    final ok = await repo(
      writeCards: (_, _) async => removals++,
      removalsOf: (_) => removals,
    ).submitCard(DeckStudySubmitRequest.hide(deckId: 'd1', cardId: 'c1'));

    expect(ok, isFalse);
    expect((await store.getCards('d1')).single.hidden, isFalse);
    expect(await store.getOperations(), isEmpty);
    expect(changes, 0);
  });

  test(
    'submit during removal does not restore a card read beforehand',
    () async {
      await seedReadyDeck();
      await store.putCards([_card('c1', 'f1')]);
      final gated = _GatedGetCardStore(store);
      final downloader = OfflinePackageDownloader(
        store: store,
        mediaRootDir: dir.path,
        fetchDeck: (_) async => const Deck(
          id: 'd1',
          name: 'N5',
          rate: 1,
          fields: ['Word', 'Meaning'],
          minInterval: 0,
          defInterval: 0,
          maxInterval: 0,
        ),
        fetchFactsPage: (_, _, _) async =>
            const OfflineFactsPage(facts: [], hasMore: false),
        fetchFactIds: (_) async => const [],
        fetchCards: (_) async => [_card('c1', 'f1')],
        downloadMedia: (_, path) async {
          await File(path).create(recursive: true);
          return path;
        },
        downloadMediaBatch: (_, _) async => throw const MediaBatchUnsupported(),
        fetchMediaVersions: (_, _) async => const {},
        isOnline: () async => true,
      );
      final r = repo(
        s: Future.value(gated),
        writeCards: downloader.writeCards,
        removalsOf: OfflinePackageDownloader.haltCount,
      );
      final haltStarted = Completer<void>();
      final submitted = Completer<void>();
      final halted = downloader.whileHalted('d1', () async {
        haltStarted.complete();
        await Future.any([gated.reading.future, submitted.future]);
        await store.removeDeck('d1');
        if (!gated.gate.isCompleted) gated.gate.complete();
      });
      await haltStarted.future;
      final ok = await r.submitCard(
        DeckStudySubmitRequest.hide(deckId: 'd1', cardId: 'c1'),
      );
      submitted.complete();
      await halted;

      expect(ok, isFalse);
      expect(await store.getDeck('d1'), isNull);
      expect(await store.getCards('d1'), isEmpty);
      expect(await store.getOperations(), isEmpty);
    },
  );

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
    await expectLater(r.loadDeckTags(deckId: 'd1'), throwsStateError);
    expect((await r.savedDeckTags('d1')).single.id, 't1');
  });

  test('a late older tag answer does not replace newer saved tags', () async {
    await seedReadyDeck();
    final older = Completer<List<Tag>>();
    final newer = Completer<List<Tag>>();
    remote.tagAnswers.addAll([older, newer]);
    // Each study screen has its own repository.
    final first = repo().loadDeckTags(deckId: 'd1');
    await pumpEventQueue();
    final r = repo();
    final second = r.loadDeckTags(deckId: 'd1');
    await pumpEventQueue();
    expect(remote.tagAnswers, isEmpty);

    newer.complete(const [Tag(id: 't2', name: 'New', description: '')]);
    await second;
    older.complete(const [Tag(id: 't1', name: 'Old', description: '')]);
    await first;

    expect((await r.savedDeckTags('d1')).single.id, 't2');
  });

  test(
    'an empty answer clears the saved tags, a failed one keeps them',
    () async {
      await seedReadyDeck();
      final r = repo();
      await r.loadDeckTags(deckId: 'd1');

      final failed = Completer<List<Tag>>();
      remote.tagAnswers.add(failed);
      final failing = expectLater(
        r.loadDeckTags(deckId: 'd1'),
        throwsStateError,
      );
      await pumpEventQueue();
      failed.completeError(StateError('offline'));
      await failing;
      expect((await store.getDeck('d1'))!.tags.single.id, 't1');

      final older = Completer<List<Tag>>();
      remote.tagAnswers.addAll([older, Completer()..complete(const [])]);
      final late = r.loadDeckTags(deckId: 'd1');
      await pumpEventQueue();
      expect(await r.loadDeckTags(deckId: 'd1'), isEmpty);
      expect((await store.getDeck('d1'))!.tags, isEmpty);

      older.complete(const [Tag(id: 't1', name: 'N5', description: '')]);
      await late;
      expect((await store.getDeck('d1'))!.tags, isEmpty);
    },
  );

  group('study modes', () {
    test('measures the time since the counts were taken', () async {
      await seedReadyDeck();
      final gated = _GatedCardsStore(store);
      final loading = repo(
        s: Future.value(gated),
      ).loadNextDueCard(deckId: 'd1', mode: StudyMode.due);
      await gated.reading.future;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      gated.gate.complete();

      // Timers may fire a little early.
      expect(
        (await loading).sinceResponse!.elapsedMilliseconds,
        greaterThan(20),
      );
    });

    test('a queued unseen card is shown without being saved', () async {
      await seedReadyDeck();
      await store.putCards([_card('c1', 'f1', last: 1500, due: 1501)]);

      final result = await repo().loadNextDueCard(
        deckId: 'd1',
        mode: StudyMode.unseen,
      );

      final shown = result.cardDetail!.card;
      expect((shown.lastReview, shown.dueDate), (_now, _now + 1));
      expect((await store.getCards('d1')).single.lastReview, 1500);
      expect(result.more, isNull);
    });

    test(
      'nothing due in a tag tells what is left there and in the deck',
      () async {
        await seedReadyDeck();
        online = false;
        await store.putCards([
          _card('c1', 'f1', last: 1500, due: 1501),
          _card('c2', 'f2', due: 900),
          _card('lost', 'no-fact', due: 900),
        ]);

        final result = await repo().loadNextDueCard(
          deckId: 'd1',
          tagId: 't1',
          mode: StudyMode.due,
        );

        expect(result.cardDetail, isNull);
        expect(
          result.more,
          const StudyMore(
            unseen: 1,
            ahead: 0,
            seen: 0,
            deckDue: 1,
            deckUnseen: 1,
            nextDueIn: 501,
          ),
        );
        final ahead = await repo().loadNextDueCard(
          deckId: 'd1',
          tagId: 't1',
          mode: StudyMode.ahead,
        );
        expect((ahead.cardDetail, ahead.more), (null, null));
      },
    );

    test('a deck served online keeps its mode once downloaded', () async {
      final r = repo();
      await r.loadNextDueCard(deckId: 'd1', mode: StudyMode.again);
      expect(remote.modes, [StudyMode.again]);

      await seedReadyDeck();
      await store.putCards([_card('c1', 'f1')]);
      final local = await r.loadNextDueCard(
        deckId: 'd1',
        mode: StudyMode.again,
      );
      expect(local.cardDetail!.card.id, 'c1');
      expect(remote.loads, 1);
    });

    test('saved tags need a downloaded deck but no network', () async {
      expect(await repo().savedDeckTags('d1'), isEmpty);
      await seedReadyDeck();
      final r = repo();
      await r.loadDeckTags(deckId: 'd1');
      online = false;
      expect((await r.savedDeckTags('d1')).single.id, 't1');
    });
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
      int? queueStart = 50 * day + 1,
    }) => r.postpone(
      deckId: 'd1',
      steps: steps,
      latestReview: latest,
      queueStart: queueStart,
    );

    Future<bool> isOutdated() async =>
        (await store.getDeck('d1'))!.cardsOutdated;

    Future<void> markOutdated() => store.updateDeck(
      'd1',
      (d) => (d ?? const OfflineDeck(id: 'd1', name: '', fields: [])).copyWith(
        cardsOutdated: true,
      ),
    );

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

    for (final (name, reviewed) in [
      (
        'on a day with a review',
        _card('c2', 'f1', last: now - 60, due: now + day),
      ),
      ('in a deck never reviewed', null),
    ]) {
      test(
        'new cards that piled up move later without a prompt $name',
        () async {
          await seed([
            ?reviewed,
            for (var i = 1; i <= 5; i++)
              _card('u$i', 'f1', last: now - i * day - 1, due: now - i * day),
          ]);
          Future<List<int>> lateHours() async => [
            for (var i = 1; i <= 5; i++)
              (now - (await store.getCard('d1', 'u$i'))!.dueDate) ~/ 3600,
          ];
          // The queue is left alone while the deck is being removed.
          final removing = await repo(
            now: now,
            writeCards: (_, _) async {},
          ).loadNextDueCard(deckId: 'd1');
          expect(removing.cardDetail, isNotNull);
          expect(await lateHours(), [24, 48, 72, 96, 120]);

          final r = repo(now: now);
          for (var load = 0; load < 2; load++) {
            final result = await r.loadNextDueCard(deckId: 'd1');
            expect(result.cardDetail?.card.id, 'u5');
            expect(result.refreshedDueCardsCount, 1);
            expect(result.postponeSuggested, isFalse);
            // u4 was 96 hours late, so 97 steps leave only u5 due.
            expect(await lateHours(), [-73, -49, -25, -1, 23]);
          }
          expect(await r.loadPostponePreview('d1'), isNull);
          expect(
            (await store.getCard('d1', 'c2'))?.toJson(),
            reviewed?.toJson(),
          );
          expect(await store.getOperations(), isEmpty);
          expect(changes, 0);
        },
      );
    }

    test(
      'new cards due while a new card was open move at its review',
      () async {
        await seed([
          for (var i = 1; i <= 5; i++)
            _card('u$i', 'f1', last: now - i * day - 1, due: now - i * day),
        ]);
        expect(
          (await repo(
            now: now,
          ).loadNextDueCard(deckId: 'd1')).cardDetail?.card.id,
          'u5',
        );
        // Loading moved the queue by 97 steps, so u4 is due in an hour.
        final reviewedAt = now + 2 * 3600;
        await repo(now: reviewedAt + 9 * day).submitCard(
          DeckStudySubmitRequest.review(
            deckId: 'd1',
            cardId: 'u5',
            intervalSeconds: 600,
            lastReviewSeconds: reviewedAt,
          ),
        );

        // The server moves the original queue by 99 steps as of that review.
        for (var i = 1; i <= 4; i++) {
          final card = (await store.getCard('d1', 'u$i'))!;
          expect(card.dueDate, now - i * day + 99 * 3600, reason: 'u$i');
          expect(card.dirty, isFalse, reason: 'u$i');
        }
        final reviewed = (await store.getCard('d1', 'u5'))!;
        expect(
          (reviewed.lastReview, reviewed.dueDate, reviewed.dirty),
          (reviewedAt, reviewedAt + 600, true),
        );
        expect((await store.getOperations()).single.lastReview, reviewedAt);
      },
    );

    test('hiding a card or reviewing a seen one moves no new cards', () async {
      final queue = [
        for (var i = 1; i <= 5; i++)
          _card('u$i', 'f1', last: now - i * day - 1, due: now - i * day),
      ];
      await seed([...queue, duePile[1]]);
      final r = repo(now: now);
      await r.submitCard(
        DeckStudySubmitRequest.hide(deckId: 'd1', cardId: 'u5'),
      );
      await r.submitCard(
        DeckStudySubmitRequest.review(
          deckId: 'd1',
          cardId: 'c2',
          intervalSeconds: 600,
          lastReviewSeconds: now,
        ),
      );
      for (final card in queue.take(4)) {
        expect((await store.getCard('d1', card.id))!.dueDate, card.dueDate);
      }
    });

    test('a deck removed before its new cards move stays removed', () async {
      await seed([
        for (var i = 1; i <= 5; i++)
          _card('u$i', 'f1', last: now - i * day - 1, due: now - i * day),
      ]);
      await repo(
        now: now,
        writeCards: (_, write) async {
          await store.removeDeck('d1');
          await write();
        },
      ).loadNextDueCard(deckId: 'd1');

      expect(await store.getCards('d1'), isEmpty);
    });

    test('skips nothing while the clock is behind the latest review', () async {
      // The server refuses a skip made at or before the latest review.
      for (final ahead in [0, 60]) {
        await seed([
          ...duePile.take(2),
          _card('c3', 'f2', last: now + ahead, due: now + day),
        ]);
        final r = repo(now: now);
        final result = await r.loadNextDueCard(deckId: 'd1');
        expect(result.postponeSuggested, isFalse, reason: '$ahead');
        final outcome = await r.postpone(
          deckId: 'd1',
          steps: 1,
          latestReview: now + ahead,
          queueStart: 50 * day + 1,
        );
        expect(outcome, PostponeOutcome.conflict, reason: '$ahead');
      }
    });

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

    test('a review since the preview refuses the postpone', () async {
      await seed([
        _card('c2', 'f1', last: now - 60, due: now + day),
        for (var i = 1; i <= 5; i++)
          _card('u$i', 'f1', last: now - i * day - 1, due: now - i * day),
      ]);

      final outcome = await repo(now: now).postpone(
        deckId: 'd1',
        steps: 4,
        latestReview: null,
        queueStart: now - 5 * day,
      );

      expect(outcome, PostponeOutcome.conflict);
      expect((await store.getCard('d1', 'u5'))!.dueDate, now - 5 * day);
    });

    for (final isOnline in [true, false]) {
      group(isOnline ? 'downloaded, online' : 'downloaded, offline', () {
        setUp(() => online = isOnline);

        test('previews from the local cards', () async {
          await seed();

          final local = await repo(now: now).loadPostponePreview('d1');

          expect(local!.latestReview, latest);
          expect(local.options.first.due, 3);
          expect(remote.previews, 0);
        });

        test('moves the cards and queues the request', () async {
          await seed();
          final r = repo(now: now);

          expect(await skip(r, steps: 48), PostponeOutcome.applied);

          final result = await r.loadNextDueCard(deckId: 'd1');
          expect(result.cardDetail, isNotNull);
          expect(result.latestReview, latest + 2 * day);
          // c3 is no longer due; c1 and c2 were later than two days.
          expect(result.refreshedDueCardsCount, 2);
          expect(result.postponeSuggested, isFalse);
          final op = (await store.getOperations()).single;
          expect(op.type, StudySyncType.postpone);
          expect(op.deckId, 'd1');
          expect(op.toBody(), {
            'steps': 48,
            'latest_review': latest,
            'queue_start': 50 * day + 1,
            'postponed_at': now,
          });
          expect(changes, 1);
          expect(remote.postpones, 0);
        });
      });
    }

    test('offers nothing below the limits or without a review', () async {
      await seed([
        ...duePile.take(2),
        _card('c3', 'f2', last: latest, due: now + 1),
      ]);
      expect(await repo(now: now).loadPostponePreview('d1'), isNull);

      await store.deleteCards('d1', ['c2', 'c3']);
      expect(await repo(now: now).loadPostponePreview('d1'), isNull);
    });

    test('changes nothing when the preview no longer fits', () async {
      await seed();
      await store.putCards([_card('c3', 'f2', last: latest + 1, due: now)]);
      final r = repo(now: now);
      expect(await skip(r), PostponeOutcome.conflict);

      await seed();
      await markOutdated();
      expect(await skip(r), PostponeOutcome.conflict);

      expect((await store.getCard('d1', 'c3'))!.dueDate, now);
      expect(await store.getOperations(), isEmpty);
      expect(changes, 0);
    });

    test('a deck removed before its cards are moved stays removed', () async {
      await seed();
      final r = repo(
        now: now,
        writeCards: (_, write) async {
          await store.removeDeck('d1');
          await write();
        },
      );

      expect(await skip(r), PostponeOutcome.conflict);
      expect(await store.getCards('d1'), isEmpty);
      expect(await store.getOperations(), isEmpty);
    });

    test('writes nothing while the deck is being removed', () async {
      await seed();

      final r = repo(now: now, writeCards: (_, _) async {});

      expect(await skip(r), PostponeOutcome.failed);
      expect((await store.getCard('d1', 'c3'))!.dueDate, now);
      expect(changes, 0);
    });

    test('a postpone waits for a card download that has started', () async {
      await seed();
      await markOutdated();
      final downloaded = Completer<bool>();
      final loading = repo(
        now: now,
        refreshLocalCards: (_) => downloaded.future,
      ).loadNextDueCard(deckId: 'd1');
      await pumpEventQueue();

      final skipping = skip(repo(now: now));
      await pumpEventQueue();
      expect(await store.getOperations(), isEmpty);

      downloaded.complete(true);
      await loading;
      expect(await skipping, PostponeOutcome.applied);
      expect(await isOutdated(), isFalse);
    });

    test('a load deals its card before a later postpone moves it', () async {
      await seed();
      final gate = Completer<OfflineLearningStore?>();
      final r = repo(s: gate.future, now: now);
      final gated = _GatedCardsStore(store);
      gate.complete(gated);

      final loading = r.loadNextDueCard(deckId: 'd1');
      await gated.reading.future;
      final skipping = skip(r);
      await pumpEventQueue();
      expect(await store.getOperations(), isEmpty);

      gated.gate.complete();
      expect((await loading).latestReview, latest);
      expect(await skipping, PostponeOutcome.applied);
      expect((await store.getCard('d1', 'c3'))!.dueDate, greaterThan(now));
    });

    test('serves no old card until a download succeeds', () async {
      await seed();
      await markOutdated();
      var downloads = 0;
      var works = false;
      final r = repo(
        now: now,
        refreshLocalCards: (_) async {
          downloads++;
          return works;
        },
      );
      final result = await r.loadNextDueCard(deckId: 'd1');
      expect(result.cardDetail, isNull);
      expect(result.localCopyOutdated, isTrue);
      expect(downloads, 1);

      online = false;
      expect((await r.loadNextDueCard(deckId: 'd1')).localCopyOutdated, isTrue);
      expect(downloads, 1);

      online = true;
      works = true;
      expect((await r.loadNextDueCard(deckId: 'd1')).cardDetail, isNotNull);
      expect(await isOutdated(), isFalse);
    });

    test('downloads each time while the server may still postpone', () async {
      await seed();
      await markOutdated();
      var isOpen = true;
      var downloads = 0;
      final r = repo(
        now: now,
        refreshLocalCards: (_) async {
          downloads++;
          return true;
        },
        mayStillPostpone: (_) => isOpen,
      );
      for (final expected in [1, 2]) {
        final result = await r.loadNextDueCard(deckId: 'd1');
        expect(result.cardDetail, isNotNull);
        // Would be refused.
        expect(result.postponeSuggested, isFalse);
        expect(await r.loadPostponePreview('d1'), isNull);
        expect(await isOutdated(), isTrue);
        expect(downloads, expected);
      }

      isOpen = false;
      final settled = await r.loadNextDueCard(deckId: 'd1');
      expect(settled.postponeSuggested, isTrue);
      expect(await isOutdated(), isFalse);
    });

    test('follows a rate that changed while the deck is open', () async {
      await seed();
      final r = repo(now: now);
      final first = await r.loadNextDueCard(deckId: 'd1');
      expect(first.postponeSuggested, isTrue);

      await store.updateDeck('d1', (d) => d!.copyWith(rate: 2));

      expect(await r.loadPostponePreview('d1'), isNull);
      final after = await r.loadNextDueCard(deckId: 'd1');
      expect(after.postponeSuggested, isFalse);
    });

    test(
      'a load started before the copy went outdated deals no card',
      () async {
        await seed();
        final gated = _GatedCardsStore(store);
        final r = repo(s: Future.value(gated), now: now);

        final loading = r.loadNextDueCard(deckId: 'd1');
        await gated.reading.future;
        await markOutdated();
        gated.gate.complete();

        final result = await loading;
        expect(result.cardDetail, isNull);
        expect(result.localCopyOutdated, isTrue);
      },
    );

    test(
      'a load started before a refresh finished deals the fresh card',
      () async {
        await seed();
        final gated = _GatedCardsStore(store);
        final r = repo(s: Future.value(gated), now: now);

        final loading = r.loadNextDueCard(deckId: 'd1');
        await gated.reading.future;
        await markOutdated();
        await store.putCards([
          duePile[0].copyWith(dueDate: now + 1),
          duePile[1].copyWith(dueDate: now + 1),
          duePile[2].copyWith(dueDate: now + 1),
        ]);
        await store.updateDeck('d1', (d) => d?.copyWith(cardsOutdated: false));
        gated.gate.complete();

        final result = await loading;
        expect(result.localCopyOutdated, isFalse);
        expect(result.cardDetail!.card.dueDate, now + 1);
        expect(result.refreshedDueCardsCount, 0);
      },
    );

    test('a load that found no card deals one a refresh makes due', () async {
      await seed();
      await store.putCards([
        for (final c in duePile) c.copyWith(dueDate: now + day),
      ]);
      final gated = _GatedCardsStore(store);
      final r = repo(s: Future.value(gated), now: now);

      final loading = r.loadNextDueCard(deckId: 'd1', mode: StudyMode.due);
      await gated.reading.future;
      await store.putCards(duePile);
      gated.gate.complete();

      final result = await loading;
      expect(result.localCopyOutdated, isFalse);
      expect(result.cardDetail, isNotNull);
      expect(result.refreshedDueCardsCount, duePile.length);
    });

    test(
      'a load that already chose a card misses a card added meanwhile',
      () async {
        await seed();
        final gated = _GatedCardsStore(store);
        final r = repo(s: Future.value(gated), now: now);

        final loading = r.loadNextDueCard(deckId: 'd1', mode: StudyMode.due);
        await gated.reading.future;
        await store.putCards([
          ...duePile,
          _card('c4', 'f1', last: now - day, due: now),
        ]);
        gated.gate.complete();

        final result = await loading;
        expect(result.localCopyOutdated, isFalse);
        expect(result.refreshedDueCardsCount, 4);
      },
    );

    test('a load that found no card deals a card added meanwhile', () async {
      await seed();
      await store.putCards([
        for (final c in duePile) c.copyWith(dueDate: now + day),
      ]);
      final gated = _GatedCardsStore(store);
      final r = repo(s: Future.value(gated), now: now);

      final loading = r.loadNextDueCard(deckId: 'd1', mode: StudyMode.due);
      await gated.reading.future;
      await store.putCards([
        ...duePile.map((c) => c.copyWith(dueDate: now + day)),
        _card('c4', 'f1', last: now - day, due: now),
      ]);
      gated.gate.complete();

      final result = await loading;
      expect(result.localCopyOutdated, isFalse);
      expect(result.cardDetail!.card.id, 'c4');
    });

    test('a load gives up when the cards keep changing', () async {
      await seed();
      final moving = _MovingCardsStore(store);
      final r = repo(s: Future.value(moving), now: now);

      final result = await r.loadNextDueCard(deckId: 'd1');
      expect(result.cardDetail, isNull);
      expect(result.localCopyOutdated, isTrue);
      expect(moving.reads, 6);
    });

    test(
      'a settle window that ends during the load still deals a card',
      () async {
        await seed();
        await markOutdated();
        var calls = 0;
        final r = repo(
          now: now,
          refreshLocalCards: (_) async => true,
          mayStillPostpone: (_) => ++calls == 1,
        );

        final result = await r.loadNextDueCard(deckId: 'd1');
        expect(result.cardDetail, isNotNull);
        expect(result.localCopyOutdated, isFalse);
        expect((await store.getDeck('d1'))!.cardsOutdated, isFalse);
      },
    );

    test(
      'a settle window that ends during the download keeps the mark',
      () async {
        await seed();
        await markOutdated();
        var still = true;
        var downloads = 0;
        final postponed = [
          duePile[0].copyWith(dueDate: now + day),
          duePile[1].copyWith(dueDate: now + day),
          duePile[2].copyWith(dueDate: now + day),
        ];
        final r = repo(
          now: now,
          refreshLocalCards: (_) async {
            downloads++;
            if (downloads == 1) {
              still = false;
              return true;
            }
            await store.putCards(postponed);
            return true;
          },
          mayStillPostpone: (_) => still,
        );

        final result = await r.loadNextDueCard(deckId: 'd1');
        expect(downloads, 2);
        expect(result.localCopyOutdated, isFalse);
        expect(result.cardDetail!.card.dueDate, now + day);
        expect(result.refreshedDueCardsCount, 0);
        expect((await store.getDeck('d1'))!.cardsOutdated, isFalse);

        final next = await r.loadNextDueCard(deckId: 'd1', mode: StudyMode.due);
        expect(next.cardDetail, isNull);
        expect(next.postponeSuggested, isFalse);
        expect((await store.getCard('d1', 'c3'))!.dueDate, now + day);
      },
    );

    test('a loaded card is current until its copy changes', () async {
      final r = repo(now: now);
      final other = sampleCardDetail().card;
      expect(await r.isCardCurrent('d1', other), isTrue);

      await seed();
      final card = (await r.loadNextDueCard(deckId: 'd1')).cardDetail!.card;
      expect(await r.isCardCurrent('d1', card), isTrue);
      expect(await r.isCardCurrent('d1', other), isFalse);

      final row = (await store.getCard('d1', card.id))!;
      for (final changed in [
        row.copyWith(dueDate: row.dueDate + 1),
        row.copyWith(lastReview: row.lastReview + 1),
        row.copyWith(hidden: true),
      ]) {
        await store.putCards([changed]);
        expect(await r.isCardCurrent('d1', card), isFalse);
      }

      await store.putCards([row]);
      expect(await r.isCardCurrent('d1', card), isTrue);
      await markOutdated();
      expect(await r.isCardCurrent('d1', card), isFalse);
    });

    test('without a downloader the outdated copy stays unused', () async {
      await seed();
      await markOutdated();

      final result = await repo(now: now).loadNextDueCard(deckId: 'd1');

      expect(result.localCopyOutdated, isTrue);
    });

    test('a deck removed while refreshing is not written back', () async {
      await seed();
      await markOutdated();
      final r = repo(
        now: now,
        refreshLocalCards: (_) async {
          await store.removeDeck('d1');
          return true;
        },
      );

      await r.loadNextDueCard(deckId: 'd1');

      expect(await store.getDeck('d1'), isNull);
    });

    group('not downloaded', () {
      test('the server decides, and only online', () async {
        remote.preview = PostponePreview(
          latestReview: latest,
          breakSteps: 1,
          options: [
            for (final n in [1, 0]) PostponeOption(dueReviews: n, dueNew: 0),
          ],
        );
        final r = repo(now: now);
        expect(await r.loadPostponePreview('d1'), remote.preview);

        online = false;
        expect(await r.loadPostponePreview('d1'), isNull);
        expect(await skip(r), PostponeOutcome.failed);
        expect(remote.postpones, 0);
        expect(await store.getDeck('d1'), isNull);
      });

      test(
        'a download finishing before the postpone is sent keeps the mark',
        () async {
          final marked = Completer<void>();
          final release = Completer<void>();
          final downloader = OfflinePackageDownloader(
            store: store,
            mediaRootDir: dir.path,
            fetchDeck: (_) async => const Deck(
              id: 'd1',
              name: 'N5',
              rate: 1,
              fields: ['Word', 'Meaning'],
              minInterval: 0,
              defInterval: 0,
              maxInterval: 0,
            ),
            fetchFactsPage: (_, _, _) async =>
                const OfflineFactsPage(facts: [], hasMore: false),
            fetchFactIds: (_) async => const [],
            fetchCards: (_) async => duePile,
            downloadMedia: (_, path) async {
              await File(path).create(recursive: true);
              return path;
            },
            downloadMediaBatch: (_, _) async =>
                throw const MediaBatchUnsupported(),
            fetchMediaVersions: (_, _) async => const {},
            isOnline: () async => true,
          );
          final r = repo(
            now: now,
            trackPostpone: OfflinePackageDownloader.whilePostponing,
            writeCards: (id, write) async {
              await downloader.writeCards(id, write);
              if (!marked.isCompleted) marked.complete();
              await release.future;
            },
          );

          final skipping = skip(r);
          await marked.future;
          expect(await downloader.download('d1'), isTrue);
          expect((await store.getDeck('d1'))!.cardsOutdated, isTrue);

          release.complete();
          expect(await skipping, PostponeOutcome.applied);
          expect((await store.getDeck('d1'))!.cardsOutdated, isTrue);
        },
      );

      test('marks a first download still running before sending', () async {
        bool? markedWhileSending;
        remote.onPostpone = () async => markedWhileSending = await isOutdated();
        final r = repo(now: now);

        expect(await skip(r), PostponeOutcome.applied);

        expect(markedWhileSending, isTrue);
        expect((await store.getDeck('d1'))!.isReady, isFalse);
        expect(await isOutdated(), isTrue);
        await r.loadNextDueCard(deckId: 'd1');
        expect(remote.loads, 1);
      });

      test('a halt before the mark does not keep the settle window', () async {
        final downloader = OfflinePackageDownloader(
          store: store,
          mediaRootDir: dir.path,
          fetchDeck: (_) async => const Deck(
            id: 'd1',
            name: 'N5',
            rate: 1,
            fields: ['Word', 'Meaning'],
            minInterval: 0,
            defInterval: 0,
            maxInterval: 0,
          ),
          fetchFactsPage: (_, _, _) async =>
              const OfflineFactsPage(facts: [], hasMore: false),
          fetchFactIds: (_) async => const [],
          fetchCards: (_) async => duePile,
          downloadMedia: (_, path) async {
            await File(path).create(recursive: true);
            return path;
          },
          downloadMediaBatch: (_, _) async =>
              throw const MediaBatchUnsupported(),
          fetchMediaVersions: (_, _) async => const {},
          isOnline: () async => true,
        );
        final r = repo(
          now: now,
          trackPostpone: OfflinePackageDownloader.whilePostponing,
          writeCards: downloader.writeCards,
          mayStillPostpone: OfflinePackageDownloader.mayStillPostpone,
        );

        late PostponeOutcome outcome;
        await downloader.whileHalted('d1', () async {
          outcome = await skip(r);
        });
        expect(outcome, PostponeOutcome.failed);
        expect(remote.postpones, 0);
        expect(
          OfflinePackageDownloader.mayStillPostpone('d1', nowSec: () => now),
          isFalse,
        );

        // An earlier postpone without an answer may still be applied.
        Future<void> answer(PostponeOutcome outcome) =>
            OfflinePackageDownloader.whilePostponing(
              'd1',
              () async => outcome,
              nowSec: () => now,
            );
        await answer(PostponeOutcome.failed);
        addTearDown(() => answer(PostponeOutcome.applied));
        await downloader.whileHalted('d1', () async {
          expect(await skip(r), PostponeOutcome.failed);
        });
        expect(
          OfflinePackageDownloader.mayStillPostpone('d1', nowSec: () => now),
          isTrue,
        );
      });

      test('is not marked or sent after a removal while waiting', () async {
        var removals = 0;
        final opened = Completer<OfflineLearningStore?>();
        final r = repo(s: opened.future, now: now, removalsOf: (_) => removals);

        final skipping = skip(r);
        await pumpEventQueue();
        removals++;
        opened.complete(store);

        expect(await skipping, PostponeOutcome.failed);
        expect(await store.getDeck('d1'), isNull);
        expect(remote.postpones, 0);
        expect(await skip(r), PostponeOutcome.applied);
      });

      test('without a store nothing is offered or sent', () async {
        final r = repo(s: Future.value(null), now: now);

        expect(await r.loadPostponePreview('d1'), isNull);
        expect(await skip(r), PostponeOutcome.failed);
        expect(remote.previews + remote.postpones, 0);
      });
    });
  });
}
