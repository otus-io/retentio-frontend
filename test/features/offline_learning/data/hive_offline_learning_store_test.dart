import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:retentio/features/offline_learning/data/datasources/hive_offline_learning_store.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_fact.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/models/fact.dart';

OfflineCard _card(String id, {String deckId = 'd1', int due = 0}) =>
    OfflineCard(
      deckId: deckId,
      id: id,
      factId: 'f$id',
      template: const [
        [0],
        [1],
      ],
      lastReview: 0,
      dueDate: due,
    );

StudySyncOperation _op(String id, int sequence) => StudySyncOperation(
  operationId: id,
  sequence: sequence,
  deckId: 'd1',
  cardId: 'c1',
  type: StudySyncType.review,
  createdAt: 1,
  interval: 60,
  lastReview: 1,
);

/// Fails to drop the row of a finished change, but keeps every other write.
class _FullBox extends Fake implements Box<dynamic> {
  _FullBox(this._box);

  final Box<dynamic> _box;

  @override
  Iterable<dynamic> get keys => _box.keys;
  @override
  dynamic get(dynamic key, {dynamic defaultValue}) => _box.get(key);
  @override
  bool containsKey(dynamic key) => _box.containsKey(key);
  @override
  Future<void> put(dynamic key, dynamic value) async {
    if (value == null) throw const FileSystemException('disk full');
    await _box.put(key, value);
  }

  @override
  Future<void> putAll(Map<dynamic, dynamic> entries) => _box.putAll(entries);
  @override
  Future<void> deleteAll(Iterable<dynamic> keys) => _box.deleteAll(keys);
  @override
  Future<void> delete(dynamic key) async =>
      throw const FileSystemException('disk full');
}

void main() {
  late Directory dir;
  late HiveOfflineLearningStore store;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('offline_store_test');
    Hive.init(dir.path);
    store = await HiveOfflineLearningStore.open(accountId: 'alice');
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    dir.deleteSync(recursive: true);
  });

  test('deck upsert and read', () async {
    expect(await store.getDeck('d1'), isNull);
    await store.putDeck(
      const OfflineDeck(id: 'd1', name: 'One', fields: ['en'], downloadedAt: 5),
    );
    final deck = await store.getDeck('d1');
    expect(deck?.name, 'One');
    expect(deck?.isReady, isTrue);
  });

  test('deck update keeps a write started at the same time', () async {
    const deck = OfflineDeck(id: 'd1', name: 'One', fields: ['en']);
    await store.putDeck(deck);
    await Future.wait([
      store.updateDeck('d1', (d) => d?.copyWith(cardsOutdated: true)),
      store.updateDeck('d1', (d) => d?.copyWith(totalReviews: 7)),
    ]);
    final updated = await store.getDeck('d1');
    expect(updated?.cardsOutdated, isTrue);
    expect(updated?.totalReviews, 7);
  });

  test('deck update does not restore a deck removed meanwhile', () async {
    const deck = OfflineDeck(id: 'd1', name: 'One', fields: ['en']);
    await store.putDeck(deck);
    final updating = store.updateDeck(
      'd1',
      (d) => d?.copyWith(cardsOutdated: true),
    );
    final removing = store.removeDeck('d1');
    expect((await updating)?.cardsOutdated, isTrue);
    await removing;
    expect(await store.getDeck('d1'), isNull);

    expect(
      await store.updateDeck('d1', (d) => d?.copyWith(cardsOutdated: true)),
      isNull,
    );
    expect(await store.getDeck('d1'), isNull);
  });

  test('facts are scoped by deck and upserted', () async {
    await store.putFacts(const [
      OfflineFact(
        deckId: 'd1',
        id: 'f1',
        entries: [FactEntry(text: 'a')],
      ),
      OfflineFact(deckId: 'd2', id: 'f2', entries: []),
    ]);
    await store.putFacts(const [
      OfflineFact(
        deckId: 'd1',
        id: 'f1',
        entries: [FactEntry(text: 'b')],
      ),
    ]);
    final facts = await store.getFacts('d1');
    expect(facts.map((f) => f.id), ['f1']);
    expect(facts.single.entries.single.text, 'b');

    await store.deleteFacts('d1', ['f1']);
    expect(await store.getFacts('d1'), isEmpty);
    expect((await store.getFacts('d2')).map((f) => f.id), ['f2']);
  });

  test('cards are sorted, deck-scoped, upserted and deletable', () async {
    await store.putCards([
      _card('c3'),
      _card('c1'),
      _card('c2'),
      _card('x', deckId: 'd2'),
    ]);
    await store.putCards([_card('c2', due: 99)]);
    var cards = await store.getCards('d1');
    expect(cards.map((c) => c.id), ['c1', 'c2', 'c3']);
    expect(cards[1].dueDate, 99);

    await store.deleteCard('d1', 'c2');
    cards = await store.getCards('d1');
    expect(cards.map((c) => c.id), ['c1', 'c3']);
    expect((await store.getCards('d2')).map((c) => c.id), ['x']);

    await store.deleteCards('d1', ['c1']);
    expect((await store.getCards('d1')).map((c) => c.id), ['c3']);
    expect((await store.getCards('d2')).map((c) => c.id), ['x']);
  });

  test('accounts are isolated', () async {
    await store.putDeck(const OfflineDeck(id: 'd1', name: 'One', fields: []));
    await store.putCards([_card('c1')]);
    await store.putFacts(const [
      OfflineFact(deckId: 'd1', id: 'f1', entries: []),
    ]);
    await store.putMediaPath('m1', '/tmp/m1');
    await store.applyLocalChange([
      _card('c1'),
    ], _op('o1', await store.nextSequence()));

    final bob = await HiveOfflineLearningStore.open(accountId: 'bob');
    expect(await bob.getDeck('d1'), isNull);
    expect(await bob.getDecks(), isEmpty);
    expect((await store.getDecks()).single.name, 'One');
    expect(await bob.getCards('d1'), isEmpty);
    expect(await bob.getFacts('d1'), isEmpty);
    expect(await bob.getMediaPath('m1'), isNull);
    expect(await bob.getOperations(), isEmpty);
    expect(await bob.nextSequence(), 1);
  });

  test('removeDeck deletes the deck rows and its queued operations', () async {
    for (final id in ['d1', 'd2']) {
      await store.putDeck(OfflineDeck(id: id, name: id, fields: const []));
      await store.putFacts([
        OfflineFact(deckId: id, id: 'f$id', entries: const []),
      ]);
      await store.putCards([_card('c$id', deckId: id)]);
    }
    await store.applyLocalChange([_card('cd1')], _op('o1', 1));
    await store.putMediaPath('m1', '/m1');

    await store.removeDeck('d1');
    await store.deleteMedia('m1');

    expect(await store.getDeck('d1'), isNull);
    expect(await store.getFacts('d1'), isEmpty);
    expect(await store.getCards('d1'), isEmpty);
    expect(await store.getOperations(), isEmpty);
    expect(await store.getMediaPath('m1'), isNull);
    expect(await store.getDeck('d2'), isNotNull);
    expect(await store.getCards('d2'), hasLength(1));
  });

  test('clear removes only this account', () async {
    final bob = await HiveOfflineLearningStore.open(accountId: 'bob');
    for (final s in [store, bob]) {
      await s.putDeck(const OfflineDeck(id: 'd1', name: 'One', fields: []));
      await s.putFacts(const [
        OfflineFact(deckId: 'd1', id: 'f1', entries: []),
      ]);
      await s.putMediaPath('m1', '/tmp/m1');
      await s.applyLocalChange([
        _card('c1'),
      ], _op('o1', await s.nextSequence()));
    }

    await store.clear();

    expect(await store.getDeck('d1'), isNull);
    expect(await store.getCards('d1'), isEmpty);
    expect(await store.getFacts('d1'), isEmpty);
    expect(await store.getMediaPath('m1'), isNull);
    expect(await store.getOperations(), isEmpty);
    expect(await store.nextSequence(), 1);
    expect(await bob.getDeck('d1'), isNotNull);
    expect(await bob.getOperations(), hasLength(1));
  });

  test('a torn write keeps all of a change or nothing', () async {
    const moved = 12;
    final file = File('${dir.path}/${HiveOfflineLearningStore.studyBox}.hive');
    await store.putCards([for (var i = 0; i < moved; i++) _card('c$i')]);
    final start = await file.length();
    await store.applyLocalChange(
      [
        for (var i = 0; i < moved; i++)
          _card('c$i').copyWith(dueDate: 9, hidden: true, dirty: true),
      ],
      const StudySyncOperation(
        operationId: 'p1',
        sequence: 1,
        deckId: 'd1',
        type: StudySyncType.postpone,
        createdAt: 1,
        steps: 1,
      ),
    );
    await Hive.close();
    final bytes = await file.readAsBytes();

    final kept = <int>{};
    for (var end = start; end <= bytes.length; end += 101) {
      await file.writeAsBytes(bytes.sublist(0, end));
      Hive.init(dir.path);
      store = await HiveOfflineLearningStore.open(accountId: 'alice');

      final ops = await store.getOperations();
      kept.add(ops.length);
      final cards = await store.getCards('d1');
      expect(cards, hasLength(moved));
      for (final c in cards) {
        final isMoved = ops.isNotEmpty;
        expect(
          (c.dueDate, c.hidden, c.dirty),
          (isMoved ? 9 : 0, isMoved, isMoved),
          reason: 'cut at $end of ${bytes.length}',
        );
      }
      await Hive.close();
    }
    expect(kept, {0, 1});
    Hive.init(dir.path);
    store = await HiveOfflineLearningStore.open(accountId: 'alice');
  });

  test('a torn write moves the whole new card queue or nothing', () async {
    const queued = 12;
    final file = File('${dir.path}/${HiveOfflineLearningStore.studyBox}.hive');
    await store.putCards([
      for (var i = 0; i < queued; i++) _card('c$i', due: i),
    ]);
    final start = await file.length();
    await store.applyDeckChange(
      'd1',
      (_, cards) =>
          ([for (final c in cards) c.copyWith(dueDate: c.dueDate + 100)], null),
    );
    await Hive.close();
    final bytes = await file.readAsBytes();

    final kept = <int>{};
    for (var end = start; end <= bytes.length; end += 101) {
      await file.writeAsBytes(bytes.sublist(0, end));
      Hive.init(dir.path);
      store = await HiveOfflineLearningStore.open(accountId: 'alice');
      final moves = {
        for (final c in await store.getCards('d1'))
          c.dueDate - int.parse(c.id.substring(1)),
      };
      expect(moves, hasLength(1), reason: 'cut at $end of ${bytes.length}');
      kept.addAll(moves);
      await Hive.close();
    }
    expect(kept, {0, 100});
    Hive.init(dir.path);
    store = await HiveOfflineLearningStore.open(accountId: 'alice');
  });

  test('reopening does not undo a write made after a change', () async {
    await store.putCards([_card('c1')]);
    final changing = store.applyLocalChange([
      _card('c1').copyWith(dueDate: 7),
    ], _op('o1', 1));
    final later = store.putCards([_card('c1').copyWith(dueDate: 8)]);
    await Future.wait([changing, later]);
    await store.removeOperation('o1');
    await Hive.close();
    Hive.init(dir.path);
    store = await HiveOfflineLearningStore.open(accountId: 'alice');

    expect((await store.getCard('d1', 'c1'))!.dueDate, 8);
    expect(await store.getOperations(), isEmpty);
  });

  group('a change row that cannot be dropped', () {
    setUp(() async {
      Box<dynamic> open(String name) => Hive.box<dynamic>(name);
      store = HiveOfflineLearningStore(
        accountId: 'alice',
        decks: open(HiveOfflineLearningStore.decksBox),
        facts: open(HiveOfflineLearningStore.factsBox),
        media: open(HiveOfflineLearningStore.mediaBox),
        study: _FullBox(open(HiveOfflineLearningStore.studyBox)),
        meta: open(HiveOfflineLearningStore.metaBox),
      );
      await store.applyLocalChange([
        _card('c1').copyWith(dueDate: 7, dirty: true),
      ], _op('o1', 1));
    });

    Future<void> reopen() async {
      await Hive.close();
      Hive.init(dir.path);
      store = await HiveOfflineLearningStore.open(accountId: 'alice');
    }

    test('keeps the change', () async {
      await reopen();
      expect((await store.getCard('d1', 'c1'))!.dueDate, 7);
      expect(await store.getOperations(), hasLength(1));
    });

    test('does not undo a write started before the drop failed', () async {
      await Future.wait([
        store.applyLocalChange([_card('c1', due: 9)], _op('o2', 2)),
        store.putCards([_card('c1', due: 10)]),
      ]);
      await reopen();
      expect((await store.getCard('d1', 'c1'))!.dueDate, 10);
    });

    final writes = <String, Future<void> Function()>{
      'confirmed card': () => store.putCards([_card('c1', due: 8)]),
      'uploaded operation': () => store.removeOperation('o1'),
      'retried operation': () =>
          store.updateOperation(_op('o1', 1).copyWith(attempts: 3)),
      'deleted card': () => store.deleteCard('d1', 'c1'),
      'removed deck': () => store.removeDeck('d1'),
    };
    for (final MapEntry(key: name, value: write) in writes.entries) {
      test('does not undo a $name', () async {
        await write();
        Future<List<Object?>> rows() async => [
          for (final c in await store.getCards('d1')) c.toJson(),
          for (final op in await store.getOperations()) op.toJson(),
        ];
        final before = await rows();
        await reopen();
        expect(await rows(), before);
      });
    }
  });

  test('applyLocalChange writes card and operation', () async {
    await store.putCards([_card('c1')]);
    await store.applyLocalChange([
      _card('c1').copyWith(dueDate: 7, dirty: true),
    ], _op('o1', 1));
    final card = (await store.getCards('d1')).single;
    expect(card.dueDate, 7);
    expect(card.dirty, isTrue);
    expect((await store.getOperations()).single.operationId, 'o1');
  });

  test('operations are ordered by sequence, updatable and removable', () async {
    await store.applyLocalChange([_card('c1')], _op('o3', 3));
    await store.applyLocalChange([_card('c1')], _op('o1', 1));
    await store.applyLocalChange([_card('c1')], _op('o2', 2));
    expect((await store.getOperations()).map((o) => o.operationId), [
      'o1',
      'o2',
      'o3',
    ]);

    await store.updateOperation(
      _op('o2', 2).copyWith(attempts: 2, status: StudySyncStatus.failed),
    );
    await store.removeOperation('o1');
    final ops = await store.getOperations();
    expect(ops.map((o) => o.operationId), ['o2', 'o3']);
    expect(ops.first.attempts, 2);
    expect(ops.first.status, StudySyncStatus.failed);
  });

  test('nextSequence persists across reopen', () async {
    expect(await store.nextSequence(), 1);
    expect(await store.nextSequence(), 2);
    await Hive.close();
    store = await HiveOfflineLearningStore.open(accountId: 'alice');
    expect(await store.nextSequence(), 3);
  });

  test('data survives reopen from disk', () async {
    await store.putFacts(const [
      OfflineFact(
        deckId: 'd1',
        id: 'f1',
        entries: [FactEntry(text: 'a')],
      ),
    ]);
    await store.putCards([_card('c1')]);
    await Hive.close();
    store = await HiveOfflineLearningStore.open(accountId: 'alice');
    expect((await store.getFacts('d1')).single.entries.single.text, 'a');
    expect((await store.getCards('d1')).single.template, [
      [0],
      [1],
    ]);
  });

  test('download checkpoint survives reopen until deleted', () async {
    const checkpoint = {
      'factIds': ['f1'],
      'factsDone': false,
    };
    expect(await store.getDownloadCheckpoint('d1'), isNull);
    await store.putDownloadCheckpoint('d1', checkpoint);
    await Hive.close();
    store = await HiveOfflineLearningStore.open(accountId: 'alice');

    expect(await store.getDownloadCheckpoint('d1'), checkpoint);
    expect(await store.getDownloadCheckpoint('d2'), isNull);
    await store.deleteDownloadCheckpoint('d1');
    expect(await store.getDownloadCheckpoint('d1'), isNull);
  });

  test('removeDeck and clear delete the download checkpoint', () async {
    await store.putDownloadCheckpoint('d1', const {'factIds': <String>[]});
    await store.putDownloadCheckpoint('d2', const {'factIds': <String>[]});

    await store.removeDeck('d1');
    expect(await store.getDownloadCheckpoint('d1'), isNull);
    expect(await store.getDownloadCheckpoint('d2'), isNotNull);

    await store.clear();
    expect(await store.getDownloadCheckpoint('d2'), isNull);
  });

  test('media path get and put', () async {
    expect(await store.getMediaPath('m1'), isNull);
    await store.putMediaPath('m1', '/files/m1.mp3');
    expect(await store.getMediaPath('m1'), '/files/m1.mp3');
  });

  test('getCard reads one card of the deck', () async {
    await store.putCards([_card('c1', due: 5), _card('c1', deckId: 'd2')]);

    expect((await store.getCard('d1', 'c1'))?.dueDate, 5);
    expect(await store.getCard('d1', 'missing'), isNull);
    expect(await store.getCard('d3', 'c1'), isNull);
  });

  test('deck change does not undo a review confirmed meanwhile', () async {
    await store.putDeck(const OfflineDeck(id: 'd1', name: '', fields: []));
    await store.putCards([_card('c1', due: 1).copyWith(dirty: true)]);

    final moving = store.applyDeckChange('d1', (deck, cards) {
      expect(deck!.id, 'd1');
      return (
        [for (final c in cards) c.copyWith(dueDate: c.dueDate + 10)],
        _op('p', 1),
      );
    });
    // Reading and writing is one step: nothing can run in between.
    late int seen;
    final confirming = store.updateCard('d1', 'c1', (c, _) {
      seen = c.dueDate;
      return c.copyWith(dirty: false);
    });
    await Future.wait([moving, confirming]);
    expect(seen, 11);

    final card = (await store.getCard('d1', 'c1'))!;
    expect(card.dueDate, 11);
    expect(card.dirty, isFalse);
    expect(await store.getOperations(), hasLength(1));

    await store.applyDeckChange(
      'd1',
      (_, cards) => ([for (final c in cards) c.copyWith(dueDate: 50)], null),
    );
    expect((await store.getCard('d1', 'c1'))!.dueDate, 50);
    expect(await store.getOperations(), hasLength(1));

    await store.applyDeckChange('gone', (deck, cards) {
      expect(deck, isNull);
      expect(cards, isEmpty);
      return null;
    });
    expect(await store.getOperations(), hasLength(1));
  });

  test('card update does not undo a postpone made at the same time', () async {
    const card = OfflineCard(
      deckId: 'd1',
      id: 'c1',
      factId: 'f1',
      template: [],
      lastReview: 1,
      dueDate: 2,
      dirty: true,
    );
    const postpone = StudySyncOperation(
      operationId: 'p',
      sequence: 1,
      deckId: 'd1',
      type: StudySyncType.postpone,
      createdAt: 1,
    );
    await store.putCards([card]);
    final moving = store.applyLocalChange([
      card.copyWith(dueDate: 9),
    ], postpone);
    late List<String> queued;
    await store.updateCard('d1', 'c1', (c, ops) {
      queued = [for (final op in ops) op.operationId];
      return c.copyWith(dirty: false);
    });
    await moving;

    expect(queued, ['p']);
    final updated = await store.getCard('d1', 'c1');
    expect(updated!.dueDate, 9);
    expect(updated.dirty, isFalse);

    // A move started just after the update is not undone either.
    final confirming = store.updateCard(
      'd1',
      'c1',
      (c, _) => c.copyWith(dirty: false),
    );
    await store.applyLocalChange([card.copyWith(dueDate: 20)], postpone);
    await confirming;
    expect((await store.getCard('d1', 'c1'))!.dueDate, 20);

    await store.updateCard('d1', 'c1', (_, _) => null);
    await store.updateCard('d1', 'gone', (c, _) => c);
    expect(await store.getCards('d1'), hasLength(1));
  });

  test('cards are changed in one step with the hides made meanwhile', () async {
    await store.putCards([
      for (final id in ['c1', 'c2', 'c3']) _card(id, due: 1),
      _card('c1', deckId: 'd2'),
    ]);
    final hiding = store.applyLocalChange([
      _card('c1', due: 1).copyWith(hidden: true, dirty: true),
    ], _op('h', 1));
    late List<OfflineCard> seen;
    late List<String> queued;
    final changing = store.changeCards('d1', (cards, ops) {
      seen = cards;
      queued = [for (final op in ops) op.operationId];
      return (put: [_card('c2', due: 9), _card('c4', due: 9)], delete: ['c3']);
    });
    // Both writes show at once: nothing can run in between.
    final after = await store.getCards('d1');
    await Future.wait([hiding, changing]);

    expect([for (final c in seen) c.id], ['c1', 'c2', 'c3']);
    expect(seen.first.hidden, isTrue);
    expect(queued, ['h']);
    expect(
      [for (final c in after) (c.id, c.dueDate)],
      [('c1', 1), ('c2', 9), ('c4', 9)],
    );
    expect(await store.getCards('d2'), hasLength(1));

    await store.changeCards('d1', (_, _) => (put: const [], delete: const []));
    expect(await store.getCards('d1'), hasLength(3));
  });

  test('staged facts stay apart from the study facts of the deck', () async {
    OfflineFact fact(String deckId, String text) => OfflineFact(
      deckId: deckId,
      id: 'f1',
      entries: [FactEntry(text: text)],
    );
    String text(OfflineFact f) => f.entries.single.text;
    await store.putFacts([fact('d1', 'old')]);
    await store.putStagedFacts([fact('d1', 'new'), fact('d2', 'other')]);

    expect((await store.getFacts('d1')).map(text), ['old']);
    expect((await store.getStagedFacts('d1')).map(text), ['new']);
    expect((await store.getAllFacts()).map(text), ['old', 'new', 'other']);

    await store.deleteStagedFacts('d1');
    expect(await store.getStagedFacts('d1'), isEmpty);
    expect((await store.getFacts('d1')).map(text), ['old']);

    await store.removeDeck('d2');
    expect(await store.getStagedFacts('d2'), isEmpty);
  });

  test('getAllFacts lists the facts of every deck of this account', () async {
    final bob = await HiveOfflineLearningStore.open(accountId: 'bob');
    await store.putFacts([
      const OfflineFact(deckId: 'd1', id: 'f1', entries: []),
      const OfflineFact(deckId: 'd2', id: 'f2', entries: []),
    ]);
    await bob.putFacts([
      const OfflineFact(deckId: 'd1', id: 'f9', entries: []),
    ]);

    expect((await store.getAllFacts()).map((f) => f.id).toSet(), {'f1', 'f2'});
    expect((await bob.getAllFacts()).map((f) => f.id), ['f9']);
  });

  test('getMediaPaths lists only this account media', () async {
    final bob = await HiveOfflineLearningStore.open(accountId: 'bob');
    await store.putMediaPath('m1', '/a/m1.png');
    await store.putMediaPath('m2?v=3', '/a/m2_v=3.mp3');
    await bob.putMediaPath('m9', '/b/m9');

    expect(await store.getMediaPaths(), {
      'm1': '/a/m1.png',
      'm2?v=3': '/a/m2_v=3.mp3',
    });
    expect(await bob.getMediaPaths(), {'m9': '/b/m9'});
  });

  test('clear during a change write leaves nothing to replay', () async {
    await store.putCards([_card('c1')]);
    await Future.wait([
      store
          .applyLocalChange([
            _card('c1').copyWith(dueDate: 7, dirty: true),
          ], _op('o1', 1))
          .then<void>((_) {}, onError: (_) {}),
      store.clear(),
    ]);
    await Hive.close();
    Hive.init(dir.path);
    store = await HiveOfflineLearningStore.open(accountId: 'alice');

    expect(await store.getCards('d1'), isEmpty);
    expect(await store.getOperations(), isEmpty);
  });

  test('open accepts a cipher', () async {
    await Hive.close();
    final cipher = HiveAesCipher(List<int>.generate(32, (i) => i));
    store = await HiveOfflineLearningStore.open(
      accountId: 'alice',
      cipher: cipher,
    );
    await store.putMediaPath('m1', '/p');
    expect(await store.getMediaPath('m1'), '/p');
  });
}
