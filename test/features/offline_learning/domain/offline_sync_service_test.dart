import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/offline_learning/data/datasources/study_sync_remote_data_source.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_fact.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/features/offline_learning/domain/repositories/offline_learning_store.dart';
import 'package:retentio/features/offline_learning/domain/services/offline_sync_service.dart';

class _FakeStore implements OfflineLearningStore {
  final decks = <String, OfflineDeck>{};
  final cards = <String, OfflineCard>{};
  final ops = <String, StudySyncOperation>{};

  @override
  Future<OfflineDeck?> getDeck(String deckId) async => decks[deckId];

  @override
  Future<void> putDeck(OfflineDeck deck) async => decks[deck.id] = deck;

  @override
  Future<OfflineDeck?> updateDeck(
    String deckId,
    OfflineDeck? Function(OfflineDeck? current) change,
  ) async {
    final deck = change(decks[deckId]);
    if (deck != null) decks[deckId] = deck;
    return deck;
  }

  @override
  Future<List<OfflineCard>> getCards(String deckId) async =>
      cards.values.where((c) => c.deckId == deckId).toList();

  @override
  Future<OfflineCard?> getCard(String deckId, String cardId) async {
    final card = cards[cardId];
    return card?.deckId == deckId ? card : null;
  }

  @override
  Future<void> updateCard(
    String deckId,
    String cardId,
    OfflineCard? Function(OfflineCard card, List<StudySyncOperation> queued)
    change,
  ) async {
    final card = cards[cardId];
    if (card?.deckId != deckId) return;
    final changed = change(card!, [
      for (final op in ops.values)
        if (op.deckId == deckId) op,
    ]);
    if (changed != null) cards[cardId] = changed;
  }

  @override
  Future<void> changeCards(
    String deckId,
    ({List<OfflineCard> put, List<String> delete}) Function(
      List<OfflineCard> cards,
      List<StudySyncOperation> queued,
    )
    change,
  ) => throw UnimplementedError();

  @override
  Future<Map<String, String>> getMediaPaths() => throw UnimplementedError();

  @override
  Future<List<OfflineFact>> getAllFacts() => throw UnimplementedError();
  @override
  Future<List<OfflineFact>> getStagedFacts(String deckId) =>
      throw UnimplementedError();
  @override
  Future<void> putStagedFacts(List<OfflineFact> facts) =>
      throw UnimplementedError();
  @override
  Future<void> deleteStagedFacts(String deckId) => throw UnimplementedError();

  @override
  Future<void> putCards(List<OfflineCard> list) async {
    for (final c in list) {
      cards[c.id] = c;
    }
  }

  @override
  Future<void> deleteCard(String deckId, String cardId) async =>
      cards.remove(cardId);

  @override
  Future<void> deleteCards(String deckId, Iterable<String> cardIds) async =>
      cardIds.forEach(cards.remove);

  @override
  Future<void> deleteFacts(String deckId, Iterable<String> factIds) =>
      throw UnimplementedError();

  @override
  Future<List<StudySyncOperation>> getOperations() async =>
      ops.values.toList()..sort((a, b) => a.sequence.compareTo(b.sequence));

  @override
  Future<void> updateOperation(StudySyncOperation op) async =>
      ops[op.operationId] = op;

  @override
  Future<void> removeOperation(String operationId) async =>
      ops.remove(operationId);

  @override
  Future<List<OfflineFact>> getFacts(String deckId) =>
      throw UnimplementedError();
  @override
  Future<void> putFacts(List<OfflineFact> facts) => throw UnimplementedError();
  @override
  Future<String?> getMediaPath(String mediaId) => throw UnimplementedError();
  @override
  Future<void> putMediaPath(String mediaId, String localPath) =>
      throw UnimplementedError();
  @override
  Future<void> applyLocalChange(
    List<OfflineCard> cards,
    StudySyncOperation op,
  ) => throw UnimplementedError();
  @override
  Future<void> applyDeckChange(
    String deckId,
    (List<OfflineCard>, StudySyncOperation?)? Function(
      OfflineDeck? deck,
      List<OfflineCard> cards,
    )
    change,
  ) => throw UnimplementedError();
  @override
  Future<int> nextSequence() => throw UnimplementedError();
  @override
  Future<void> clear() => throw UnimplementedError();
  @override
  Future<void> deleteMedia(String mediaId) => throw UnimplementedError();
  @override
  Future<void> removeDeck(String deckId) => throw UnimplementedError();
  @override
  Future<Map<String, dynamic>?> getDownloadCheckpoint(String deckId) =>
      throw UnimplementedError();
  @override
  Future<void> putDownloadCheckpoint(String deckId, Map<String, dynamic> c) =>
      throw UnimplementedError();
  @override
  Future<void> deleteDownloadCheckpoint(String deckId) =>
      throw UnimplementedError();
  @override
  Future<List<OfflineDeck>> getDecks() async => decks.values.toList();
}

class _FakeRemote implements StudySyncRemoteDataSource {
  final patched = <String>[];
  final bodies = <Map<String, dynamic>>[];
  final countRequests = <String>[];
  final statusByOp = <String, int?>{};
  final dataByOp = <String, Map<String, dynamic>?>{};
  final messageByOp = <String, String>{};
  final apiErrorOps = <String>{};
  final counts = <String, OfflineDeckCounts>{};
  final cardRequests = <String>[];

  /// Server cards per deck; a missing deck reads as a failed request.
  final serverCards = <String, List<OfflineCard>>{};

  /// Decks whose reads get HTTP 401.
  final unauthorizedCardDecks = <String>{};
  final unauthorizedCountDecks = <String>{};
  Completer<void>? gate;
  void Function()? onFetchCards;

  /// Throws once from the next [patchCard].
  bool throwOnPatch = false;

  @override
  Future<StudyPatchResult> patchCard(
    String deckId,
    Map<String, dynamic> body, {
    required String operationId,
  }) async {
    if (throwOnPatch) {
      throwOnPatch = false;
      throw StateError('boom');
    }
    patched.add(operationId);
    bodies.add(body);
    await gate?.future;
    final status = statusByOp.containsKey(operationId)
        ? statusByOp[operationId]
        : 200;
    return StudyPatchResult(
      httpStatus: status,
      data: dataByOp[operationId],
      message: messageByOp[operationId],
      isApiError: apiErrorOps.contains(operationId),
    );
  }

  @override
  Future<StudyPatchResult> postpone(String deckId, Map<String, dynamic> body) =>
      patchCard(deckId, body, operationId: 'postpone');

  @override
  Future<OfflineDeckCounts?> fetchDeckCounts(String deckId) async {
    countRequests.add(deckId);
    if (unauthorizedCountDecks.contains(deckId)) {
      throw const StudySyncUnauthorizedException();
    }
    return counts[deckId];
  }

  @override
  Future<List<OfflineCard>?> fetchCards(String deckId) async {
    cardRequests.add(deckId);
    onFetchCards?.call();
    if (unauthorizedCardDecks.contains(deckId)) {
      throw const StudySyncUnauthorizedException();
    }
    return serverCards[deckId];
  }
}

const _now = 1000;

OfflineCard _card(String id, {String deckId = 'd1'}) => OfflineCard(
  deckId: deckId,
  id: id,
  factId: 'f-$id',
  template: const [
    [0],
    [1],
  ],
  lastReview: 1,
  dueDate: 2,
  dirty: true,
);

StudySyncOperation _review(
  String id,
  int seq, {
  String cardId = 'c1',
  String deckId = 'd1',
  int nextRetryAt = 0,
  int attempts = 0,
  int httpAttempts = 0,
  StudySyncStatus status = StudySyncStatus.pending,
}) => StudySyncOperation(
  operationId: id,
  sequence: seq,
  deckId: deckId,
  cardId: cardId,
  type: StudySyncType.review,
  createdAt: 0,
  interval: 60,
  lastReview: 900,
  nextRetryAt: nextRetryAt,
  attempts: attempts,
  httpAttempts: httpAttempts,
  status: status,
);

const maxAttempts = OfflineSyncService.maxHttpAttempts;

StudySyncOperation _hide(String id, int seq, {String cardId = 'c1'}) =>
    StudySyncOperation(
      operationId: id,
      sequence: seq,
      deckId: 'd1',
      cardId: cardId,
      type: StudySyncType.hide,
      createdAt: 0,
      hidden: true,
    );

const _postpone = StudySyncOperation(
  operationId: 'postpone',
  sequence: 5,
  deckId: 'd1',
  type: StudySyncType.postpone,
  createdAt: 950,
  lastReview: 900,
  steps: 4,
);

void main() {
  late _FakeStore store;
  late _FakeRemote remote;
  late bool online;
  late List<String> settled;
  late bool refreshWorks;

  /// Like the downloader, which clears the marks once it has the cards.
  Future<void> refresh(String deckId) async {
    settled.add(deckId);
    if (!refreshWorks) return;
    await store.updateDeck(deckId, (d) => d?.copyWith(cardsRefreshDue: 0));
  }

  OfflineSyncService service({int threshold = 100}) => OfflineSyncService(
    store: store,
    remote: remote,
    isOnline: () async => online,
    nowSec: () => _now,
    threshold: threshold,
    onPostponeSettled: refresh,
  );

  void queue(List<StudySyncOperation> ops) {
    for (final op in ops) {
      store.ops[op.operationId] = op;
    }
  }

  setUp(() {
    store = _FakeStore();
    remote = _FakeRemote();
    online = true;
    settled = [];
    refreshWorks = true;
  });

  group('skip rules', () {
    test('skips when offline even with force', () async {
      queue([_review('a', 1)]);
      online = false;

      final result = await service().flush(force: true);

      expect(result.status, OfflineSyncStatus.skipped);
      expect(remote.patched, isEmpty);
    });

    test('skips below threshold unless forced', () async {
      queue([_review('a', 1), _review('b', 2)]);
      final sync = service(threshold: 3);

      expect((await sync.flush()).status, OfflineSyncStatus.skipped);
      expect(remote.patched, isEmpty);

      final forced = await sync.flush(force: true);
      expect(forced.status, OfflineSyncStatus.synced);
      expect(forced.sent, 2);
    });

    test('flushes without force once pending reaches threshold', () async {
      queue([_review('a', 1), _review('b', 2)]);

      final result = await service(threshold: 2).flush();

      expect(result.status, OfflineSyncStatus.synced);
      expect(remote.patched, ['a', 'b']);
    });

    test('failed ops do not count toward the threshold', () async {
      queue([_review('a', 1), _review('b', 2, status: StudySyncStatus.failed)]);

      expect(
        (await service(threshold: 2).flush()).status,
        OfflineSyncStatus.skipped,
      );
    });
  });

  group('phase', () {
    test('reports offline, pending, syncing, then synced', () async {
      final sync = service();
      expect(sync.phase.value, OfflineSyncPhase.synced);

      queue([_review('a', 1)]);
      online = false;
      await sync.flush();
      expect(sync.phase.value, OfflineSyncPhase.offline);

      online = true;
      await sync.flush();
      expect(sync.phase.value, OfflineSyncPhase.pending);

      remote.gate = Completer<void>();
      final running = sync.flush(force: true);
      await Future<void>.delayed(Duration.zero);
      expect(sync.phase.value, OfflineSyncPhase.syncing);
      remote.gate!.complete();
      await running;
      expect(sync.phase.value, OfflineSyncPhase.synced);
    });

    test('reports failed ops and a needed re-login', () async {
      final sync = service();
      queue([_review('a', 1, status: StudySyncStatus.failed)]);
      await sync.flush(force: true);
      expect(sync.phase.value, OfflineSyncPhase.failed);

      queue([_review('b', 2, cardId: 'c2')]);
      remote.statusByOp['b'] = 401;
      await sync.flush(force: true);
      expect(sync.phase.value, OfflineSyncPhase.needsLogin);
    });

    test('retryNow sends ops still in backoff', () async {
      queue([_review('a', 1, nextRetryAt: _now + 60)]);
      final sync = service();

      await sync.flush(force: true);
      expect(remote.patched, isEmpty);

      await sync.flush(retryNow: true);
      expect(remote.patched, ['a']);
    });
  });

  test('sends pending ops FIFO and stops at one still in backoff', () async {
    queue([
      _review('late', 3),
      _review('early', 1),
      _review('notDue', 2, nextRetryAt: _now + 1),
      _review('failed', 0, cardId: 'c2', status: StudySyncStatus.failed),
    ]);

    await service().flush(force: true);

    expect(remote.patched, ['early']);
    expect(remote.bodies.first, {
      'card_id': 'c1',
      'interval': 60,
      'last_review': 900,
    });
    expect(store.ops.keys, unorderedEquals(['notDue', 'late', 'failed']));
  });

  test('retryNow sends ops still in backoff, in order', () async {
    queue([_review('late', 2), _review('notDue', 1, nextRetryAt: _now + 1)]);

    await service().flush(retryNow: true);

    expect(remote.patched, ['notDue', 'late']);
  });

  group('failed ops', () {
    setUp(
      () => queue([
        _review(
          'a',
          1,
          attempts: 9,
          httpAttempts: maxAttempts,
          nextRetryAt: _now + 60,
          status: StudySyncStatus.failed,
        ),
        _review('b', 2, cardId: 'c2', nextRetryAt: _now + 60),
      ]),
    );

    test('failedCount counts only failed ops', () async {
      expect(await service().failedCount(), 1);
    });

    test('retryFailed resets failed ops and sends them now', () async {
      final sync = service();

      final result = await sync.retryFailed();

      expect(result.sent, 2);
      expect(remote.patched, ['a', 'b']);
      expect(store.ops, isEmpty);
      expect(sync.phase.value, OfflineSyncPhase.synced);
    });

    test('retryFailed restarts the retry budget', () async {
      remote.statusByOp['a'] = 500;

      await service().retryFailed();

      final op = store.ops['a']!;
      expect(op.status, StudySyncStatus.pending);
      expect(op.attempts, 1);
      expect(op.httpAttempts, 1);
      expect(op.nextRetryAt, _now + 30);
    });

    test('retryFailed clears the previous error text', () async {
      store.ops['a'] = store.ops['a']!.copyWith(lastError: 'HTTP 400');
      online = false;

      await service().retryFailed();

      expect(store.ops['a']!.status, StudySyncStatus.pending);
      expect(store.ops['a']!.lastError, isNull);
    });

    test('discardFailed removes failed ops and recomputes phase', () async {
      final sync = service();
      online = false;
      await sync.flush();
      expect(sync.phase.value, OfflineSyncPhase.failed);

      await sync.discardFailed();

      expect(store.ops.keys, ['b']);
      expect(sync.phase.value, OfflineSyncPhase.offline);
      expect(remote.patched, isEmpty);
    });
  });

  test('keeps newer local schedule while the card is still queued', () async {
    store.cards['c1'] = _card('c1').copyWith(lastReview: 950, dueDate: 2000);
    queue([_review('o1', 1), _review('o2', 2)]);
    remote
      ..dataByOp['o1'] = {'last_review': 900, 'due_date': 960}
      ..statusByOp['o2'] = null;

    await service().flush(force: true);

    expect(store.cards['c1']!.dueDate, 2000);
    expect(store.cards['c1']!.dirty, isTrue);
  });

  test('keeps a review made while its earlier op was uploading', () async {
    store.cards['c1'] = _card('c1');
    queue([_review('o1', 1)]);
    remote
      ..dataByOp['o1'] = {'last_review': 900, 'due_date': 960}
      ..gate = Completer<void>();

    final flushing = service().flush(force: true);
    await Future<void>.delayed(Duration.zero);
    store.cards['c1'] = _card('c1').copyWith(lastReview: 950, dueDate: 2000);
    queue([_review('o2', 2, nextRetryAt: _now + 1)]);
    remote.gate!.complete();
    await flushing;

    expect(store.cards['c1']!.dueDate, 2000);
    expect(store.ops.keys, ['o2']);
  });

  test('a flush error reports failed instead of staying syncing', () async {
    queue([_review('o1', 1)]);
    final sync = service();
    remote.throwOnPatch = true;

    await expectLater(sync.flush(force: true), throwsStateError);

    expect(sync.phase.value, OfflineSyncPhase.failed);
  });

  group('login changes during a flush', () {
    late String token;

    OfflineSyncService service({Future<bool> Function()? isOnline}) =>
        OfflineSyncService(
          store: store,
          remote: remote,
          isOnline: isOnline ?? () async => true,
          nowSec: () => _now,
          authToken: () => token,
        );

    setUp(() => token = 'alice');

    test('sends nothing more and keeps the queue', () async {
      queue([_review('a', 1), _review('b', 2, cardId: 'c2')]);
      remote.gate = Completer<void>();
      final flush = service().flush(force: true);
      await pumpEventQueue();
      token = 'bob';
      remote.gate!.complete();

      expect((await flush).status, OfflineSyncStatus.partial);
      expect(remote.patched, ['a']);
      expect(remote.countRequests, isEmpty);
      expect(store.ops.keys, ['b']);
      expect(store.ops['b']!.status, StudySyncStatus.pending);
    });

    test('sends nothing when it changes before the first request', () async {
      queue([_review('a', 1)]);
      final online = Completer<bool>();
      final flush = service(isOnline: () => online.future).flush(force: true);
      token = 'bob';
      online.complete(true);
      await flush;

      expect(remote.patched, isEmpty);
      expect(store.ops.keys, ['a']);
    });

    test('does not resend a review checked under the old login', () async {
      queue([_review('a', 1).copyWith(maybeApplied: true)]);
      remote.serverCards['d1'] = const [];
      remote.onFetchCards = () => token = 'bob';
      await service().flush(force: true);

      expect(remote.cardRequests, ['d1']);
      expect(remote.patched, isEmpty);
      expect(store.ops['a']!.status, StudySyncStatus.pending);
    });

    test('drops a follow-up flush requested under the old login', () async {
      queue([_review('a', 1)]);
      final online = Completer<bool>();
      final sync = service(isOnline: () => online.future);
      final running = sync.flush();
      final followUp = sync.flush(force: true);
      token = 'bob';
      online.complete(true);
      await running;

      expect((await followUp).status, OfflineSyncStatus.skipped);
      expect(remote.patched, isEmpty);
    });

    test('logging out does not start another flush', () async {
      queue([_review('a', 1), _review('b', 2, cardId: 'c2')]);
      remote.gate = Completer<void>();
      final sync = service();
      final running = sync.flush(force: true);
      await pumpEventQueue();
      token = '';
      final onLogout = sync.flush(force: true);
      remote.gate!.complete();
      await Future.wait([running, onLogout]);

      expect(remote.patched, ['a']);
      expect(store.ops.keys, ['b']);
    });

    test('a new login uploads the rest after the old flush stops', () async {
      queue([_review('a', 1), _review('b', 2, cardId: 'c2')]);
      remote.gate = Completer<void>();
      final sync = service();
      final old = sync.flush(force: true);
      await pumpEventQueue();
      token = 'alice again';
      final renewed = sync.flush(force: true);
      remote.gate!.complete();

      expect((await old).status, OfflineSyncStatus.partial);
      expect((await renewed).status, OfflineSyncStatus.synced);
      expect(remote.patched, ['a', 'b']);
      expect(store.ops, isEmpty);
    });

    test('the same login uploads the rest later', () async {
      queue([_review('a', 1)]);
      token = 'alice again';
      await service().flush(force: true);

      expect(remote.patched, ['a']);
      expect(store.ops, isEmpty);
    });
  });

  group('overlapping flushes', () {
    late Completer<bool> gate;
    late OfflineSyncService sync;

    setUp(() {
      queue([_review('o1', 1)]);
      gate = Completer<bool>();
      sync = OfflineSyncService(
        store: store,
        remote: remote,
        isOnline: () => gate.future,
        nowSec: () => _now,
      );
    });

    test('a forced flush runs after a pending normal one', () async {
      final normal = sync.flush();
      final forced = sync.flush(force: true);
      gate.complete(true);

      expect((await normal).status, OfflineSyncStatus.skipped);
      expect((await forced).status, OfflineSyncStatus.synced);
      expect(remote.patched, ['o1']);
    });

    test('a weaker request joins the running flush', () async {
      final forced = sync.flush(force: true);
      final normal = sync.flush();
      gate.complete(true);

      expect(identical(await normal, await forced), isTrue);
      expect(remote.patched, ['o1']);
    });

    test('a stronger request still runs after a failed flush', () async {
      remote.throwOnPatch = true;
      final first = sync.flush(force: true);
      final retry = sync.flush(retryNow: true);
      gate.complete(true);
      await expectLater(first, throwsStateError);

      expect((await retry).status, OfflineSyncStatus.synced);
    });
  });

  group('2xx', () {
    test('confirms review schedule from the response', () async {
      store.cards['c1'] = _card('c1');
      queue([_review('a', 1)]);
      remote.dataByOp['a'] = {'last_review': 950, 'due_date': 1010};

      final result = await service().flush(force: true);

      final card = store.cards['c1']!;
      expect(card.lastReview, 950);
      expect(card.dueDate, 1010);
      expect(card.dirty, isFalse);
      expect(store.ops, isEmpty);
      expect(result.sent, 1);
    });

    test('confirms hidden status from the response', () async {
      store.cards['c1'] = _card('c1');
      queue([_hide('h', 1)]);
      remote.dataByOp['h'] = {'hidden_status': true};

      await service().flush(force: true);

      expect(store.cards['c1']!.hidden, isTrue);
      expect(store.cards['c1']!.dirty, isFalse);
      expect(remote.bodies.single, {'card_id': 'c1', 'hidden': true});
    });

    test('falls back to op values when the response has no data', () async {
      store.cards['c1'] = _card('c1');
      queue([_hide('h', 1)]);

      await service().flush(force: true);

      expect(store.cards['c1']!.hidden, isTrue);
      expect(store.cards['c1']!.lastReview, 1);
    });

    test('keeps dirty while another op for the card is queued', () async {
      store.cards['c1'] = _card('c1');
      queue([_review('a', 1), _review('b', 2, nextRetryAt: _now + 60)]);

      await service().flush(force: true);

      expect(store.cards['c1']!.dirty, isTrue);
      expect(store.ops.keys, ['b']);
    });

    test('skips confirmation when the card is not stored locally', () async {
      queue([_review('a', 1)]);

      final result = await service().flush(force: true);

      expect(result.status, OfflineSyncStatus.synced);
      expect(store.cards, isEmpty);
      expect(store.ops, isEmpty);
    });
  });

  test('401 stops immediately and keeps the queue', () async {
    queue([_review('a', 1), _review('b', 2), _review('c', 3)]);
    store.decks['d1'] = const OfflineDeck(id: 'd1', name: 'D', fields: []);
    remote.statusByOp['b'] = 401;

    final result = await service().flush(force: true);

    expect(result.status, OfflineSyncStatus.needsLogin);
    expect(result.sent, 1);
    expect(remote.patched, ['a', 'b']);
    expect(store.ops.keys, ['b', 'c']);
    expect(store.ops['b']!.attempts, 0);
    expect(remote.countRequests, isEmpty);
  });

  test('a 401 on the deck counters needs login after the uploads', () async {
    for (final id in ['d1', 'd2']) {
      store.decks[id] = OfflineDeck(id: id, name: id, fields: const []);
    }
    queue([_review('a', 1), _review('b', 2, cardId: 'c2', deckId: 'd2')]);
    remote.unauthorizedCountDecks.add('d1');
    final sync = service();

    final result = await sync.flush(force: true);

    expect(result.status, OfflineSyncStatus.needsLogin);
    expect(result.sent, 2);
    expect(sync.phase.value, OfflineSyncPhase.needsLogin);
    expect(store.ops, isEmpty);
    expect(remote.countRequests, ['d1']);

    // Both decks are still stale and refresh once the login is back.
    remote.unauthorizedCountDecks.clear();
    for (final id in ['d1', 'd2']) {
      remote.counts[id] = const OfflineDeckCounts(
        totalReviews: 4,
        totalReviewsToday: 2,
      );
    }
    final next = await sync.flush(force: true);

    expect(next.status, OfflineSyncStatus.synced);
    expect(remote.countRequests, ['d1', 'd1', 'd2']);
    expect(store.decks['d2']!.totalReviews, 4);
  });

  test('400 marks the op failed, keeps payload, and continues', () async {
    queue([_review('a', 1), _review('b', 2, cardId: 'c2')]);
    remote.statusByOp['a'] = 400;
    remote.messageByOp['a'] = 'bad body';

    final result = await service().flush(force: true);

    expect(result.status, OfflineSyncStatus.partial);
    expect(result.failed, 1);
    expect(result.sent, 1);
    final failed = store.ops['a']!;
    expect(failed.status, StudySyncStatus.failed);
    expect(failed.lastError, 'bad body');
    expect(failed.interval, 60);
    expect(store.ops.keys, ['a']);
  });

  test('whilePaused waits out the op in flight and sends no more', () async {
    queue([_review('a', 1), _review('b', 2, cardId: 'c2')]);
    remote.statusByOp['a'] = 500;
    remote.gate = Completer<void>();
    final sync = service();
    final running = sync.flush(force: true);
    await Future<void>.delayed(Duration.zero);

    final seen = <String>[];
    final paused = sync.whilePaused(() async {
      seen.addAll(store.ops.keys);
      store.ops.clear();
      return (await sync.flush(force: true)).status;
    });
    remote.gate!.complete();
    await running;

    expect(await paused, OfflineSyncStatus.skipped);
    expect(remote.patched, ['a']);
    // The failed upload wrote its backoff before the action cleared the queue,
    // so nothing writes the op back afterwards.
    expect(seen, unorderedEquals(['a', 'b']));
    expect(store.ops, isEmpty);
    expect((await sync.flush(force: true)).status, OfflineSyncStatus.synced);
  });

  test('403 marks the op failed without retrying', () async {
    queue([_review('a', 1)]);
    remote.statusByOp['a'] = 403;

    final result = await service().flush(force: true);

    expect(result.failed, 1);
    final failed = store.ops['a']!;
    expect(failed.status, StudySyncStatus.failed);
    expect(failed.lastError, 'HTTP 403');
    expect(failed.httpAttempts, 0);
  });

  test('400 holds back later ops of its card', () async {
    queue([_review('a', 1), _review('b', 2)]);
    remote.statusByOp['a'] = 400;

    await service().flush(force: true);

    expect(remote.patched, ['a']);
    expect(store.ops.keys, unorderedEquals(['a', 'b']));
  });

  test('400 without a message records the HTTP status', () async {
    queue([_review('a', 1)]);
    remote.statusByOp['a'] = 400;

    await service().flush(force: true);

    expect(store.ops['a']!.lastError, 'HTTP 400');
  });

  test('API 404 removes the op and the local card, then continues', () async {
    store.cards['c1'] = _card('c1');
    store.cards['c2'] = _card('c2');
    queue([_review('a', 1), _review('b', 2, cardId: 'c2')]);
    remote.statusByOp['a'] = 404;
    remote.apiErrorOps.add('a');

    final result = await service().flush(force: true);

    expect(result.status, OfflineSyncStatus.synced);
    expect(store.cards.keys, ['c2']);
    expect(store.ops, isEmpty);
    expect(remote.patched, ['a', 'b']);
  });

  test('404 without an API envelope keeps the card and retries', () async {
    store.cards['c1'] = _card('c1');
    queue([_review('a', 1)]);
    remote.statusByOp['a'] = 404;

    final result = await service().flush(force: true);

    expect(result.status, OfflineSyncStatus.partial);
    expect(store.cards.keys, ['c1']);
    final op = store.ops['a']!;
    expect(op.status, StudySyncStatus.pending);
    expect(op.nextRetryAt, _now + 30);
    expect(op.lastError, 'HTTP 404');
  });

  group('retryable errors', () {
    test('network error schedules backoff and stops the batch', () async {
      queue([_review('a', 1), _review('b', 2)]);
      remote.statusByOp['a'] = null;

      final result = await service().flush(force: true);

      expect(result.status, OfflineSyncStatus.partial);
      expect(remote.patched, ['a']);
      expect(store.ops['b']!.attempts, 0);
      final op = store.ops['a']!;
      expect(op.attempts, 1);
      expect(op.nextRetryAt, _now + 30);
      expect(op.lastError, 'network error');
      expect(op.status, StudySyncStatus.pending);
    });

    test('other status without a message records the status', () async {
      queue([_review('a', 1)]);
      remote.statusByOp['a'] = 503;

      await service().flush(force: true);

      expect(store.ops['a']!.lastError, 'HTTP 503');
    });

    test('network error stops ops of other cards too', () async {
      queue([_review('a', 1), _review('b', 2, cardId: 'c2')]);
      remote.statusByOp['a'] = null;

      await service().flush(force: true);

      expect(remote.patched, ['a']);
      expect(store.ops['a']!.httpAttempts, 0);
    });

    test('HTTP error holds back only later ops of the same card', () async {
      queue([
        _review('a', 1),
        _review('b', 2),
        _review('c', 3, cardId: 'c2'),
        _review('d', 4, deckId: 'd2'),
      ]);
      remote.statusByOp['a'] = 409;

      final result = await service().flush(force: true);

      expect(result.status, OfflineSyncStatus.partial);
      expect(remote.patched, ['a', 'c', 'd']);
      expect(store.ops.keys, ['a', 'b']);
      expect(store.ops['a']!.httpAttempts, 1);
      expect(store.ops['b']!.attempts, 0);
    });

    test('op in backoff holds back only later ops of its card', () async {
      queue([
        _review('wait', 1, nextRetryAt: _now + 1),
        _review('later', 2),
        _review('other', 3, cardId: 'c2'),
      ]);

      final result = await service().flush(force: true);

      expect(result.status, OfflineSyncStatus.synced);
      expect(remote.patched, ['other']);
      expect(store.ops.keys, ['wait', 'later']);
    });

    test('marks the op failed after max HTTP attempts', () async {
      queue([
        _review('a', 1, attempts: 9, httpAttempts: maxAttempts - 1),
        _review('b', 2, cardId: 'c2'),
      ]);
      remote.statusByOp['a'] = 422;
      remote.messageByOp['a'] = 'bad state';

      final result = await service().flush(force: true);

      final op = store.ops['a']!;
      expect(op.status, StudySyncStatus.failed);
      expect(op.lastError, 'bad state');
      expect(op.httpAttempts, maxAttempts);
      expect(result.failed, 1);
      expect(remote.patched, ['a', 'b']);
    });

    test('failed op holds back later ops of its card only', () async {
      queue([
        _review('a', 1, status: StudySyncStatus.failed),
        _review('b', 2),
        _review('c', 3, cardId: 'c2'),
      ]);

      await service().flush(force: true);

      expect(remote.patched, ['c']);
      expect(store.ops.keys, unorderedEquals(['a', 'b']));
    });

    test('retrying a failed op sends it before the newer op', () async {
      queue([_review('a', 1, status: StudySyncStatus.failed), _review('b', 2)]);
      final sync = service();
      await sync.flush(force: true);

      await sync.retryFailed();

      // The newer review lands last, so the server keeps its schedule.
      expect(remote.patched, ['a', 'b']);
      expect(store.ops, isEmpty);
    });

    test('discarding a failed op releases later ops of its card', () async {
      queue([_review('a', 1, status: StudySyncStatus.failed), _review('b', 2)]);
      final sync = service();

      await sync.discardFailed();
      await sync.flush(force: true);

      expect(remote.patched, ['b']);
    });

    for (final (attempts, delay) in [
      (1, 120),
      (2, 600),
      (3, 1800),
      (4, 7200),
      (9, 7200),
    ]) {
      test('attempt ${attempts + 1} waits $delay s', () async {
        queue([_review('a', 1, attempts: attempts)]);
        remote.statusByOp['a'] = 500;
        remote.messageByOp['a'] = 'server down';

        await service().flush(force: true);

        expect(store.ops['a']!.attempts, attempts + 1);
        expect(store.ops['a']!.nextRetryAt, _now + delay);
        expect(store.ops['a']!.lastError, 'server down');
      });
    }
  });

  group('flushPostpone', () {
    test('sends nothing without a queued postpone of the deck', () async {
      queue([
        _review('a', 1),
        _postpone.copyWith(status: StudySyncStatus.failed),
      ]);

      final result = await service().flushPostpone('d1');

      expect(result.status, OfflineSyncStatus.skipped);
      expect(remote.patched, isEmpty);
    });

    test('sends the postpone and what it waits for, also in backoff', () async {
      queue([
        _review('other', 1, cardId: 'x', deckId: 'd2'),
        _review('before', 2, nextRetryAt: _now + 60),
        _postpone.copyWith(nextRetryAt: _now + 60),
        _review('after', 6),
      ]);

      await service().flushPostpone('d1');

      expect(remote.patched, ['before', 'postpone']);
      expect(store.ops.keys, ['other', 'after']);
      expect(remote.countRequests, isEmpty);
    });

    test('leaves the counters of its deck to the next flush', () async {
      queue([_postpone]);
      final sync = service();

      await sync.flushPostpone('d1');
      expect(remote.countRequests, isEmpty);

      await sync.flush(force: true);
      expect(remote.countRequests, ['d1']);
    });

    test('tries during the backoff do not use up the attempts', () async {
      queue([_postpone]);
      remote.statusByOp['postpone'] = 500;
      final sync = service();

      for (var i = 0; i < maxAttempts + 2; i++) {
        await sync.flushPostpone('d1');
      }

      expect(remote.patched, hasLength(maxAttempts + 2));
      final op = store.ops['postpone']!;
      expect(op.status, StudySyncStatus.pending);
      expect(op.httpAttempts, 1);
      expect(op.nextRetryAt, _now + OfflineSyncService.backoffSeconds.first);
    });

    test('an early review without an answer may have been applied', () async {
      queue([_review('a', 1, nextRetryAt: _now + 60), _postpone]);
      remote.statusByOp['a'] = null;

      final result = await service().flushPostpone('d1');

      expect(result.status, OfflineSyncStatus.partial);
      expect(remote.patched, ['a']);
      expect(store.ops['a']!.maybeApplied, isTrue);
      expect(store.ops['a']!.attempts, 0);
    });

    test('runs after a running flush, and a full flush after it', () async {
      queue([_review('a', 1, cardId: 'x', deckId: 'd2'), _postpone]);
      remote.statusByOp['postpone'] = 500;
      remote.gate = Completer<void>();
      final sync = service();

      final full = sync.flush(force: true);
      final single = sync.flushPostpone('d1');
      await pumpEventQueue();
      expect(remote.patched, ['a']);
      remote.gate!.complete();
      await full;
      await single;
      expect(remote.patched, ['a', 'postpone', 'postpone']);

      remote.gate = Completer<void>();
      final again = sync.flushPostpone('d1');
      await pumpEventQueue();
      queue([_review('b', 7, cardId: 'x', deckId: 'd2')]);
      final last = sync.flush(force: true);
      remote.gate!.complete();
      await again;
      expect(remote.patched, isNot(contains('b')));
      await last;
      expect(remote.patched.last, 'b');
    });

    test('the automatic upload is not lost to a running postpone', () async {
      queue([_postpone]);
      remote.gate = Completer<void>();
      final sync = service(threshold: 1);

      final single = sync.flushPostpone('d1');
      await pumpEventQueue();
      queue([_review('b', 7, cardId: 'x', deckId: 'd2')]);
      final automatic = sync.flush();
      remote.gate!.complete();
      await single;
      await automatic;
      expect(remote.patched, ['postpone', 'b']);
    });

    test('sends nothing when the postpone was sent meanwhile', () async {
      queue([_postpone]);
      remote.gate = Completer<void>();
      final sync = service();

      final full = sync.flush(force: true);
      final single = sync.flushPostpone('d1');
      await pumpEventQueue();
      remote.gate!.complete();
      await full;

      expect((await single).status, OfflineSyncStatus.synced);
      expect(remote.patched, ['postpone']);
    });
  });

  group('postpone', () {
    setUp(() {
      store.decks['d1'] = const OfflineDeck(id: 'd1', name: 'D1', fields: []);
    });

    test('is sent between the reviews before and after it', () async {
      queue([
        _review('after', 6, cardId: 'c2'),
        _postpone,
        _review('before', 4),
      ]);

      final result = await service().flush(force: true);

      expect(result.sent, 3);
      expect(remote.patched, ['before', 'postpone', 'after']);
      expect(remote.bodies[1], {
        'steps': 4,
        'latest_review': 900,
        'postponed_at': 950,
      });
      expect(store.ops, isEmpty);
      expect(store.decks['d1']!.cardsOutdated, isFalse);
      expect(settled, ['d1']);
    });

    for (final (name, blocking) in [
      ('rejected', _review('a', 1, status: StudySyncStatus.failed)),
      ('waiting', _review('a', 1, nextRetryAt: _now + 1)),
    ]) {
      test('a $name earlier review holds it and all after it', () async {
        queue([
          blocking,
          _postpone,
          _review('b', 6, cardId: 'c2'),
          _review('other', 7, deckId: 'd2'),
        ]);

        await service().flush(force: true);

        expect(remote.patched, ['other']);
        expect(store.ops, hasLength(3));
        expect(settled, isEmpty);
      });
    }

    for (final (name, op, status) in [
      ('failing', _postpone, 500),
      ('waiting', _postpone.copyWith(nextRetryAt: _now + 1), 200),
    ]) {
      test('a $name postpone holds the reviews after it', () async {
        queue([op, _review('b', 6, cardId: 'c2')]);
        remote.statusByOp['postpone'] = status;

        await service().flush(force: true);

        expect(remote.patched, isNot(contains('b')));
        expect(store.ops.keys, ['postpone', 'b']);
        expect(store.ops['postpone']!.maybeApplied, isFalse);
        expect(settled, isEmpty);
      });
    }

    for (final status in [400, 403, 404, 409]) {
      test('HTTP $status drops it for the server schedule', () async {
        queue([_postpone, _review('b', 6, cardId: 'c2')]);
        remote.statusByOp['postpone'] = status;
        remote.apiErrorOps.add('postpone');

        final result = await service().flush(force: true);

        expect(result.status, OfflineSyncStatus.synced);
        expect(remote.patched, ['postpone', 'b']);
        expect(store.ops, isEmpty);
        expect(store.decks['d1']!.cardsOutdated, isTrue);
        expect(settled, ['d1']);
      });
    }

    test('a failed refresh is asked for again until it works', () async {
      queue([_postpone]);
      refreshWorks = false;
      await service().flush(force: true);
      expect(store.decks['d1']!.cardsRefreshDue, _postpone.sequence);
      expect(store.decks['d1']!.cardsOutdated, isFalse);

      // Also by a new service after a restart, with an empty queue.
      refreshWorks = true;
      await service().flush(force: true);
      await service().flush(force: true);
      expect(settled, ['d1', 'd1']);
      expect(store.decks['d1']!.cardsRefreshDue, 0);
    });

    test('discarding it asks for the server schedule', () async {
      queue([_postpone.copyWith(status: StudySyncStatus.failed)]);

      await service().discardFailed();

      expect(store.ops, isEmpty);
      expect(store.decks['d1']!.cardsOutdated, isTrue);
      expect(settled, ['d1']);
    });

    test('discarding it during a flush reports it once removed', () async {
      for (var delay = 0; delay < 30; delay++) {
        queue([
          _postpone.copyWith(status: StudySyncStatus.failed),
          _review('other', 7, deckId: 'd2'),
        ]);
        final queuedAtReport = <bool>[];
        final sync = OfflineSyncService(
          store: store,
          remote: remote,
          isOnline: () async => online,
          nowSec: () => _now,
          onPostponeSettled: (_) async =>
              queuedAtReport.add(store.ops.containsKey('postpone')),
        );
        final flush = sync.flush(force: true);
        for (var i = 0; i < delay; i++) {
          await Future<void>.value();
        }
        await sync.discardFailed();
        await flush;
        expect(queuedAtReport, isNotEmpty, reason: 'delay $delay');
        expect(queuedAtReport, everyElement(isFalse), reason: 'delay $delay');
      }
    });

    test('is reported by the next flush after an expired login', () async {
      queue([_postpone, _review('b', 6, cardId: 'c2')]);
      remote.statusByOp['b'] = 401;
      final sync = service();

      final result = await sync.flush(force: true);
      expect(result.status, OfflineSyncStatus.needsLogin);
      expect(settled, isEmpty);

      remote.statusByOp.remove('b');
      await sync.flush(force: true);
      await sync.flush(force: true);
      expect(settled, ['d1']);
    });

    test('a review confirmed before it keeps the moved schedule', () async {
      store.cards['c1'] = _card('c1').copyWith(dueDate: 5000);
      queue([_review('a', 1), _postpone]);
      remote.dataByOp['a'] = {'last_review': 900, 'due_date': 960};
      remote.statusByOp['postpone'] = null;

      await service().flush(force: true);

      expect(store.cards['c1']!.dueDate, 5000);
      expect(store.cards['c1']!.dirty, isFalse);
    });
  });

  test('refreshes counts only for decks with successful ops', () async {
    store.decks['d1'] = const OfflineDeck(id: 'd1', name: 'D1', fields: []);
    store.decks['d2'] = const OfflineDeck(id: 'd2', name: 'D2', fields: []);
    queue([
      _review('a', 1),
      _review('b', 2, deckId: 'd2', cardId: 'c2'),
      _review('c', 3, deckId: 'd3', cardId: 'c3'),
      _review('d', 4, deckId: 'd4', cardId: 'c4'),
    ]);
    remote.statusByOp['b'] = 400;
    remote.counts['d1'] = const OfflineDeckCounts(
      totalReviews: 9,
      totalReviewsToday: 4,
    );
    remote.counts['d3'] = const OfflineDeckCounts(
      totalReviews: 1,
      totalReviewsToday: 1,
    );

    await service().flush(force: true);

    expect(remote.countRequests, ['d1', 'd3', 'd4']);
    final d1 = store.decks['d1']!;
    expect(d1.totalReviews, 9);
    expect(d1.totalReviewsToday, 4);
    expect(d1.lastSyncedAt, _now);
    expect(store.decks['d2']!.lastSyncedAt, 0);
    expect(store.decks.keys, ['d1', 'd2']);
  });

  test('concurrent flush calls share one in-flight run', () async {
    queue([_review('a', 1)]);
    remote.gate = Completer<void>();
    final sync = service();

    final first = sync.flush(force: true);
    final second = sync.flush(force: true);
    await Future<void>.delayed(Duration.zero);
    remote.gate!.complete();

    expect(identical(first, second), isTrue);
    expect((await first).sent, 1);
    expect(remote.patched, ['a']);

    remote.gate = null;
    queue([_review('b', 2)]);
    expect((await sync.flush(force: true)).sent, 1);
  });

  test('retries counters that failed to load on the next flush', () async {
    store.decks['d1'] = const OfflineDeck(id: 'd1', name: 'D1', fields: []);
    queue([_review('a', 1)]);
    final sync = service();
    await sync.flush(force: true);

    remote.counts['d1'] = const OfflineDeckCounts(
      totalReviews: 3,
      totalReviewsToday: 1,
    );
    await sync.flush(force: true);
    await sync.flush(force: true);

    expect(remote.countRequests, ['d1', 'd1']);
    expect(store.decks['d1']!.totalReviews, 3);
  });

  test('discardFailed releases cards nothing else is queued for', () async {
    for (final id in ['c1', 'c2', 'c3']) {
      store.cards[id] = _card(id);
    }
    queue([
      _review('a', 1, status: StudySyncStatus.failed),
      _review('b', 2, cardId: 'c2', status: StudySyncStatus.failed),
      _review('c', 3, cardId: 'c2'),
    ]);

    await service().discardFailed();

    expect(store.cards['c1']!.dirty, isFalse);
    expect(store.cards['c2']!.dirty, isTrue);
    expect(store.cards['c3']!.dirty, isTrue);
  });

  group('reviews the server may have applied', () {
    test('a network error marks reviews but not hides', () async {
      queue([_review('a', 1)]);
      remote.statusByOp['a'] = null;
      final sync = service();
      await sync.flush(force: true);

      queue([_hide('h', 2, cardId: 'c2')]);
      remote.statusByOp['h'] = null;
      await sync.flush(force: true);

      expect(store.ops['a']!.maybeApplied, isTrue);
      expect(store.ops['h']!.maybeApplied, isFalse);
      expect(remote.cardRequests, isEmpty);
    });

    test(
      'confirms an applied review from the server without resending',
      () async {
        store.cards['c1'] = _card('c1');
        queue([
          _review('a', 1).copyWith(maybeApplied: true),
          _review('b', 2, cardId: 'c2').copyWith(maybeApplied: true),
        ]);
        remote.serverCards['d1'] = [
          _card('c1').copyWith(lastReview: 900, dueDate: 960, dirty: false),
        ];

        final result = await service().flush(force: true);

        expect(remote.cardRequests, ['d1']);
        expect(remote.patched, ['b']);
        expect(result.sent, 2);
        expect(store.ops, isEmpty);
        final c1 = store.cards['c1']!;
        expect([c1.lastReview, c1.dueDate, c1.dirty], [900, 960, false]);
      },
    );

    test('resends when the server schedule differs', () async {
      queue([
        _review('a', 1).copyWith(maybeApplied: true),
        const StudySyncOperation(
          operationId: 'b',
          sequence: 2,
          deckId: 'd1',
          cardId: 'c2',
          type: StudySyncType.review,
          createdAt: 0,
          maybeApplied: true,
        ),
      ]);
      remote.serverCards['d1'] = [_card('c1'), _card('c2')];

      await service().flush(force: true);

      expect(remote.cardRequests, ['d1']);
      expect(remote.patched, ['a', 'b']);
    });

    test(
      'waits instead of resending when the server cards are unknown',
      () async {
        queue([
          _review('a', 1).copyWith(maybeApplied: true),
          _review('b', 2).copyWith(maybeApplied: true),
          _review('c', 3, cardId: 'c2'),
        ]);
        final sync = service();

        final result = await sync.flush(force: true);

        expect(remote.cardRequests, ['d1']);
        expect(remote.patched, ['c']);
        expect(result.status, OfflineSyncStatus.partial);
        expect(sync.phase.value, OfflineSyncPhase.pending);
        expect(store.ops.keys, containsAll(['a', 'b']));
        expect(store.ops['a']!.attempts, 0);
        expect(store.ops['a']!.status, StudySyncStatus.pending);
      },
    );

    test('a 401 on the server cards needs login without resending', () async {
      queue([
        _review('a', 1).copyWith(maybeApplied: true),
        _review('b', 2, cardId: 'c2'),
      ]);
      remote.unauthorizedCardDecks.add('d1');
      final sync = service();

      final result = await sync.flush(force: true);

      expect(result.status, OfflineSyncStatus.needsLogin);
      expect(sync.phase.value, OfflineSyncPhase.needsLogin);
      expect(remote.cardRequests, ['d1']);
      expect(remote.patched, isEmpty);
      expect(remote.countRequests, isEmpty);
      expect(store.ops.keys, ['a', 'b']);
      expect(store.ops['a']!.attempts, 0);
      expect(store.ops['a']!.maybeApplied, isTrue);
    });

    for (final status in [502, 503, 504]) {
      test('HTTP $status marks a review but not a hide', () async {
        queue([_review('a', 1), _hide('h', 2, cardId: 'c2')]);
        remote.statusByOp['a'] = status;
        remote.statusByOp['h'] = status;

        await service().flush(force: true);

        expect(store.ops['a']!.maybeApplied, isTrue);
        expect(store.ops['h']!.maybeApplied, isFalse);
      });
    }

    test('other HTTP errors do not mark a review', () async {
      queue([_review('a', 1)]);
      remote.statusByOp['a'] = 500;

      await service().flush(force: true);

      expect(store.ops['a']!.maybeApplied, isFalse);
    });
  });
}
