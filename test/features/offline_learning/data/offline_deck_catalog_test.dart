import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:retentio/features/offline_learning/data/datasources/hive_offline_learning_store.dart';
import 'package:retentio/features/offline_learning/data/offline_deck_catalog.dart';
import 'package:retentio/features/offline_learning/data/offline_package_downloader.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_fact.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/features/offline_learning/domain/repositories/offline_learning_store.dart';
import 'package:retentio/features/offline_learning/domain/services/offline_sync_service.dart';
import 'package:retentio/features/offline_learning/offline_learning_session.dart';
import 'package:retentio/models/deck.dart';

class _Unused implements OfflinePackageDownloader, OfflineSyncService {
  @override
  Future<T> whileHalted<T>(String? deckId, Future<T> Function() action) =>
      action();

  @override
  Future<T> whilePaused<T>(Future<T> Function() action) => action();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Cannot save, as on a full disk.
class _ReadOnlyStore extends Fake implements OfflineLearningStore {
  _ReadOnlyStore(this._store);

  final OfflineLearningStore _store;

  @override
  Future<List<OfflineDeck>> getDecks() => _store.getDecks();

  @override
  Future<List<OfflineCard>> getCards(String deckId) => _store.getCards(deckId);

  @override
  Future<List<OfflineFact>> getFacts(String deckId) => _store.getFacts(deckId);

  @override
  Future<List<StudySyncOperation>> getOperations() => _store.getOperations();

  @override
  Future<OfflineDeck?> updateDeck(
    String deckId,
    OfflineDeck? Function(OfflineDeck? current) change,
  ) async => throw const FileSystemException('full');
}

Deck _remote(String id, {int due = 99}) => Deck.fromJson({
  'id': id,
  'name': 'Remote $id',
  'owner': {'username': 'u', 'email': 'e'},
  'stats': {'due_cards': due},
});

void main() {
  late Directory dir;
  late HiveOfflineLearningStore store;
  late bool online;

  late int now;

  OfflineDeckCatalog catalog({
    Future<OfflineLearningSession?>? session,
    bool realClock = false,
  }) => OfflineDeckCatalog(
    session: () =>
        session ??
        Future.value(
          OfflineLearningSession(
            accountId: 'u1',
            store: store,
            downloader: _Unused(),
            sync: _Unused(),
            mediaRootDir: dir.path,
          ),
        ),
    isOnline: () async => online,
    nowSec: realClock ? null : () => now,
  );

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('offline_catalog');
    Hive.init(dir.path);
    store = await HiveOfflineLearningStore.open(accountId: 'u1');
    online = true;
    now = 1000;
    await store.putDeck(
      const OfflineDeck(
        id: 'd1',
        name: 'Local',
        fields: ['W'],
        downloadedAt: 1,
      ),
    );
    await store.putDeck(
      const OfflineDeck(id: 'd2', name: 'Partial', fields: []),
    );
    await store.putCards(const [
      OfflineCard(
        deckId: 'd1',
        id: 'c1',
        factId: 'f1',
        template: [
          [0],
        ],
        lastReview: 10,
        dueDate: 900,
      ),
    ]);
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    dir.deleteSync(recursive: true);
  });

  test(
    'online: downloaded decks get local stats, others stay remote',
    () async {
      final decks = await catalog().decks(
        () async => [_remote('d1'), _remote('d2'), _remote('d3')],
      );

      expect(decks.map((d) => d.id), ['d1', 'd2', 'd3']);
      expect(decks[0].name, 'Remote d1');
      expect(decks[0].owner.username, 'u');
      expect(decks[0].stats.dueCards, 1);
      expect(decks[0].stats.cardsCount, 1);
      expect(decks[1].stats.dueCards, 99);
    },
  );

  test('online: takes over a rate changed on the server', () async {
    final remote = Deck.fromJson({..._remote('d1').toJson(), 'rate': 20});

    await catalog().decks(() async => [remote]);

    final row = (await store.getDeck('d1'))!;
    expect((row.rate, row.name), (20, 'Local'));
  });

  test('online: lists the decks when a rate cannot be saved', () async {
    final remote = Deck.fromJson({..._remote('d1').toJson(), 'rate': 20});
    final decks = await catalog(
      session: Future.value(
        OfflineLearningSession(
          accountId: 'u1',
          store: _ReadOnlyStore(store),
          downloader: _Unused(),
          sync: _Unused(),
          mediaRootDir: dir.path,
        ),
      ),
    ).decks(() async => [remote]);

    expect(decks.single.rate, 20);
  });

  test('online: outdated local cards give way to the server counts', () async {
    await store.putDeck(
      (await store.getDeck('d1'))!.copyWith(cardsOutdated: true),
    );

    final decks = await catalog().decks(() async => [_remote('d1', due: 7)]);

    expect(decks.single.stats.dueCards, 7);
    expect(await catalog().readyDeckIds(), isEmpty);
  });

  test(
    'online: a deck marked during the request keeps server counts',
    () async {
      final decks = await catalog().decks(() async {
        await store.putDeck(
          (await store.getDeck('d1'))!.copyWith(cardsOutdated: true),
        );
        return [_remote('d1', due: 7)];
      });

      expect(decks.single.stats.dueCards, 7);
    },
  );

  test('online: counts reviews of other devices and queued ones', () async {
    await store.updateOperation(
      const StudySyncOperation(
        operationId: 'op1',
        sequence: 1,
        deckId: 'd1',
        cardId: 'c1',
        type: StudySyncType.review,
        createdAt: 1000,
        interval: 60,
        lastReview: 1000,
      ),
    );
    final remote = Deck.fromJson({
      ..._remote('d1').toJson(),
      'stats': {'total_reviews': 80, 'total_reviews_today': 30},
    });

    final stats = (await catalog().decks(() async => [remote])).single.stats;

    expect(stats.totalReviewsToday, 31);
    expect(stats.totalReviews, 81);
    expect(stats.dueCards, 1, reason: 'card counts stay local');
  });

  test('online: a count loaded before midnight is not today\'s', () async {
    now = DateTime(2026, 12, 26, 23, 59).millisecondsSinceEpoch ~/ 1000;
    final remote = Deck.fromJson({
      ..._remote('d1').toJson(),
      'stats': {'total_reviews': 80, 'total_reviews_today': 30},
    });

    final decks = await catalog().decks(() async {
      now += 2 * Duration.secondsPerMinute;
      return [remote];
    });

    expect(decks.single.stats.totalReviewsToday, 0);
    expect(decks.single.stats.totalReviews, 80);
  });

  test('online: drops the copy of a deck the server no longer lists', () async {
    final decks = await catalog().decks(() async => [_remote('d3')]);

    expect(decks.map((d) => d.id), ['d3']);
    expect(await store.getDeck('d1'), isNull);
    expect(await store.getCards('d1'), isEmpty);
    expect(await store.getDeck('d2'), isNotNull);
  });

  test('online: an empty list never drops downloaded decks', () async {
    await catalog().decks(() async => []);

    expect(await store.getDeck('d1'), isNotNull);
  });

  test('online: a failing removal still lists the decks', () async {
    var calls = 0;
    final failing = OfflineDeckCatalog(
      session: () {
        if (++calls > 1) throw StateError('no storage');
        return Future.value(
          OfflineLearningSession(
            accountId: 'u1',
            store: store,
            downloader: _Unused(),
            sync: _Unused(),
            mediaRootDir: dir.path,
          ),
        );
      },
      isOnline: () async => true,
      nowSec: () => 1000,
    );

    final decks = await failing.decks(() async => [_remote('d3')]);

    expect(decks.map((d) => d.id), ['d3']);
    expect(await store.getDeck('d1'), isNotNull);
  });

  test('offline: lists only downloaded decks from local data', () async {
    online = false;
    var fetched = false;

    final decks = await catalog().decks(() async {
      fetched = true;
      return [];
    });

    expect(fetched, isFalse);
    expect(decks.single.name, 'Local');
    expect(decks.single.fields, ['W']);
    expect(decks.single.stats.dueCards, 1);
    expect(
      (await catalog(realClock: true).decks(() async => [])).single.id,
      'd1',
    );
  });

  test('server unreachable: falls back to downloaded decks', () async {
    final decks = await catalog().decks(
      () async => throw const SocketException('down'),
    );

    expect(decks.single.name, 'Local');
  });

  test('server unreachable with nothing downloaded: rethrows', () async {
    await store.removeDeck('d1');

    await expectLater(
      catalog().decks(() async => throw const SocketException('down')),
      throwsA(isA<SocketException>()),
    );
  });

  test('remove drops the downloaded deck', () async {
    await catalog().remove('d1');
    expect(await store.getDeck('d1'), isNull);

    await catalog(session: Future.value(null)).remove('d2');
    expect(await store.getDeck('d2'), isNotNull);
  });

  test('readyDeckIds lists only study-ready downloads', () async {
    expect(await catalog().readyDeckIds(), {'d1'});
    expect(await catalog(session: Future.value(null)).readyDeckIds(), isEmpty);
    expect(
      await catalog(
        session: Future.error(StateError('no storage')),
      ).readyDeckIds(),
      isEmpty,
    );
  });

  test('without a session the remote list is returned as is', () async {
    final remote = [_remote('d1')];

    expect(
      await catalog(session: Future.value(null)).decks(() async => remote),
      same(remote),
    );
    expect(
      await catalog(
        session: Future.error(StateError('no storage')),
      ).decks(() async => remote),
      same(remote),
    );
  });
}
