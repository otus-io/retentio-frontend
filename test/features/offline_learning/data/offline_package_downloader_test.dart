import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/core/network/download_http2_adapter.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/offline_learning/data/offline_package_downloader.dart';
import 'package:retentio/features/offline_learning/data/remote_offline_package_data_source.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_fact.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/features/offline_learning/domain/repositories/offline_learning_store.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeStore implements OfflineLearningStore {
  final decks = <String, OfflineDeck>{};
  final cards = <String, OfflineCard>{};
  final facts = <String, OfflineFact>{};
  final staged = <String, OfflineFact>{};
  final media = <String, String>{};
  final ops = <StudySyncOperation>[];
  final checkpoints = <String, String>{};
  bool failGetCheckpoint = false;
  bool failPutCheckpoint = false;
  bool failDeleteCheckpoint = false;
  bool failGetMediaPath = false;
  bool failGetMediaPaths = false;
  bool failGetDecks = false;
  Completer<void>? putCardsGate;

  /// Runs right before the cards are changed, as a hide made then would.
  void Function()? beforeChangeCards;

  @override
  Future<List<StudySyncOperation>> getOperations() async => ops;

  @override
  Future<List<OfflineDeck>> getDecks() async {
    if (failGetDecks) throw StateError('store broken');
    return decks.values.toList();
  }

  @override
  Future<Map<String, String>> getMediaPaths() async {
    if (failGetMediaPaths) throw StateError('store broken');
    return Map.of(media);
  }

  @override
  Future<void> deleteMedia(String mediaId) async => media.remove(mediaId);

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
  Future<void> putCards(List<OfflineCard> list) async {
    await putCardsGate?.future;
    for (final c in list) {
      cards[c.id] = c;
    }
  }

  @override
  Future<void> changeCards(
    String deckId,
    ({List<OfflineCard> put, List<String> delete}) Function(
      List<OfflineCard> cards,
      List<StudySyncOperation> queued,
    )
    change,
  ) async {
    beforeChangeCards?.call();
    final changed = change(await getCards(deckId), [
      for (final op in ops)
        if (op.deckId == deckId) op,
    ]);
    await putCards(changed.put);
    await deleteCards(deckId, changed.delete);
  }

  @override
  Future<List<OfflineFact>> getFacts(String deckId) async =>
      facts.values.where((f) => f.deckId == deckId).toList();
  @override
  Future<List<OfflineFact>> getAllFacts() async => [
    ...facts.values,
    ...staged.values,
  ];
  @override
  Future<List<OfflineFact>> getStagedFacts(String deckId) async =>
      staged.values.where((f) => f.deckId == deckId).toList();
  @override
  Future<void> putStagedFacts(List<OfflineFact> list) async {
    for (final f in list) {
      staged[f.id] = f;
    }
  }

  @override
  Future<void> deleteStagedFacts(String deckId) async =>
      staged.removeWhere((_, f) => f.deckId == deckId);
  @override
  Future<void> putFacts(List<OfflineFact> list) async {
    for (final f in list) {
      facts[f.id] = f;
    }
  }

  @override
  Future<void> deleteCards(String deckId, Iterable<String> cardIds) async =>
      cardIds.forEach(cards.remove);

  @override
  Future<void> deleteFacts(String deckId, Iterable<String> factIds) async =>
      factIds.forEach(facts.remove);

  @override
  Future<String?> getMediaPath(String mediaId) async {
    if (failGetMediaPath) throw StateError('store broken');
    return media[mediaId];
  }

  @override
  Future<void> putMediaPath(String mediaId, String localPath) async =>
      media[mediaId] = localPath;

  // Encoded like the Hive store, so a checkpoint must survive JSON.
  @override
  Future<Map<String, dynamic>?> getDownloadCheckpoint(String deckId) async {
    if (failGetCheckpoint) throw StateError('store broken');
    return switch (checkpoints[deckId]) {
      final json? => jsonDecode(json) as Map<String, dynamic>,
      null => null,
    };
  }

  @override
  Future<void> putDownloadCheckpoint(
    String deckId,
    Map<String, dynamic> checkpoint,
  ) async {
    if (failPutCheckpoint) throw StateError('store broken');
    checkpoints[deckId] = jsonEncode(checkpoint);
  }

  @override
  Future<void> deleteDownloadCheckpoint(String deckId) async {
    if (failDeleteCheckpoint) throw StateError('store broken');
    checkpoints.remove(deckId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

const _deck = Deck(
  id: 'd1',
  name: 'Deck',
  rate: 20,
  fields: ['Front', 'Back'],
  minInterval: 0,
  defInterval: 0,
  maxInterval: 0,
  sourceDeckId: 'src',
  sourceVersion: 3,
  stats: DeckStats(
    cardsCount: 0,
    factsCount: 0,
    unseenCards: 0,
    reviewedCards: 0,
    dueCards: 0,
    hiddenCards: 0,
    newCardsToday: 0,
    totalReviews: 9,
    totalReviewsToday: 2,
    lastReviewedAt: 0,
  ),
);

Deck _remoteDeck({int sourceVersion = 3, DateTime? updatedAt}) => Deck(
  id: _deck.id,
  name: _deck.name,
  rate: _deck.rate,
  fields: _deck.fields,
  minInterval: 0,
  defInterval: 0,
  maxInterval: 0,
  sourceDeckId: _deck.sourceDeckId,
  sourceVersion: sourceVersion,
  stats: _deck.stats,
  updatedAt: updatedAt,
);

OfflineFact _fact(String id, {List<FactEntry> entries = const []}) =>
    OfflineFact(deckId: 'd1', id: id, entries: entries);

OfflineCard _card(String id, {int lastReview = 0, int dueDate = 0}) =>
    OfflineCard(
      deckId: 'd1',
      id: id,
      factId: 'f1',
      template: const [
        [0],
        [1],
      ],
      lastReview: lastReview,
      dueDate: dueDate,
    );

/// Holds back the actions passing it until it is opened, and counts them.
class _Gate {
  var _open = Completer<void>();
  var active = 0;
  var peak = 0;
  var passed = 0;

  void reset() {
    _open = Completer<void>();
    active = peak = passed = 0;
  }

  void open() => _open.complete();

  Future<void> pass() async {
    passed++;
    peak = ++active > peak ? active : peak;
    await _open.future;
    active--;
  }
}

void main() {
  late _FakeStore store;
  late Directory tmp;
  late List<int> factOffsets;
  late List<String> downloadedUrls;
  late List<String> versionLookups;

  /// Seconds waited before each retry of the media batches.
  late List<int> waits;

  setUp(() async {
    store = _FakeStore();
    tmp = await Directory.systemTemp.createTemp('offline_dl_test');
    factOffsets = [];
    downloadedUrls = [];
    versionLookups = [];
    waits = [];
  });

  tearDown(() => tmp.delete(recursive: true));

  Future<String?> writeMedia(String url, String path) async {
    downloadedUrls.add(url);
    await File(path).create(recursive: true);
    return path;
  }

  OfflinePackageDownloader build({
    FetchDeckFn? fetchDeck,
    FetchFactsPageFn? fetchFactsPage,
    List<List<OfflineFact>> pages = const [[]],
    Object? factsError,
    List<String>? factIds,
    Object? factIdsError,
    List<OfflineCard> remoteCards = const [],
    Object? cardsError,
    FetchCardsFn? fetchCards,
    DownloadMediaFn? downloadMedia,
    DownloadMediaBatchFn? downloadMediaBatch,
    CancellableMediaBatchFn? backgroundMediaBatch,
    FetchMediaVersionsFn? fetchMediaVersions,
    bool online = true,
    int now = 1000,
    int Function()? clock,
    ValueListenable<bool>? foreground,
    Future<bool> Function()? isOnline,
    Stream<void> Function()? connectivityChanged,
    Future<void> Function(Duration)? wait,
    void Function(bool downloading)? onDownloading,
  }) => OfflinePackageDownloader(
    store: store,
    mediaRootDir: tmp.path,
    fetchDeck: fetchDeck ?? (_) async => _deck,
    fetchFactsPage:
        fetchFactsPage ??
        (deckId, limit, offset) async {
          if (factsError != null) throw factsError;
          final index = factOffsets.length;
          factOffsets.add(offset);
          expect(limit, OfflinePackageDownloader.factsPageSize);
          return OfflineFactsPage(
            facts: pages[index],
            hasMore: index < pages.length - 1,
          );
        },
    fetchFactIds: (_) async {
      if (factIdsError != null) throw factIdsError;
      return factIds;
    },
    fetchCards:
        fetchCards ??
        (_) async {
          if (cardsError != null) throw cardsError;
          return remoteCards;
        },
    downloadMedia: downloadMedia ?? writeMedia,
    // A server without the batch endpoint: every file goes one at a time.
    downloadMediaBatch:
        downloadMediaBatch ??
        (_, _) async => throw const MediaBatchUnsupported(),
    backgroundMediaBatch: backgroundMediaBatch,
    fetchMediaVersions:
        fetchMediaVersions ??
        (deckId, factId) async {
          versionLookups.add(factId);
          return const {};
        },
    nowSec: clock ?? () => now,
    isOnline: isOnline ?? () async => online,
    foreground: foreground,
    connectivityChanged: connectivityChanged,
    wait: wait ?? (delay) async => waits.add(delay.inSeconds),
    onDownloading: onDownloading,
  );

  test('fetches all fact pages and marks the deck ready', () async {
    final ok = await build(
      pages: [
        List.generate(200, (i) => _fact('a$i')),
        [_fact('b0')],
      ],
    ).download('d1');

    expect(ok, isTrue);
    expect(factOffsets, [0, 200]);
    expect(store.facts, hasLength(201));
    final deck = store.decks['d1']!;
    expect(deck.downloadedAt, 1000);
    expect(deck.name, 'Deck');
    expect(deck.fields, ['Front', 'Back']);
    expect(deck.rate, 20);
    expect(deck.sourceDeckId, 'src');
    expect(deck.sourceVersion, 3);
    expect(deck.totalReviews, 9);
    expect(deck.totalReviewsToday, 2);
    expect(deck.lastSyncedAt, 1000);
  });

  test('stops paging on an empty page even if hasMore is set', () async {
    final downloader = OfflinePackageDownloader(
      store: store,
      mediaRootDir: tmp.path,
      fetchDeck: (_) async => _deck,
      fetchFactsPage: (_, _, offset) async {
        factOffsets.add(offset);
        return const OfflineFactsPage(facts: [], hasMore: true);
      },
      fetchCards: (_) async => [],
      nowSec: () => 1,
    );

    expect(await downloader.download('d1'), isTrue);
    expect(factOffsets, [0]);
  });

  test('concurrent downloads of one deck share a single run', () async {
    final downloader = build(
      pages: [
        [
          _fact('f1', entries: const [FactEntry(audio: 'aud')]),
        ],
      ],
    );

    final results = await Future.wait([
      downloader.download('d1'),
      downloader.download('d1'),
    ]);
    await downloader.download('d1');

    expect(results, [true, true]);
    expect(factOffsets, [0, 0]);
    expect(downloadedUrls, ['/api/media/aud']);
  });

  test('a fresh download runs again after the running one', () async {
    final gate = Completer<void>();
    var listings = 0;
    final downloader = OfflinePackageDownloader(
      store: store,
      mediaRootDir: tmp.path,
      fetchDeck: (_) async {
        await gate.future;
        return _deck;
      },
      // The fact added by the edit is only listed by the second run.
      fetchFactsPage: (_, _, _) async => OfflineFactsPage(
        facts: [_fact('f1'), if (++listings > 1) _fact('f2')],
        hasMore: false,
      ),
      fetchCards: (_) async => [],
      fetchMediaVersions: (_, _) async => const {},
      nowSec: () => 1,
    );

    final stale = downloader.download('d1');
    final fresh = downloader.download('d1', fresh: true);
    final shared = downloader.download('d1');
    gate.complete();

    expect(await Future.wait([stale, fresh, shared]), [true, true, true]);
    expect(listings, 2);
    expect(store.facts.keys, unorderedEquals(['f1', 'f2']));
  });

  group('downloadCards', () {
    test('wins over a running download that listed the old cards', () async {
      final oldCards = Completer<List<OfflineCard>>();
      final newCards = Completer<List<OfflineCard>>();
      final answers = [
        Future.value([_card('c1', dueDate: 1)]),
        oldCards.future,
        newCards.future,
        Future.value([_card('c1', dueDate: 3)]),
      ];
      final downloader = build(
        fetchDeck: (_) async => _remoteDeck(updatedAt: DateTime.utc(2026)),
        factIds: const [],
        fetchCards: (_) => answers.removeAt(0),
      );
      expect(await downloader.download('d1'), isTrue);

      final running = downloader.download('d1');
      await pumpEventQueue();
      final cards = downloader.downloadCards('d1');
      await pumpEventQueue();
      // The old list is written while the new one is on its way.
      oldCards.complete([_card('c1', dueDate: 2)]);
      expect(await running, isTrue);
      expect(store.cards['c1']!.dueDate, 2);
      newCards.complete([_card('c1', dueDate: 3)]);

      expect(await cards, isTrue);
      expect(store.cards['c1']!.dueDate, 3);
      expect(factOffsets, hasLength(1));
    });

    test('is not undone by a download that finishes later', () async {
      final oldCards = Completer<List<OfflineCard>>();
      final answers = [
        Future.value([_card('c1', dueDate: 1), _card('c2')]),
        oldCards.future,
        // c2 was deleted on the server after the download listed it.
        Future.value([_card('c1', dueDate: 3)]),
      ];
      final downloader = build(
        fetchDeck: (_) async => _remoteDeck(updatedAt: DateTime.utc(2026)),
        factIds: const [],
        fetchCards: (_) => answers.removeAt(0),
      );
      expect(await downloader.download('d1'), isTrue);

      final running = downloader.download('d1');
      await pumpEventQueue();
      expect(await downloader.downloadCards('d1'), isTrue);
      oldCards.complete([_card('c1', dueDate: 2), _card('c2')]);
      expect(await running, isTrue);

      expect(store.cards.keys, ['c1']);
      expect(store.cards['c1']!.dueDate, 3);
    });

    test('does not touch a copy downloaded after a removal', () async {
      for (final halted in ['d1', null]) {
        final oldCards = Completer<List<OfflineCard>>();
        final answers = [
          Future.value([_card('c1', dueDate: 1)]),
          oldCards.future,
          Future.value([_card('c1', dueDate: 3), _card('c2')]),
        ];
        final downloader = build(
          fetchFactsPage: (_, _, _) async =>
              const OfflineFactsPage(facts: [], hasMore: false),
          factIds: const [],
          fetchCards: (_) => answers.removeAt(0),
        );
        expect(await downloader.download('d1'), isTrue);

        final late = downloader.downloadCards('d1');
        await pumpEventQueue();
        await downloader.whileHalted(halted, () async {
          store.decks.clear();
          store.cards.clear();
        });
        expect(await downloader.download('d1'), isTrue);
        oldCards.complete([_card('c1', dueDate: 2)]);

        expect(await late, isFalse);
        expect(store.cards['c1']!.dueDate, 3);
        expect(store.cards.keys, unorderedEquals(['c1', 'c2']));
        store.decks.clear();
        store.cards.clear();
      }
    });

    for (final (name, before, after) in [
      (
        'an upload finished',
        _card('c1').copyWith(lastReview: 5, dirty: true),
        _card('c1').copyWith(lastReview: 5),
      ),
      ('a review', _card('c1'), _card('c1').copyWith(lastReview: 5)),
      ('hiding', _card('c1'), _card('c1').copyWith(hidden: true)),
      ('a deletion', _card('c1'), null),
    ]) {
      test('lists again when the list misses $name', () async {
        final listed = Completer<List<OfflineCard>>();
        final answers = [
          Future.value([_card('c1'), _card('c2')]),
          listed.future,
          Future.value([?after, _card('c2', dueDate: 2)]),
        ];
        final downloader = build(
          factIds: const [],
          fetchCards: (_) => answers.removeAt(0),
        );
        expect(await downloader.download('d1'), isTrue);
        await store.putCards([before]);

        final cards = downloader.downloadCards('d1');
        await pumpEventQueue();
        if (after == null) {
          store.cards.remove('c1');
        } else {
          await store.putCards([after]);
        }
        listed.complete([_card('c1'), _card('c2')]);

        expect(await cards, isTrue);
        expect(answers, isEmpty);
        expect(store.cards['c1']?.toJson(), after?.toJson());
        expect(store.cards['c2']!.dueDate, 2);
      });
    }

    test(
      'lists again when a confirmed review is behind the listed clock',
      () async {
        final listed = Completer<List<OfflineCard>>();
        final answers = [
          Future.value([_card('c1', lastReview: 1, dueDate: 2)]),
          listed.future,
          Future.value([_card('c1', lastReview: 50, dueDate: 110)]),
        ];
        final downloader = build(
          factIds: const [],
          fetchCards: (_) => answers.removeAt(0),
        );
        expect(await downloader.download('d1'), isTrue);
        await store.putCards([
          _card('c1', lastReview: 40, dueDate: 100).copyWith(dirty: true),
        ]);

        final cards = downloader.downloadCards('d1');
        await pumpEventQueue();
        await store.putCards([_card('c1', lastReview: 50, dueDate: 110)]);
        listed.complete([_card('c1', lastReview: 55, dueDate: 90)]);

        expect(await cards, isTrue);
        expect(answers, isEmpty);
        expect(store.cards['c1']!.lastReview, 50);
        expect(store.cards['c1']!.dueDate, 110);
      },
    );

    test(
      'lists again when a review started during listing is behind the clock',
      () async {
        final listed = Completer<List<OfflineCard>>();
        final answers = [
          Future.value([_card('c1', lastReview: 55, dueDate: 90)]),
          listed.future,
          Future.value([_card('c1', lastReview: 50, dueDate: 110)]),
        ];
        final downloader = build(
          factIds: const [],
          fetchCards: (_) => answers.removeAt(0),
        );
        expect(await downloader.download('d1'), isTrue);

        final cards = downloader.downloadCards('d1');
        await pumpEventQueue();
        await store.putCards([_card('c1', lastReview: 50, dueDate: 110)]);
        listed.complete([_card('c1', lastReview: 55, dueDate: 90)]);

        expect(await cards, isTrue);
        expect(store.cards['c1']!.lastReview, 50);
        expect(store.cards['c1']!.dueDate, 110);
      },
    );

    test('lists again when a confirmed review kept the listed time', () async {
      final listed = Completer<List<OfflineCard>>();
      final answers = [
        Future.value([_card('c1', lastReview: 1, dueDate: 2)]),
        listed.future,
        Future.value([_card('c1', lastReview: 50, dueDate: 110)]),
      ];
      final downloader = build(
        factIds: const [],
        fetchCards: (_) => answers.removeAt(0),
      );
      expect(await downloader.download('d1'), isTrue);
      await store.putCards([
        _card('c1', lastReview: 40, dueDate: 100).copyWith(dirty: true),
      ]);

      final cards = downloader.downloadCards('d1');
      await pumpEventQueue();
      await store.putCards([_card('c1', lastReview: 50, dueDate: 110)]);
      listed.complete([_card('c1', lastReview: 50, dueDate: 90)]);

      expect(await cards, isTrue);
      expect(store.cards['c1']!.dueDate, 110);
    });

    test(
      'lists again when a confirmed hide kept the listed schedule',
      () async {
        final listed = Completer<List<OfflineCard>>();
        final answers = [
          Future.value([_card('c1', lastReview: 1, dueDate: 2)]),
          listed.future,
          Future.value([
            _card('c1', lastReview: 1, dueDate: 2).copyWith(hidden: true),
          ]),
        ];
        final downloader = build(
          factIds: const [],
          fetchCards: (_) => answers.removeAt(0),
        );
        expect(await downloader.download('d1'), isTrue);
        await store.putCards([_card('c1').copyWith(hidden: true, dirty: true)]);

        final cards = downloader.downloadCards('d1');
        await pumpEventQueue();
        await store.putCards([
          _card('c1', lastReview: 1, dueDate: 2).copyWith(hidden: true),
        ]);
        listed.complete([_card('c1', lastReview: 1, dueDate: 2)]);

        expect(await cards, isTrue);
        expect(store.cards['c1']!.hidden, isTrue);
      },
    );

    test('without overwrite keeps a review made meanwhile', () async {
      final listed = Completer<List<OfflineCard>>();
      final answers = [
        Future.value([_card('c1', dueDate: 1), _card('c2', dueDate: 1)]),
        listed.future,
      ];
      final downloader = build(
        factIds: const [],
        fetchCards: (_) => answers.removeAt(0),
      );
      expect(await downloader.download('d1'), isTrue);

      final cards = downloader.downloadCards('d1', overwrite: false);
      await pumpEventQueue();
      await store.putCards([_card('c1', dueDate: 9)]);
      listed.complete([_card('c1', dueDate: 2), _card('c2', dueDate: 2)]);

      expect(await cards, isTrue);
      expect(store.cards['c1']!.dueDate, 9);
      expect(store.cards['c2']!.dueDate, 2);
    });

    test('a removal waits for its writes, not for its request', () async {
      final listed = Completer<List<OfflineCard>>();
      final answers = [
        Future.value([_card('c1')]),
        listed.future,
        Future.value([_card('c1', dueDate: 9)]),
      ];
      final downloader = build(
        factIds: const [],
        fetchCards: (_) => answers.removeAt(0),
      );
      expect(await downloader.download('d1'), isTrue);

      final requesting = downloader.downloadCards('d1');
      await pumpEventQueue();
      expect(await downloader.whileHalted('d1', () async => true), isTrue);

      for (final halted in ['d1', null]) {
        if (answers.isEmpty) answers.add(Future.value([_card('c1')]));
        store.putCardsGate = Completer<void>();
        final writing = downloader.downloadCards('d1');
        await pumpEventQueue();
        var removed = false;
        final removal = downloader.whileHalted(
          halted,
          () async => removed = true,
        );
        await pumpEventQueue();
        expect(removed, isFalse);
        store.putCardsGate!.complete();
        expect(await writing, isTrue);
        await removal;
        expect(removed, isTrue);
      }

      // The first request outlives the session.
      downloader.dispose();
      listed.complete([_card('c1', dueDate: 5)]);
      expect(await requesting, isFalse);
      expect(store.cards['c1']!.dueDate, isNot(5));
    });

    test('keeps the moved cards while a postpone is queued', () async {
      const postpone = StudySyncOperation(
        operationId: 'p',
        sequence: 1,
        deckId: 'd1',
        type: StudySyncType.postpone,
        createdAt: 1,
      );
      final listed = Completer<List<OfflineCard>>();
      final answers = [
        Future.value([_card('c1', dueDate: 1), _card('gone')]),
        Future.value([_card('c1', dueDate: 2), _card('c2')]),
        listed.future,
      ];
      final downloader = build(
        factIds: const [],
        fetchCards: (_) => answers.removeAt(0),
      );
      expect(await downloader.download('d1'), isTrue);

      // An earlier postpone was refused while this one is still queued.
      store.ops.add(postpone);
      store.decks['d1'] = store.decks['d1']!.copyWith(cardsOutdated: true);
      await downloader.refreshPostponedCards('d1');
      expect(store.decks['d1']!.cardsOutdated, isTrue);
      expect(store.cards['c1']!.dueDate, 1);
      expect(store.cards.keys, containsAll(['c2', 'gone']));

      // Sent while the cards from before it were on their way.
      final late = downloader.downloadCards('d1');
      await pumpEventQueue();
      store.ops.clear();
      listed.complete([_card('c1', dueDate: 2)]);
      expect(await late, isFalse);
      expect(store.cards['c1']!.dueDate, 1);
    });

    test('takes over the schedule of an answered postpone', () async {
      final answers = [
        Future.value([_card('c1', dueDate: 1)]),
        Future<List<OfflineCard>>.error(StateError('offline')),
        Future.value([_card('c1', dueDate: 2)]),
      ]..[1].ignore();
      final downloader = build(
        factIds: const [],
        fetchCards: (_) => answers.removeAt(0),
      );
      expect(await downloader.download('d1'), isTrue);
      store.decks['d1'] = store.decks['d1']!.copyWith(
        cardsOutdated: true,
        cardsRefreshDue: 4,
      );

      await downloader.refreshPostponedCards('d1');
      expect(store.decks['d1']!.cardsOutdated, isTrue);
      expect(store.decks['d1']!.cardsRefreshDue, 4);

      await downloader.refreshPostponedCards('d1');
      expect(store.cards['c1']!.dueDate, 2);
      expect(store.decks['d1']!.cardsOutdated, isFalse);
      expect(store.decks['d1']!.cardsRefreshDue, 0);
    });

    test('one refresh runs at a time, again for a newer postpone', () async {
      final listed = [
        for (var i = 0; i < 2; i++) Completer<List<OfflineCard>>(),
      ];
      var requests = 0;
      final downloader = build(fetchCards: (_) => listed[requests++].future);
      void mark(int sequence) => store.decks['d1'] = OfflineDeck(
        id: 'd1',
        name: '',
        fields: const [],
        cardsOutdated: true,
        cardsRefreshDue: sequence,
      );
      mark(1);

      final first = downloader.refreshPostponedCards('d1');
      await pumpEventQueue();
      final joined = downloader.refreshPostponedCards('d1');
      await pumpEventQueue();
      expect(requests, 1);

      // A second postpone is refused while the cards are on their way.
      mark(2);
      final again = downloader.refreshPostponedCards('d1');
      listed[0].complete([_card('c1', dueDate: 1)]);
      await pumpEventQueue();
      expect(requests, 2);
      expect(store.decks['d1']!.cardsOutdated, isTrue);
      expect(store.decks['d1']!.cardsRefreshDue, 2);

      listed[1].complete([_card('c1', dueDate: 2)]);
      await Future.wait([first, joined, again]);
      expect(store.cards['c1']!.dueDate, 2);
      expect(store.decks['d1']!.cardsOutdated, isFalse);
      expect(store.decks['d1']!.cardsRefreshDue, 0);
    });

    test('a refresh asked for while a postpone leaves the queue', () async {
      final listed = [
        for (var i = 0; i < 2; i++) Completer<List<OfflineCard>>(),
      ];
      var requests = 0;
      final downloader = build(fetchCards: (_) => listed[requests++].future);
      store.decks['d1'] = const OfflineDeck(
        id: 'd1',
        name: '',
        fields: [],
        cardsOutdated: true,
        cardsRefreshDue: 2,
      );
      // Its answer is saved, but it is not removed from the queue yet.
      store.ops.add(
        const StudySyncOperation(
          operationId: 'p',
          sequence: 2,
          deckId: 'd1',
          type: StudySyncType.postpone,
          createdAt: 1,
        ),
      );

      final first = downloader.refreshPostponedCards('d1');
      await pumpEventQueue();
      store.ops.clear();
      final second = downloader.refreshPostponedCards('d1');
      listed[0].complete([_card('c1', dueDate: 1)]);
      await pumpEventQueue();
      expect(requests, 2);

      listed[1].complete([_card('c1', dueDate: 2)]);
      await Future.wait([first, second]);
      expect(store.cards['c1']!.dueDate, 2);
      expect(store.decks['d1']!.cardsOutdated, isFalse);
      expect(store.decks['d1']!.cardsRefreshDue, 0);
    });

    test('a removal waits for writeCards, which then no longer runs', () async {
      final downloader = build();
      for (final halted in ['d1', null]) {
        final gate = Completer<void>();
        final writing = downloader.writeCards('d1', () => gate.future);
        var removed = false;
        var lateWrites = 0;
        final removal = downloader.whileHalted(halted, () async {
          removed = true;
          await downloader.writeCards('d1', () async => lateWrites++);
        });
        await pumpEventQueue();
        expect(removed, isFalse);

        gate.complete();
        await writing;
        await removal;
        expect(removed, isTrue);
        expect(lateWrites, 0);
      }

      await expectLater(
        downloader.writeCards('d1', () async => throw StateError('x')),
        throwsStateError,
      );
      // A failed write does not block a removal.
      expect(await downloader.whileHalted('d1', () async => true), isTrue);

      downloader.dispose();
      var writes = 0;
      await downloader.writeCards('d1', () async => writes++);
      expect(writes, 0);
    });

    test('writeCards waits for a download writing its cards', () async {
      final answers = [
        Future.value([_card('c1', dueDate: 1)]),
        Future.value([_card('c1', dueDate: 2)]),
      ];
      final downloader = build(
        fetchDeck: (_) async => _remoteDeck(updatedAt: DateTime.utc(2026)),
        factIds: const [],
        fetchCards: (_) => answers.removeAt(0),
      );
      expect(await downloader.download('d1'), isTrue);

      final gate = store.putCardsGate = Completer<void>();
      final running = downloader.download('d1');
      await pumpEventQueue();
      final moving = downloader.writeCards(
        'd1',
        () async => store.cards['c1'] = _card('c1', dueDate: 9),
      );
      await pumpEventQueue();
      gate.complete();
      expect(await running, isTrue);
      await moving;

      expect(store.cards['c1']!.dueDate, 9);
    });

    test('haltCount changes when a removal starts and when it ends', () async {
      final downloader = build();
      for (final halted in ['d1', null]) {
        final before = OfflinePackageDownloader.haltCount('d1');
        late (int, int) during;
        await downloader.whileHalted(
          halted,
          () async => during = OfflinePackageDownloader.haltCount('d1'),
        );
        expect(during, isNot(before));
        expect(OfflinePackageDownloader.haltCount('d1'), isNot(during));
      }
    });

    test('fails without writing when the deck is gone or unreadable', () async {
      expect(
        await build(remoteCards: [_card('c1')]).downloadCards('d1'),
        isFalse,
      );
      expect(store.cards, isEmpty);
      expect(
        await build(cardsError: StateError('x')).downloadCards('d1'),
        isFalse,
      );
      final disposed = build()..dispose();
      expect(await disposed.downloadCards('d1'), isFalse);
    });
  });

  test('a first download keeps a postpone mark set meanwhile', () async {
    final downloader = build(
      fetchCards: (_) async {
        await store.putDeck(
          const OfflineDeck(
            id: 'd1',
            name: '',
            fields: [],
            cardsOutdated: true,
            cardsRefreshDue: 4,
          ),
        );
        return [_card('c1')];
      },
    );

    expect(await downloader.download('d1'), isTrue);

    final deck = store.decks['d1']!;
    expect(deck.isReady, isTrue);
    expect(deck.cardsOutdated, isTrue);
    expect(deck.cardsRefreshDue, 4);
    expect(deck.name, _deck.name);
    expect(deck.totalReviews, _deck.stats.totalReviews);
  });

  group('a download of a deck marked outdated', () {
    Future<bool> isMarkedAfter(
      Future<List<OfflineCard>> Function() cards, {
      bool ready = false,
      int now = 1000,
    }) async {
      await store.putDeck(
        OfflineDeck(
          id: 'd1',
          name: '',
          fields: const [],
          downloadedAt: ready ? 1 : 0,
          sourceVersion: 3,
          remoteUpdatedAt: DateTime.utc(2026).toIso8601String(),
          cardsOutdated: true,
        ),
      );
      final downloader = build(
        fetchDeck: (_) async => _remoteDeck(updatedAt: DateTime.utc(2026)),
        fetchCards: (_) => cards(),
        now: now,
      );
      expect(await downloader.download('d1'), isTrue);
      return store.decks['d1']!.cardsOutdated;
    }

    for (final ready in [false, true]) {
      test('clears the mark (ready: $ready)', () async {
        expect(
          await isMarkedAfter(() async => [_card('c1')], ready: ready),
          isFalse,
        );
        expect(factOffsets, hasLength(ready ? 0 : 1));
      });
    }

    test('keeps the mark when a postpone runs meanwhile', () async {
      final kept = await isMarkedAfter(() async {
        await OfflinePackageDownloader.whilePostponing(
          'd1',
          () async => PostponeOutcome.applied,
        );
        return [_card('c1')];
      });
      expect(kept, isTrue);
    });

    test('keeps the mark until the server answered a postpone', () async {
      Future<bool> marked({int now = 1000}) =>
          isMarkedAfter(() async => [_card('c1')], ready: true, now: now);
      late bool kept;
      await OfflinePackageDownloader.whilePostponing('d1', () async {
        kept = await marked();
        return PostponeOutcome.applied;
      });
      expect(kept, isTrue);
      expect(await marked(), isFalse);

      // The server may still apply a request that timed out.
      await OfflinePackageDownloader.whilePostponing(
        'd1',
        () async => PostponeOutcome.failed,
        nowSec: () => 1000,
      );
      const settled = 1000 + OfflinePackageDownloader.postponeSettleSec;
      expect(await marked(now: settled - 1), isTrue);
      expect(await marked(now: settled), isFalse);

      await expectLater(
        OfflinePackageDownloader.whilePostponing(
          'd1',
          () async => throw StateError('x'),
          nowSec: () => 1000,
        ),
        throwsStateError,
      );
      expect(await marked(), isTrue);

      await OfflinePackageDownloader.whilePostponing(
        'd1',
        () async => PostponeOutcome.conflict,
      );
      expect(
        await isMarkedAfter(() async => [_card('c1')], ready: true),
        isFalse,
      );
    });
  });

  test('a disposed downloader starts no download', () async {
    final downloader = build()..dispose();

    expect(await downloader.download('d1'), isFalse);
    expect(factOffsets, isEmpty);
  });

  test('disposing while a fresh download waits skips it', () async {
    final gate = Completer<void>();
    var deckFetches = 0;
    final downloader = build(
      fetchDeck: (_) async {
        deckFetches++;
        await gate.future;
        return _deck;
      },
    );

    final running = downloader.download('d1');
    final fresh = downloader.download('d1', fresh: true);
    downloader.dispose();
    gate.complete();

    expect(await running, isTrue);
    expect(await fresh, isFalse);
    expect(deckFetches, 1);
  });

  group('whileHalted', () {
    test('stops a download before it writes and blocks new ones', () async {
      final gate = Completer<void>();
      final downloader = build(
        fetchDeck: (_) async {
          await gate.future;
          return _deck;
        },
        pages: [
          [_fact('f1')],
        ],
      );

      final running = downloader.download('d1');
      final halted = downloader.whileHalted('d1', () async {
        expect(await downloader.download('d1'), isFalse);
        return store.decks.isEmpty && store.facts.isEmpty;
      });
      gate.complete();

      expect(await running, isFalse);
      expect(await halted, isTrue);
      expect(factOffsets, isEmpty);
      expect(await downloader.download('d1'), isTrue);
      expect(store.decks['d1']!.isReady, isTrue);
    });

    test('cancels a background batch in flight instead of waiting', () async {
      final started = Completer<void>();
      var cancelled = false;
      final downloader = build(
        pages: [
          [
            _fact('f1', entries: [FactEntry(audio: 'a1')]),
          ],
        ],
        backgroundMediaBatch: (keys, onPart, cancel) async {
          started.complete();
          // The OS saves the response only once all of it is in.
          await cancel;
          cancelled = true;
          throw StateError('media batch canceled');
        },
      );

      final running = downloader.download('d1');
      await started.future;
      final halted = await downloader.whileHalted('d1', () async => true);

      expect(halted, isTrue);
      expect(cancelled, isTrue);
      expect(await running, isFalse);
      expect(store.media, isEmpty);
      expect(downloadedUrls, isEmpty);
      expect(store.decks, isEmpty);
    });

    test('a halt stops batches that had not started yet', () async {
      // More batches than workers, so a worker goes on to another batch.
      const n =
          OfflinePackageDownloader.mediaBatchSize *
              OfflinePackageDownloader.mediaBatchConcurrency +
          1;
      late OfflinePackageDownloader downloader;
      Future<bool>? halted;
      final halting = Completer<void>();
      var calls = 0;
      downloader = build(
        pages: [
          [
            _fact(
              'f1',
              entries: [for (var i = 0; i < n; i++) FactEntry(audio: 'a$i')],
            ),
          ],
        ],
        downloadMediaBatch: (keys, onPart) async {
          if (++calls == 1) {
            // The other workers start their batches meanwhile.
            await Future<void>.delayed(Duration.zero);
            halted = downloader.whileHalted('d1', () async => true);
            halting.complete();
            return;
          }
          await halting.future;
        },
      );

      expect(await downloader.download('d1'), isFalse);

      expect(await halted, isTrue);
      expect(calls, OfflinePackageDownloader.mediaBatchConcurrency);
      expect(downloadedUrls, isEmpty);
    });

    test('every background batch is handed to the OS at once', () async {
      const n =
          OfflinePackageDownloader.mediaBatchSize *
              OfflinePackageDownloader.mediaBatchConcurrency +
          1;
      final started = <List<String>>[];
      final release = Completer<void>();
      final downloader = build(
        pages: [
          [
            _fact(
              'f1',
              entries: [for (var i = 0; i < n; i++) FactEntry(audio: 'a$i')],
            ),
          ],
        ],
        backgroundMediaBatch: (keys, onPart, _) async {
          started.add(keys);
          await release.future;
          for (final key in keys) {
            await onPart(key, Stream.value(const [0x49, 0x44, 0x33]));
          }
        },
      );

      final running = downloader.download('d1');
      await pumpEventQueue();
      expect(
        started,
        hasLength(OfflinePackageDownloader.mediaBatchConcurrency + 1),
      );

      release.complete();
      expect(await running, isTrue);
      expect(downloadedUrls, isEmpty);
    });

    test('halting one deck leaves other decks downloading', () async {
      final downloader = build();

      final other = await downloader.whileHalted(
        'd1',
        () => downloader.download('d2'),
      );

      expect(other, isTrue);
      expect(store.decks.keys, ['d2']);
    });

    /// A downloader whose facts listing or cards fetch waits on [gate]; the
    /// step name is added to [reached] when the download gets there.
    OfflinePackageDownloader gatedAt(
      String step,
      Completer<void> gate,
      List<String> reached,
    ) => OfflinePackageDownloader(
      store: store,
      mediaRootDir: tmp.path,
      fetchDeck: (_) async => _deck,
      fetchFactsPage: (_, _, _) async {
        if (step == 'facts') {
          reached.add(step);
          await gate.future;
        }
        return OfflineFactsPage(facts: [_fact('f1')], hasMore: false);
      },
      fetchCards: (_) async {
        if (step == 'cards') {
          reached.add(step);
          await gate.future;
        }
        return [_card('c1')];
      },
      fetchMediaVersions: (_, _) async => const {},
      nowSec: () => 1,
    );

    for (final step in ['facts', 'cards']) {
      test('stops while fetching $step without writing them', () async {
        final gate = Completer<void>();
        final reached = <String>[];
        final downloader = gatedAt(step, gate, reached);

        final running = downloader.download('d1');
        while (reached.isEmpty) {
          await Future<void>.delayed(Duration.zero);
        }
        final halted = downloader.whileHalted('d1', () async {});
        gate.complete();
        await halted;

        expect(await running, isFalse);
        expect(store.facts.keys, step == 'facts' ? isEmpty : ['f1']);
        expect(store.cards, isEmpty);
        expect(store.decks, isEmpty);
      });
    }

    test('drops the media file being downloaded', () async {
      final gate = Completer<void>();
      String? partPath;
      final downloader = build(
        pages: [
          [
            _fact('f1', entries: const [FactEntry(audio: 'aud')]),
          ],
        ],
        downloadMedia: (url, path) async {
          partPath = path;
          await gate.future;
          return writeMedia(url, path);
        },
      );

      final running = downloader.download('d1');
      while (partPath == null) {
        await Future<void>.delayed(Duration.zero);
      }
      final halted = downloader.whileHalted(null, () async {});
      gate.complete();
      await halted;

      expect(await running, isFalse);
      expect(store.media, isEmpty);
      expect(store.decks, isEmpty);
      expect(File(partPath!).existsSync(), isFalse);
    });
  });

  group('progress', () {
    /// Every value [OfflinePackageDownloader.progressOf] announces for
    /// 'd1' while [run] executes.
    Future<List<double?>> record(
      OfflinePackageDownloader downloader,
      Future<void> Function() run,
    ) async {
      final values = <double?>[];
      final progress = downloader.progressOf('d1');
      void listener() => values.add(progress.value);
      progress.addListener(listener);
      await run();
      progress.removeListener(listener);
      return values;
    }

    void expectValues(List<double?> actual, List<double?> expected) {
      expect(actual, hasLength(expected.length), reason: '$actual');
      for (var i = 0; i < expected.length; i++) {
        if (expected[i] == null) {
          expect(actual[i], isNull, reason: '$actual');
        } else {
          expect(actual[i], closeTo(expected[i]!, 1e-9), reason: '$actual');
        }
      }
    }

    final twoMedia = [
      [
        _fact(
          'f1',
          entries: const [
            FactEntry(audio: 'a1'),
            FactEntry(audio: 'a2'),
          ],
        ),
        _fact('f2'),
      ],
    ];

    test('is idle before and after a download', () async {
      final downloader = build();
      expect(downloader.progressOf('d1').value, isNull);
      await downloader.download('d1');
      expect(downloader.progressOf('d1').value, isNull);
    });

    test('moves through every stage up to 1 and then clears', () async {
      final downloader = build(pages: twoMedia, factIds: ['f1', 'f2']);

      final values = await record(downloader, () => downloader.download('d1'));

      expectValues(values, [0, 0.05, 0.35, 0.65, 0.95, 1, null]);
    });

    test('counts a failed media file as done', () async {
      final downloader = build(
        pages: twoMedia,
        factIds: ['f1', 'f2'],
        downloadMedia: (url, path) async =>
            url.endsWith('a1') ? throw StateError('x') : writeMedia(url, path),
      );

      final values = await record(downloader, () => downloader.download('d1'));

      expectValues(values, [0, 0.05, 0.35, 0.65, 0.95, 1, null]);
    });

    test('reports the facts share per page of the id list total', () async {
      final downloader = build(
        pages: [
          List.generate(200, (i) => _fact('a$i')),
          [_fact('b0')],
        ],
        factIds: [for (var i = 0; i < 200; i++) 'a$i', 'b0'],
      );

      final values = await record(downloader, () => downloader.download('d1'));

      expectValues(values, [0, 0.05, 0.05 + 0.30 * 200 / 201, 0.35, 1, null]);
    });

    for (final (name, ids, error) in [
      ('is unavailable', null, null),
      ('is empty', <String>[], null),
      ('cannot be read', null, StateError('x')),
    ]) {
      test('jumps over the facts stage when the id list $name', () async {
        final downloader = build(
          pages: twoMedia,
          factIds: ids,
          factIdsError: error,
        );

        final values = await record(
          downloader,
          () => downloader.download('d1'),
        );

        expectValues(values, [0, 0.05, 0.35, 0.65, 0.95, 1, null]);
      });
    }

    test('clears when the download fails', () async {
      final downloader = build(factsError: StateError('x'));

      final values = await record(downloader, () => downloader.download('d1'));

      expectValues(values, [0, 0.05, null]);
    });

    test('clears when the deck is halted', () async {
      final gate = Completer<void>();
      final downloader = build(
        fetchDeck: (_) async {
          await gate.future;
          return _deck;
        },
      );

      final values = await record(downloader, () async {
        final running = downloader.download('d1');
        final halted = downloader.whileHalted('d1', () async {});
        gate.complete();
        await halted;
        await running;
      });

      expectValues(values, [0, null]);
    });

    test('concurrent callers share one progress', () async {
      final downloader = build(pages: twoMedia, factIds: ['f1', 'f2']);

      final values = await record(downloader, () async {
        await Future.wait([
          downloader.download('d1'),
          downloader.download('d1'),
        ]);
      });

      expectValues(values, [0, 0.05, 0.35, 0.65, 0.95, 1, null]);
    });

    test('reads failed after a failure until the next run starts', () async {
      var fail = true;
      final downloader = build(
        fetchDeck: (_) async => fail ? throw StateError('x') : _deck,
      );
      final failed = downloader.failedOf('d1');
      expect(failed.value, isFalse);

      expect(await downloader.download('d1'), isFalse);
      expect(failed.value, isTrue);

      fail = false;
      final seen = <bool>[];
      failed.addListener(() => seen.add(failed.value));
      expect(await downloader.download('d1'), isTrue);
      expect(failed.value, isFalse);
      expect(seen, [false]);
    });

    test('a download stopped for removal is not a failure', () async {
      final gate = Completer<void>();
      final downloader = build(
        fetchDeck: (_) async {
          await gate.future;
          return _deck;
        },
      );

      final running = downloader.download('d1');
      final halted = downloader.whileHalted('d1', () async {});
      gate.complete();
      await halted;
      await running;

      expect(downloader.failedOf('d1').value, isFalse);
    });

    test('screen off pauses a download and resumes it in front', () async {
      final foreground = ValueNotifier(true);
      final gate = Completer<void>();
      var calls = 0;
      final downloader = build(
        foreground: foreground,
        fetchDeck: (_) async {
          calls++;
          if (calls == 1) {
            foreground.value = false;
            await gate.future;
            throw StateError('connection lost');
          }
          return _deck;
        },
      );

      final first = downloader.download('d1');
      await Future<void>.delayed(Duration.zero);
      gate.complete();

      expect(await first, isFalse);
      expect(calls, 1);
      expect(downloader.failedOf('d1').value, isFalse);
      expect(downloader.progressOf('d1').value, isNotNull);

      foreground.value = true;
      for (var i = 0; i < 200 && !store.decks.containsKey('d1'); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      expect(calls, 2);
      expect(store.decks.containsKey('d1'), isTrue);
      expect(downloader.failedOf('d1').value, isFalse);
      expect(downloader.progressOf('d1').value, isNull);
    });

    test('a failure just after returning to the front still resumes', () async {
      final foreground = ValueNotifier(true);
      var calls = 0;
      final downloader = build(
        foreground: foreground,
        fetchDeck: (_) async {
          calls++;
          if (calls == 1) {
            foreground.value = false;
            foreground.value = true;
            throw StateError('connection lost');
          }
          return _deck;
        },
      );

      expect(await downloader.download('d1'), isFalse);
      for (var i = 0; i < 200 && !store.decks.containsKey('d1'); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      expect(calls, 2);
      expect(downloader.failedOf('d1').value, isFalse);
    });

    test('a failure while staying in front is still a failure', () async {
      final downloader = build(
        foreground: ValueNotifier(true),
        fetchDeck: (_) async => throw StateError('x'),
      );

      expect(await downloader.download('d1'), isFalse);
      expect(downloader.failedOf('d1').value, isTrue);
      expect(downloader.progressOf('d1').value, isNull);
    });

    test('screen off during a media file retries that file', () async {
      final foreground = ValueNotifier(true);
      var calls = 0;
      final downloader = build(
        foreground: foreground,
        fetchFactsPage: (_, _, _) async => OfflineFactsPage(
          facts: [
            _fact('f1', entries: const [FactEntry(audio: 'aud')]),
          ],
          hasMore: false,
        ),
        downloadMedia: (url, path) async {
          calls++;
          if (calls == 1) {
            foreground.value = false;
            throw StateError('reset');
          }
          return writeMedia(url, path);
        },
      );

      expect(await downloader.download('d1'), isFalse);
      expect(downloader.failedOf('d1').value, isFalse);
      expect(store.decks.containsKey('d1'), isFalse);

      foreground.value = true;
      for (var i = 0; i < 200 && store.decks['d1'] == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      expect(calls, 2);
      expect(store.decks['d1']?.isReady, isTrue);
      expect(downloader.failedOf('d1').value, isFalse);
    });

    test('screen off stops taking media files until the app is back', () async {
      const extra = 4;
      final total = OfflinePackageDownloader.mediaDownloadConcurrency + extra;
      final foreground = ValueNotifier(true);
      var calls = 0;
      final downloader = build(
        foreground: foreground,
        fetchFactsPage: (_, _, _) async => OfflineFactsPage(
          facts: [
            for (var i = 0; i < total; i++)
              _fact('f$i', entries: [FactEntry(audio: 'a$i')]),
          ],
          hasMore: false,
        ),
        downloadMedia: (url, path) async {
          if (++calls == OfflinePackageDownloader.mediaDownloadConcurrency) {
            foreground.value = false;
          }
          await Future<void>.delayed(Duration.zero);
          return writeMedia(url, path);
        },
      );

      expect(await downloader.download('d1'), isFalse);
      expect(calls, OfflinePackageDownloader.mediaDownloadConcurrency);
      expect(store.decks.containsKey('d1'), isFalse);
      expect(downloader.failedOf('d1').value, isFalse);

      foreground.value = true;
      for (var i = 0; i < 200 && store.decks['d1'] == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      expect(calls, total);
      expect(store.decks['d1']?.isReady, isTrue);
    });

    test('removing a deck drops a download paused by screen off', () async {
      final foreground = ValueNotifier(false);
      var calls = 0;
      final downloader = build(
        foreground: foreground,
        fetchDeck: (_) async {
          calls++;
          throw StateError('connection lost');
        },
      );

      expect(await downloader.download('d1'), isFalse);
      expect(downloader.progressOf('d1').value, isNotNull);

      await downloader.whileHalted('d1', () async {});
      expect(downloader.progressOf('d1').value, isNull);

      foreground.value = true;
      await Future<void>.delayed(Duration.zero);
      expect(calls, 1);
      expect(store.decks.containsKey('d1'), isFalse);
    });

    test('clearing the account drops every paused download', () async {
      final foreground = ValueNotifier(false);
      var calls = 0;
      final downloader = build(
        foreground: foreground,
        fetchDeck: (_) async {
          calls++;
          throw StateError('connection lost');
        },
      );

      expect(await downloader.download('d1'), isFalse);
      await downloader.whileHalted(null, () async {});
      foreground.value = true;
      await Future<void>.delayed(Duration.zero);

      expect(calls, 1);
      expect(downloader.progressOf('d1').value, isNull);
    });

    test('a download stopped for removal is not resumed', () async {
      final foreground = ValueNotifier(true);
      final gate = Completer<void>();
      var calls = 0;
      final downloader = build(
        foreground: foreground,
        fetchDeck: (_) async {
          calls++;
          foreground.value = false;
          await gate.future;
          throw StateError('connection lost');
        },
      );

      final running = downloader.download('d1');
      await Future<void>.delayed(Duration.zero);
      final halted = downloader.whileHalted('d1', () async {});
      gate.complete();
      await halted;
      expect(await running, isFalse);

      foreground.value = true;
      await Future<void>.delayed(Duration.zero);
      expect(calls, 1);
      expect(downloader.failedOf('d1').value, isFalse);
    });

    group('resuming at the media', () {
      late ValueNotifier<bool> foreground;
      late int deckFetches;
      late int factFetches;
      late int mediaCalls;
      late int cardFetches;
      late bool failCards;
      late OfflinePackageDownloader built;
      late int snapshot;
      late List<String> listed;

      /// The first media file fails with the screen off; the cards fail while
      /// [failCards] is set. The deck is listed at [snapshot] with the facts
      /// of [listed].
      OfflinePackageDownloader buildPausing() {
        foreground = ValueNotifier(true);
        snapshot = _deck.sourceVersion;
        listed = ['f1'];
        deckFetches = 0;
        factFetches = 0;
        mediaCalls = 0;
        cardFetches = 0;
        failCards = false;
        return built = build(
          foreground: foreground,
          fetchDeck: (_) async {
            deckFetches++;
            final json = jsonDecode(jsonEncode(_deck.toJson()));
            return Deck.fromJson({...json, 'source_version': snapshot});
          },
          fetchFactsPage: (_, _, offset) async {
            factFetches++;
            return OfflineFactsPage(
              facts: [
                for (final id in listed.skip(offset))
                  _fact(id, entries: [FactEntry(audio: 'a-$id')]),
              ],
              hasMore: false,
            );
          },
          factIds: listed,
          downloadMedia: (url, path) async {
            mediaCalls++;
            if (mediaCalls == 1) {
              foreground.value = false;
              throw StateError('reset');
            }
            return writeMedia(url, path);
          },
          fetchCards: (_) async {
            cardFetches++;
            if (failCards) throw StateError('broken');
            return const [];
          },
        );
      }

      /// Waits for the resumed run, which writes a real media file, to end.
      Future<void> settle() async {
        for (var i = 0; i < 50; i++) {
          await Future<void>.delayed(Duration.zero);
        }
        for (var i = 0; i < 500 && built.progressOf('d1').value != null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
      }

      test('skips the deck and facts already fetched', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        foreground.value = true;
        await settle();

        expect(mediaCalls, 2);
        expect(deckFetches, 2);
        expect(factFetches, 1);
        expect(store.decks['d1']?.isReady, isTrue);
        expect(store.decks['d1']?.totalReviews, 9);
        expect(downloader.progressOf('d1').value, isNull);
      });

      test('skips the facts after an app restart', () async {
        expect(await buildPausing().download('d1'), isFalse);

        final restarted = buildPausing();
        mediaCalls = 1; // The new process does not pause again.
        expect(await restarted.download('d1'), isTrue);

        expect(factFetches, 0);
        expect(store.decks['d1']?.isReady, isTrue);
      });

      test('fetches the facts again when their count changed', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        listed.add('f2');
        foreground.value = true;
        await settle();

        expect(factFetches, 2);
        expect(store.facts.keys, unorderedEquals(['f1', 'f2']));
        expect(downloadedUrls, ['/api/media/a-f1', '/api/media/a-f2']);
        expect(store.decks['d1']?.isReady, isTrue);
      });

      test('fetches the facts again when they changed at one count', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        listed[0] = 'f2';
        foreground.value = true;
        await settle();

        expect(factFetches, 2);
        expect(store.facts.keys, ['f2']);
        expect(store.decks['d1']?.isReady, isTrue);
      });

      test('fetches the facts again when the snapshot changed', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        final values = <double?>[];
        downloader
            .progressOf('d1')
            .addListener(() => values.add(downloader.progressOf('d1').value));
        snapshot++;
        foreground.value = true;
        await settle();

        expect(values.first, 0);
        expect(factFetches, 2);
        expect(store.decks['d1']?.sourceVersion, _deck.sourceVersion + 1);
      });

      test(
        'a fresh download fetches again and replaces the paused one',
        () async {
          final downloader = buildPausing();

          expect(await downloader.download('d1'), isFalse);
          // Still in the background, so it pauses again before looking up
          // the versions of its page, which the resumed run fetches anew.
          expect(await downloader.download('d1', fresh: true), isFalse);
          expect(mediaCalls, 1);
          foreground.value = true;
          await settle();

          expect(deckFetches, 3);
          expect(factFetches, 3);
          expect(mediaCalls, 2);
          expect(store.decks['d1']?.isReady, isTrue);
        },
      );

      test('a failure after resuming forgets the checkpoint', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        failCards = true;
        foreground.value = true;
        await settle();
        expect(deckFetches, 2);
        expect(downloader.failedOf('d1').value, isTrue);

        failCards = false;
        expect(await downloader.download('d1'), isTrue);
        expect(deckFetches, 3);
        expect(factFetches, 2);
      });

      test('removing the paused deck forgets the checkpoint', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        await downloader.whileHalted('d1', () async {});
        foreground.value = true;

        expect(await downloader.download('d1'), isTrue);
        expect(deckFetches, 2);
        expect(factFetches, 2);
      });

      test('the file cut off by the pause is not counted', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);

        expect(downloader.progressOf('d1').value, closeTo(0.35, 1e-9));
      });

      test('a list refresh while paused leaves one resume', () async {
        final downloader = buildPausing();

        await downloader.resumeMissing(['d1']);
        await downloader.resumeMissing(['d1']);
        expect(mediaCalls, 1);
        foreground.value = true;
        await settle();

        expect(cardFetches, 1);
        expect(store.decks['d1']?.isReady, isTrue);
      });

      test('a list refresh in the background keeps the deck paused', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        await downloader.resumeMissing(['d1']);
        expect(store.decks.containsKey('d1'), isFalse);
        expect(mediaCalls, 1);
        foreground.value = true;
        await settle();

        expect(deckFetches, 3);
        expect(mediaCalls, 2);
        expect(cardFetches, 1);
        expect(store.decks['d1']?.isReady, isTrue);
      });
    });

    group('resuming the facts', () {
      late ValueNotifier<bool> foreground;
      late int deckFetches;
      late List<int> offsets;
      late List<String> ids;
      late bool countUnknown;
      late bool online;
      late bool probeFails;
      late Completer<void>? probeGate;
      late StreamController<void> restored;
      late DateTime? updatedAt;

      /// Three fact pages; the second fails once with the screen off unless
      /// [pause] is false.
      OfflinePackageDownloader buildPausing({bool pause = true}) {
        foreground = ValueNotifier(true);
        deckFetches = 0;
        offsets = [];
        ids = List.generate(401, (i) => 'f$i');
        countUnknown = false;
        online = true;
        probeFails = false;
        probeGate = null;
        restored = StreamController<void>.broadcast();
        addTearDown(restored.close);
        updatedAt = null;
        var paused = !pause;
        return OfflinePackageDownloader(
          store: store,
          mediaRootDir: tmp.path,
          fetchDeck: (_) async {
            deckFetches++;
            return _remoteDeck(updatedAt: updatedAt);
          },
          fetchFactsPage: (_, limit, offset) async {
            offsets.add(offset);
            if (offset == limit && !paused) {
              paused = true;
              foreground.value = false;
              throw StateError('connection lost');
            }
            final page = ids.skip(offset).take(limit);
            return OfflineFactsPage(
              facts: [for (final id in page) _fact(id)],
              hasMore: offset + limit < ids.length,
              tags: [
                if (offset == 0)
                  const Tag(id: 't1', name: 'N5', description: ''),
              ],
            );
          },
          fetchFactIds: (_) async => countUnknown ? null : ids,
          fetchCards: (_) async => const [],
          nowSec: () => 1000,
          isOnline: () async {
            await probeGate?.future;
            if (probeFails) throw StateError('no connectivity');
            return online;
          },
          foreground: foreground,
          connectivityChanged: () => restored.stream,
        );
      }

      Future<void> settle() async {
        for (var i = 0; i < 50; i++) {
          await Future<void>.delayed(Duration.zero);
        }
      }

      test('continues after the pages already fetched', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        final bar = downloader.progressOf('d1').value!;
        final values = <double?>[];
        downloader
            .progressOf('d1')
            .addListener(() => values.add(downloader.progressOf('d1').value));
        foreground.value = true;
        await settle();

        expect(offsets, [0, 200, 200, 400]);
        expect(deckFetches, 2);
        expect(store.decks['d1']?.isReady, isTrue);
        expect(store.facts.length, 401);
        expect(values.first, greaterThan(bar));
      });

      test('continues from the saved pages after an app restart', () async {
        expect(await buildPausing().download('d1'), isFalse);

        // A new process: nothing is left in memory, only the store.
        expect(await buildPausing(pause: false).download('d1'), isTrue);

        expect(offsets, [200, 400]);
        expect(store.facts.length, 401);
        expect(store.decks['d1']?.isReady, isTrue);
        expect([for (final t in store.decks['d1']!.tags) t.id], ['t1']);
        expect(store.checkpoints, isEmpty);
      });

      test('starts over when a saved fact is no longer stored', () async {
        expect(await buildPausing().download('d1'), isFalse);
        store.facts.remove('f0');

        expect(await buildPausing(pause: false).download('d1'), isTrue);

        expect(offsets, [0, 200, 400]);
        expect(store.facts.length, 401);
      });

      test('starts over when the deck updated_at moved', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        updatedAt = DateTime.utc(2026, 11, 14);
        foreground.value = true;
        await settle();

        expect(offsets, [0, 200, 0, 200, 400]);
        expect(store.decks['d1']?.isReady, isTrue);
      });

      test('starts over from a checkpoint without updated_at', () async {
        expect(await buildPausing().download('d1'), isFalse);
        final saved = jsonDecode(store.checkpoints['d1']!) as Map;
        store.checkpoints['d1'] = jsonEncode(saved..remove('updatedAt'));

        expect(await buildPausing(pause: false).download('d1'), isTrue);

        expect(offsets, [0, 200, 400]);
      });

      test('stays paused when back in front offline', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        online = false;
        foreground.value = true;
        await settle();

        expect(offsets, [0, 200]);
        expect(downloader.failedOf('d1').value, isFalse);
        expect(downloader.progressOf('d1').value, isNotNull);

        foreground.value = false;
        online = true;
        foreground.value = true;
        await settle();

        expect(offsets, [0, 200, 200, 400]);
        expect(store.decks['d1']?.isReady, isTrue);
      });

      test('a failing network check waits for the network', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        probeFails = true;
        foreground.value = true;
        await settle();
        expect(offsets, [0, 200]);

        probeFails = false;
        restored.add(null);
        await settle();

        expect(offsets, [0, 200, 200, 400]);
        expect(store.decks['d1']?.isReady, isTrue);
      });

      test('a disposed downloader no longer resumes', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        online = false;
        foreground.value = true;
        await settle();
        downloader.dispose();
        online = true;
        restored.add(null);
        foreground.value = false;
        foreground.value = true;
        await settle();

        expect(offsets, [0, 200]);
      });

      test('a downloader disposed during a network check stays idle', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        probeGate = Completer<void>();
        foreground.value = true;
        await settle();
        downloader.dispose();
        probeGate!.complete();
        await settle();

        expect(offsets, [0, 200]);
        expect(store.decks['d1'], isNull);
      });

      test('resumes when the network comes back in front', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        online = false;
        foreground.value = true;
        await settle();
        expect(offsets, [0, 200]);

        restored.add(null);
        await settle();
        expect(offsets, [0, 200]);

        online = true;
        restored.add(null);
        await settle();

        expect(offsets, [0, 200, 200, 400]);
        expect(store.decks['d1']?.isReady, isTrue);
      });

      test('starts over when the fact count changed', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        ids = [...ids, 'f401'];
        foreground.value = true;
        await settle();

        expect(offsets, [0, 200, 0, 200, 400]);
        expect(deckFetches, 2);
        expect(store.facts.length, 402);
      });

      test('starts over when the fact count is unknown', () async {
        final downloader = buildPausing();

        expect(await downloader.download('d1'), isFalse);
        countUnknown = true;
        foreground.value = true;
        await settle();

        expect(offsets, [0, 200, 0, 200, 400]);
        expect(store.decks['d1']?.isReady, isTrue);
      });
    });
  });

  test('seeds cards after the media so online reviews are not lost', () async {
    final order = <String>[];
    await build(
      pages: [
        [
          _fact('f1', entries: const [FactEntry(audio: 'aud')]),
        ],
      ],
      fetchCards: (_) async {
        order.add('cards');
        return [_card('c1')];
      },
      downloadMedia: (url, path) {
        order.add('media');
        return writeMedia(url, path);
      },
    ).download('d1');

    expect(order, ['media', 'cards']);
    expect(store.cards.keys, ['c1']);
  });

  group('resumeMissing', () {
    var online = true;
    late List<String> fetched;

    setUp(() {
      online = true;
      fetched = [];
    });

    OfflinePackageDownloader resumer({Future<Deck> Function(String)? fetch}) =>
        OfflinePackageDownloader(
          store: store,
          mediaRootDir: tmp.path,
          fetchDeck:
              fetch ??
              (id) async {
                fetched.add(id);
                return _deck;
              },
          fetchFactsPage: (_, _, _) async =>
              const OfflineFactsPage(facts: [], hasMore: false),
          fetchFactIds: (_) async => null,
          fetchCards: (_) async => [],
          fetchMediaVersions: (_, _) async => const {},
          nowSec: () => 1,
          isOnline: () async => online,
        );

    test('downloads the decks that are not ready and skips the rest', () async {
      store.decks['r'] = const OfflineDeck(
        id: 'r',
        name: 'Ready',
        fields: [],
        downloadedAt: 5,
      );

      await resumer().resumeMissing(['r', 'a', 'b']);

      expect(fetched, unorderedEquals(['a', 'b']));
      expect(store.decks.keys, unorderedEquals(['r', 'a', 'b']));
      expect(store.decks['a']!.isReady, isTrue);
    });

    test('waits until the device is online', () async {
      final downloader = resumer();
      online = false;
      await downloader.resumeMissing(['a']);
      expect(fetched, isEmpty);

      online = true;
      await downloader.resumeMissing(['a']);
      expect(fetched, ['a']);
    });

    test(
      'tries each deck once per run, so a failing deck is not repeated',
      () async {
        var attempts = 0;
        final downloader = resumer(
          fetch: (_) async {
            attempts++;
            throw StateError('server down');
          },
        );

        await downloader.resumeMissing(['bad']);
        await downloader.resumeMissing(['bad']);

        expect(attempts, 1);
        expect(downloader.failedOf('bad').value, isTrue);
      },
    );

    test('fetches the facts of at most sixteen decks at a time', () async {
      final gate = Completer<void>();
      var active = 0;
      var peak = 0;
      final downloader = resumer(
        fetch: (id) async {
          peak = ++active > peak ? active : peak;
          await gate.future;
          active--;
          return _deck;
        },
      );

      final running = downloader.resumeMissing([
        for (var i = 0; i < 20; i++) 'd$i',
      ]);
      await pumpEventQueue();
      gate.complete();
      await running;

      expect(OfflinePackageDownloader.factsDeckConcurrency, 16);
      expect(peak, 16);
      expect(store.decks, hasLength(20));
    });

    test('joins a download that is already running', () async {
      final gate = Completer<void>();
      final downloader = resumer(
        fetch: (id) async {
          fetched.add(id);
          await gate.future;
          return _deck;
        },
      );

      final running = downloader.download('a');
      final resumed = downloader.resumeMissing(['a']);
      await Future<void>.delayed(Duration.zero);
      gate.complete();
      await Future.wait([running, resumed]);

      expect(fetched, ['a']);
    });

    test('a broken store is logged, not thrown', () async {
      store.failGetDecks = true;

      await resumer().resumeMissing(['a']);

      expect(fetched, isEmpty);
    });
  });

  group('limits shared by all decks', () {
    const mp3 = [0x49, 0x44, 0x33, 0, 0];

    final gate = _Gate();
    setUp(gate.reset);

    /// Every deck has [files] facts with one audio each.
    OfflinePackageDownloader decksOf(
      int files, {
      DownloadMediaFn? downloadMedia,
      DownloadMediaBatchFn? downloadMediaBatch,
      CancellableMediaBatchFn? backgroundMediaBatch,
      FetchMediaVersionsFn? fetchMediaVersions,
      ValueListenable<bool>? foreground,
    }) => build(
      fetchFactsPage: (deckId, _, _) async => OfflineFactsPage(
        facts: [
          for (var i = 0; i < files; i++)
            OfflineFact(
              deckId: deckId,
              id: '$deckId-f$i',
              entries: [FactEntry(audio: '$deckId-a$i')],
            ),
        ],
        hasMore: false,
      ),
      downloadMedia: downloadMedia,
      downloadMediaBatch: downloadMediaBatch,
      backgroundMediaBatch: backgroundMediaBatch,
      fetchMediaVersions: fetchMediaVersions,
      foreground: foreground,
    );

    Future<void> saveAll(
      List<String> keys,
      Future<void> Function(String key, Stream<List<int>>? bytes) onPart,
    ) async {
      for (final key in keys) {
        await onPart(key, Stream.value(mp3));
      }
    }

    test('media in progress does not hold up the facts of others', () async {
      const decks = OfflinePackageDownloader.factsDeckConcurrency + 4;
      final downloader = decksOf(
        1,
        backgroundMediaBatch: (keys, onPart, _) async {
          await gate.pass();
          await saveAll(keys, onPart);
        },
      );

      final running = downloader.resumeMissing([
        for (var i = 0; i < decks; i++) 'd$i',
      ]);
      await pumpEventQueue(times: 200);

      // Every deck handed its batch to the OS while none has finished.
      expect(gate.active, decks);
      expect(store.decks, isEmpty);

      gate.open();
      await running;
      expect(store.decks, hasLength(decks));
    });

    test('media batches', () async {
      const limit = OfflinePackageDownloader.mediaBatchConcurrency;
      final downloader = decksOf(
        OfflinePackageDownloader.mediaBatchSize * 2,
        downloadMediaBatch: (keys, onPart) async {
          await gate.pass();
          await saveAll(keys, onPart);
        },
      );

      final running = downloader.resumeMissing(['a', 'b', 'c', 'd', 'e']);
      await pumpEventQueue(times: 200);
      expect(gate.active, limit);

      gate.open();
      await running;
      expect(gate.peak, limit);
      expect(gate.passed, 10);
      expect(downloadedUrls, isEmpty);
      expect(store.decks, hasLength(5));
    });

    test('single media files', () async {
      const limit = OfflinePackageDownloader.mediaDownloadConcurrency;
      final downloader = decksOf(
        limit,
        downloadMedia: (url, path) async {
          await gate.pass();
          return writeMedia(url, path);
        },
      );

      final running = downloader.resumeMissing(['a', 'b']);
      await pumpEventQueue(times: 200);
      expect(gate.active, limit);

      gate.open();
      await running;
      expect(gate.peak, limit);
      expect(downloadedUrls, hasLength(limit * 2));
    });

    test('version lookups', () async {
      const limit = OfflinePackageDownloader.versionLookupTotal;
      final downloader = decksOf(
        8,
        fetchMediaVersions: (_, _) async {
          await gate.pass();
          return const {};
        },
      );

      final running = downloader.resumeMissing([
        for (var i = 0; i < 6; i++) 'd$i',
      ]);
      await pumpEventQueue(times: 200);
      expect(gate.active, limit);

      gate.open();
      await running;
      expect(gate.peak, limit);
      expect(gate.passed, 48);
    });

    test('decks resumed together after a pause', () async {
      const limit = OfflinePackageDownloader.mediaBatchConcurrency;
      final foreground = ValueNotifier(true);
      var cutOff = true;
      final downloader = decksOf(
        1,
        foreground: foreground,
        downloadMediaBatch: (keys, onPart) async {
          await gate.pass();
          if (cutOff) throw StateError('connection lost');
          await saveAll(keys, onPart);
        },
      );
      final ids = [for (var i = 0; i < 13; i++) 'd$i'];

      final running = downloader.resumeMissing(ids);
      await pumpEventQueue(times: 200);
      expect(gate.active, limit);
      foreground.value = false;
      gate.open();
      await running;
      // The decks still waiting for a slot sent no request.
      expect(gate.passed, limit);
      expect(store.decks, isEmpty);

      gate.reset();
      cutOff = false;
      foreground.value = true;
      await pumpEventQueue(times: 200);
      expect(gate.active, limit);

      gate.open();
      while (store.decks.length < ids.length) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(gate.peak, limit);
      expect(store.decks.keys, unorderedEquals(ids));
    });

    test(
      'files waiting for a slot do not start once the app is left',
      () async {
        const files = OfflinePackageDownloader.mediaDownloadConcurrency;
        final foreground = ValueNotifier(true);
        final downloader = decksOf(
          files,
          foreground: foreground,
          downloadMedia: (url, path) async {
            await gate.pass();
            return writeMedia(url, path);
          },
        );
        final running = downloader.resumeMissing(['a', 'b']);
        await pumpEventQueue(times: 200);
        foreground.value = false;
        gate.open();
        await running;
        expect(gate.passed, files);
      },
    );

    test(
      'lookups waiting for a slot do not start once the app is left',
      () async {
        final foreground = ValueNotifier(true);
        final downloader = decksOf(
          8,
          foreground: foreground,
          fetchMediaVersions: (_, _) async {
            await gate.pass();
            return const {};
          },
        );
        final running = downloader.resumeMissing([
          for (var i = 0; i < 6; i++) 'v$i',
        ]);
        await pumpEventQueue(times: 200);
        foreground.value = false;
        gate.open();
        await running;
        expect(gate.passed, OfflinePackageDownloader.versionLookupTotal);
      },
    );
  });

  group('refreshIfStale', () {
    const ready = OfflineDeck(
      id: 'd1',
      name: 'Old',
      fields: [],
      downloadedAt: 1,
    );
    const now = 10000;

    test('does nothing offline', () async {
      await build(online: false).refreshIfStale('d1');

      expect(factOffsets, isEmpty);
      expect(store.decks, isEmpty);
    });

    test('first download runs', () async {
      await build(now: now).refreshIfStale('d1');

      expect(factOffsets, [0]);
      expect(store.decks['d1']!.downloadedAt, now);
    });

    test('refreshes a ready deck on every open', () async {
      store.decks['d1'] = ready;
      final downloader = build(
        now: now,
        fetchFactsPage: (_, _, offset) async {
          factOffsets.add(offset);
          return const OfflineFactsPage(facts: [], hasMore: false);
        },
      );

      await downloader.refreshIfStale('d1');
      expect(downloader.failedOf('d1').value, isFalse);
      await downloader.refreshIfStale('d1');
      expect(downloader.failedOf('d1').value, isFalse);

      expect(factOffsets, [0, 0]);
      expect(store.decks['d1']!.downloadedAt, 1);
    });

    group('with an unchanged snapshot', () {
      final updatedAt = DateTime.utc(2026, 11, 14, 12);
      final remote = _remoteDeck(updatedAt: updatedAt);
      final stamp = updatedAt.toIso8601String();
      final stored = OfflineDeck(
        id: 'd1',
        name: 'Deck',
        fields: const [],
        sourceDeckId: 'src',
        sourceVersion: 3,
        downloadedAt: 1,
        lastSyncedAt: 7,
        tags: const [Tag(id: 't1', name: 'N5', description: '')],
        remoteUpdatedAt: stamp,
      );

      OfflinePackageDownloader refresher({Deck? deck}) => build(
        now: now,
        fetchDeck: (_) async => deck ?? remote,
        pages: [
          [
            _fact('f1', entries: const [FactEntry(audio: 'a1')]),
          ],
        ],
        factIds: ['f1'],
        remoteCards: [_card('c1', lastReview: 50, dueDate: 90)],
      );

      setUp(() => store.decks['d1'] = stored);

      test('re-reads only the cards', () async {
        await refresher().refreshIfStale('d1');

        expect(factOffsets, isEmpty);
        expect(downloadedUrls, isEmpty);
        expect(store.cards['c1']!.lastReview, 50);
        final deck = store.decks['d1']!;
        expect(deck.downloadedAt, 1);
        expect(deck.tags.single.name, 'N5');
        expect(deck.remoteUpdatedAt, stamp);
        expect(deck.totalReviews, 9);
      });

      test('keeps counters a flush wrote during the refresh', () async {
        final downloader = build(
          now: now,
          fetchDeck: (_) async => remote,
          fetchCards: (_) async {
            store.decks['d1'] = stored.copyWith(
              lastSyncedAt: 8,
              totalReviews: 42,
            );
            return const [];
          },
        );

        await downloader.download('d1');

        expect(store.decks['d1']!.totalReviews, 42);
        expect(store.decks['d1']!.lastSyncedAt, 8);
      });

      test('fetches the facts when updated_at moved', () async {
        final edited = _remoteDeck(
          updatedAt: updatedAt.add(const Duration(seconds: 1)),
        );

        await refresher(deck: edited).download('d1');

        expect(factOffsets, [0]);
        expect(downloadedUrls, hasLength(1));
        expect(store.decks['d1']!.remoteUpdatedAt, isNot(stamp));
      });

      test('fetches the facts when the snapshot version moved', () async {
        await refresher(
          deck: _remoteDeck(sourceVersion: 4, updatedAt: updatedAt),
        ).download('d1');

        expect(factOffsets, [0]);
      });

      test('fetches the facts when no updated_at was stored', () async {
        store.decks['d1'] = ready;

        await refresher().download('d1');

        expect(factOffsets, [0]);
        expect(store.decks['d1']!.remoteUpdatedAt, stamp);
      });

      test('fetches the facts of a fresh download', () async {
        await refresher().download('d1', fresh: true);

        expect(factOffsets, [0]);
      });

      test('a download missing media stores no updated_at', () async {
        store.decks['d1'] = ready;

        await build(
          fetchDeck: (_) async => remote,
          pages: [
            [
              _fact('f1', entries: const [FactEntry(audio: 'boom')]),
            ],
          ],
          downloadMedia: (_, _) async => throw Exception('network'),
        ).download('d1');

        expect(store.decks['d1']!.remoteUpdatedAt, '');
      });

      test('facts the id list cannot confirm store no updated_at', () async {
        store.decks['d1'] = ready;

        await build(
          fetchDeck: (_) async => remote,
          pages: [
            [_fact('f1')],
          ],
        ).download('d1');

        expect(store.decks['d1']!.remoteUpdatedAt, '');
      });

      test(
        'a fact missing after the second fetch stores no updated_at',
        () async {
          store.decks['d1'] = ready;

          await build(
            fetchDeck: (_) async => remote,
            fetchFactsPage: (_, _, _) async =>
                OfflineFactsPage(facts: [_fact('a')], hasMore: false),
            factIds: ['a', 'b'],
          ).download('d1');

          expect(store.decks['d1']!.remoteUpdatedAt, '');
        },
      );

      test('a deck without updated_at is always fetched again', () async {
        await refresher(deck: _deck).download('d1');
        expect(store.decks['d1']!.remoteUpdatedAt, '');
        factOffsets.clear();

        await refresher(deck: _deck).download('d1');

        expect(factOffsets, [0]);
      });
    });
  });

  test('first seed inserts all cards', () async {
    await build(remoteCards: [_card('c1'), _card('c2')]).download('d1');

    expect(store.cards.keys, unorderedEquals(['c1', 'c2']));
  });

  test(
    're-download refreshes clean cards and server counters, adds new cards',
    () async {
      store.decks['d1'] = const OfflineDeck(
        id: 'd1',
        name: 'Old',
        fields: [],
        totalReviews: 50,
        totalReviewsToday: 5,
        downloadedAt: 10,
        lastSyncedAt: 20,
        tags: [Tag(id: 't1', name: 'N5', description: '')],
      );
      store.cards['c1'] = _card(
        'c1',
        lastReview: 77,
        dueDate: 88,
      ).copyWith(hidden: true);
      store.cards['local'] = _card('local', lastReview: 5);
      store.ops.add(
        const StudySyncOperation(
          operationId: 'op',
          sequence: 1,
          deckId: 'd2',
          cardId: 'c1',
          type: StudySyncType.hide,
          createdAt: 1,
        ),
      );
      const server = OfflineCard(
        deckId: 'd1',
        id: 'c1',
        factId: 'f2',
        template: [
          [1],
          [0],
        ],
        lastReview: 1,
        dueDate: 2,
        createdAt: 3,
      );

      await build(remoteCards: [server, _card('c2')]).download('d1');

      expect(store.cards['c1']!.toJson(), server.toJson());
      // A clean card the server no longer lists was deleted there.
      expect(store.cards.keys, unorderedEquals(['c1', 'c2']));
      final deck = store.decks['d1']!;
      expect(deck.name, 'Deck');
      expect(deck.downloadedAt, 10);
      // Server counters fetched at the start of the download replace the
      // local ones; queued reviews are added on top when stats are computed.
      expect(deck.lastSyncedAt, 1000);
      expect(deck.totalReviews, 9);
      expect(deck.totalReviewsToday, 2);
      expect(deck.tags, isEmpty);
    },
  );

  test('keeps a card an upload confirmed while the list was loading', () async {
    store.cards['c1'] = _card(
      'c1',
      lastReview: 40,
      dueDate: 100,
    ).copyWith(dirty: true);
    store.cards['c2'] = _card('c2', lastReview: 1, dueDate: 2);

    await build(
      fetchCards: (_) async {
        // The flush confirms c1 after the server built this listing.
        store.cards['c1'] = _card('c1', lastReview: 50, dueDate: 110);
        return [
          _card('c1', lastReview: 1, dueDate: 2),
          _card('c2', lastReview: 7, dueDate: 9),
        ];
      },
    ).download('d1');

    expect(store.cards['c1']!.lastReview, 50);
    expect(store.cards['c1']!.dirty, isFalse);
    expect(store.cards['c2']!.lastReview, 7);
  });

  test(
    'caches the fact tags of all pages, deduped and ordered by id',
    () async {
      store.decks['d1'] = const OfflineDeck(
        id: 'd1',
        name: 'Old',
        fields: [],
        tags: [Tag(id: 'old', name: 'gone', description: '')],
      );
      Tag tag(String id, String name) =>
          Tag(id: id, name: name, description: '');
      final pages = [
        OfflineFactsPage(
          facts: List.generate(200, (i) => _fact('a$i')),
          hasMore: true,
          tags: [tag('t2', 'b'), tag('t1', 'c')],
        ),
        OfflineFactsPage(
          facts: [_fact('b0')],
          hasMore: false,
          tags: [tag('t2', 'b'), tag('t0', 'a')],
        ),
      ];
      final downloader = OfflinePackageDownloader(
        store: store,
        mediaRootDir: tmp.path,
        fetchDeck: (_) async => _deck,
        fetchFactsPage: (_, _, offset) async => pages[offset ~/ 200],
        fetchCards: (_) async => [],
        nowSec: () => 1000,
      );

      expect(await downloader.download('d1'), isTrue);

      final tags = store.decks['d1']!.tags;
      expect([for (final t in tags) t.id], ['t0', 't1', 't2']);
      expect(tags.first.name, 'a');
    },
  );

  test('keeps deck counters written during the download', () async {
    const stored = OfflineDeck(id: 'd1', name: 'Old', fields: []);
    store.decks['d1'] = stored.copyWith(downloadedAt: 10);
    final downloader = OfflinePackageDownloader(
      store: store,
      mediaRootDir: tmp.path,
      fetchDeck: (_) async => _deck,
      fetchFactsPage: (_, _, _) async =>
          const OfflineFactsPage(facts: [], hasMore: false),
      fetchCards: (_) async {
        store.decks['d1'] = stored.copyWith(
          downloadedAt: 10,
          totalReviews: 70,
          totalReviewsToday: 7,
          lastSyncedAt: 30,
        );
        return [];
      },
      nowSec: () => 1000,
    );

    await downloader.download('d1');

    final deck = store.decks['d1']!;
    expect(deck.name, 'Deck');
    expect(deck.sourceVersion, 3);
    expect(deck.downloadedAt, 10);
    expect([deck.totalReviews, deck.totalReviewsToday], [70, 7]);
    expect(deck.lastSyncedAt, 30);
  });

  test(
    'a queued hide takes the server schedule of a refused postpone',
    () async {
      store.decks['d1'] = const OfflineDeck(
        id: 'd1',
        name: 'Deck',
        fields: [],
        downloadedAt: 1,
      );
      store.cards['c1'] = _card(
        'c1',
        lastReview: 50,
        dueDate: 80,
      ).copyWith(hidden: true, dirty: true);
      store.ops.add(
        const StudySyncOperation(
          operationId: 'h',
          sequence: 1,
          deckId: 'd1',
          cardId: 'c1',
          type: StudySyncType.hide,
          createdAt: 1,
          hidden: true,
        ),
      );

      expect(
        await build(
          remoteCards: [_card('c1', lastReview: 10, dueDate: 20)],
        ).downloadCards('d1'),
        isTrue,
      );
      expect(store.cards['c1']!.lastReview, 10);
      expect(store.cards['c1']!.dueDate, 20);
      expect(store.cards['c1']!.hidden, isTrue);
      expect(store.cards['c1']!.dirty, isTrue);

      store.ops.add(
        const StudySyncOperation(
          operationId: 'r',
          sequence: 2,
          deckId: 'd1',
          cardId: 'c1',
          type: StudySyncType.review,
          createdAt: 2,
          interval: 60,
          lastReview: 50,
        ),
      );
      store.cards['c1'] = store.cards['c1']!.copyWith(
        lastReview: 50,
        dueDate: 80,
      );
      expect(
        await build(
          remoteCards: [_card('c1', lastReview: 10, dueDate: 20)],
        ).downloadCards('d1'),
        isTrue,
      );
      expect(store.cards['c1']!.lastReview, 50);
      expect(store.cards['c1']!.dueDate, 80);
    },
  );

  test('a queued hide keeps a review confirmed during listing', () async {
    store.decks['d1'] = const OfflineDeck(
      id: 'd1',
      name: 'Deck',
      fields: [],
      downloadedAt: 1,
    );
    store.cards['c1'] = _card('c1', lastReview: 10, dueDate: 20);
    final listed = Completer<List<OfflineCard>>();
    final cards = build(fetchCards: (_) => listed.future).downloadCards('d1');
    await pumpEventQueue();
    store.cards['c1'] = _card(
      'c1',
      lastReview: 50,
      dueDate: 110,
    ).copyWith(hidden: true, dirty: true);
    store.ops.add(
      const StudySyncOperation(
        operationId: 'h',
        sequence: 1,
        deckId: 'd1',
        cardId: 'c1',
        type: StudySyncType.hide,
        createdAt: 1,
        hidden: true,
      ),
    );
    listed.complete([_card('c1', lastReview: 10, dueDate: 20)]);

    expect(await cards, isTrue);
    expect(store.cards['c1']!.lastReview, 50);
    expect(store.cards['c1']!.dueDate, 110);
    expect(store.cards['c1']!.hidden, isTrue);
  });

  test('a queued hide keeps a review uploaded during listing', () async {
    store.decks['d1'] = const OfflineDeck(
      id: 'd1',
      name: 'Deck',
      fields: [],
      downloadedAt: 1,
    );
    store.cards['c1'] = _card(
      'c1',
      lastReview: 50,
      dueDate: 110,
    ).copyWith(hidden: true, dirty: true);
    const review = StudySyncOperation(
      operationId: 'r',
      sequence: 1,
      deckId: 'd1',
      cardId: 'c1',
      type: StudySyncType.review,
      createdAt: 1,
      interval: 60,
      lastReview: 50,
    );
    store.ops
      ..add(review)
      ..add(
        const StudySyncOperation(
          operationId: 'h',
          sequence: 2,
          deckId: 'd1',
          cardId: 'c1',
          type: StudySyncType.hide,
          createdAt: 2,
          hidden: true,
        ),
      );
    final listed = Completer<List<OfflineCard>>();
    final cards = build(
      fetchCards: (_) => listed.future,
    ).downloadCards('d1', overwrite: false);
    await pumpEventQueue();
    store.ops.remove(review);
    listed.complete([_card('c1', lastReview: 10, dueDate: 20)]);

    expect(await cards, isTrue);
    expect(store.cards['c1']!.lastReview, 50);
    expect(store.cards['c1']!.dueDate, 110);
  });

  test(
    'a queued hide does not restore a card deleted during listing',
    () async {
      store.decks['d1'] = const OfflineDeck(
        id: 'd1',
        name: 'Deck',
        fields: [],
        downloadedAt: 1,
      );
      store.cards['c1'] = _card('c1').copyWith(hidden: true, dirty: true);
      store.ops.add(
        const StudySyncOperation(
          operationId: 'h',
          sequence: 1,
          deckId: 'd1',
          cardId: 'c1',
          type: StudySyncType.hide,
          createdAt: 1,
          hidden: true,
        ),
      );
      final listed = Completer<List<OfflineCard>>();
      final cards = build(
        fetchCards: (_) => listed.future,
      ).downloadCards('d1', overwrite: false);
      await pumpEventQueue();
      store.cards.remove('c1');
      listed.complete([_card('c1')]);

      expect(await cards, isTrue);
      expect(store.cards['c1'], isNull);
    },
  );

  test('a queued hide keeps a template updated during listing', () async {
    store.decks['d1'] = const OfflineDeck(
      id: 'd1',
      name: 'Deck',
      fields: [],
      downloadedAt: 1,
    );
    store.cards['c1'] = _card('c1', lastReview: 10, dueDate: 20);
    final listed = Completer<List<OfflineCard>>();
    final cards = build(fetchCards: (_) => listed.future).downloadCards('d1');
    await pumpEventQueue();
    store.cards['c1'] = OfflineCard(
      deckId: 'd1',
      id: 'c1',
      factId: 'f1',
      template: const [
        [1],
        [0],
      ],
      lastReview: 10,
      dueDate: 20,
      hidden: true,
      dirty: true,
    );
    store.ops.add(
      const StudySyncOperation(
        operationId: 'h',
        sequence: 1,
        deckId: 'd1',
        cardId: 'c1',
        type: StudySyncType.hide,
        createdAt: 1,
        hidden: true,
      ),
    );
    listed.complete([_card('c1', lastReview: 10, dueDate: 20)]);

    expect(await cards, isTrue);
    expect(store.cards['c1']!.template, [
      [1],
      [0],
    ]);
    expect(store.cards['c1']!.hidden, isTrue);
  });

  test('a queued hide takes over a template changed on the server', () async {
    store.decks['d1'] = const OfflineDeck(
      id: 'd1',
      name: 'Deck',
      fields: [],
      downloadedAt: 1,
    );
    store.cards['c1'] = _card(
      'c1',
      lastReview: 10,
      dueDate: 20,
    ).copyWith(hidden: true, dirty: true);
    store.ops.add(
      const StudySyncOperation(
        operationId: 'h',
        sequence: 1,
        deckId: 'd1',
        cardId: 'c1',
        type: StudySyncType.hide,
        createdAt: 1,
        hidden: true,
      ),
    );
    const listed = OfflineCard(
      deckId: 'd1',
      id: 'c1',
      factId: 'f1',
      template: [
        [0],
        [1, 2],
      ],
      lastReview: 10,
      dueDate: 20,
    );

    expect(
      await build(remoteCards: const [listed]).downloadCards('d1'),
      isTrue,
    );
    expect(store.cards['c1']!.template, listed.template);
    expect(store.cards['c1']!.hidden, isTrue);
    expect(store.cards['c1']!.dirty, isTrue);
  });

  test('a hide right before the cards are saved stays hidden', () async {
    store.decks['d1'] = const OfflineDeck(
      id: 'd1',
      name: 'Deck',
      fields: [],
      downloadedAt: 1,
    );
    store.cards['c1'] = _card('c1', lastReview: 10, dueDate: 20);
    store.beforeChangeCards = () {
      store.cards['c1'] = store.cards['c1']!.copyWith(
        hidden: true,
        dirty: true,
      );
      store.ops.add(
        const StudySyncOperation(
          operationId: 'h',
          sequence: 1,
          deckId: 'd1',
          cardId: 'c1',
          type: StudySyncType.hide,
          createdAt: 1,
          hidden: true,
        ),
      );
    };

    expect(
      await build(
        remoteCards: [_card('c1', lastReview: 10, dueDate: 20)],
      ).downloadCards('d1'),
      isTrue,
    );
    expect(store.cards['c1']!.hidden, isTrue);
    expect(store.cards['c1']!.dirty, isTrue);
  });

  test('a hide during commit keeps a card the server dropped', () async {
    store.decks['d1'] = const OfflineDeck(
      id: 'd1',
      name: 'Deck',
      fields: [],
      downloadedAt: 1,
    );
    store.cards['c1'] = _card('c1', lastReview: 10, dueDate: 20);
    store.beforeChangeCards = () {
      store.cards['c1'] = store.cards['c1']!.copyWith(
        hidden: true,
        dirty: true,
      );
      store.ops.add(
        const StudySyncOperation(
          operationId: 'h',
          sequence: 1,
          deckId: 'd1',
          cardId: 'c1',
          type: StudySyncType.hide,
          createdAt: 1,
          hidden: true,
        ),
      );
    };

    expect(await build(remoteCards: []).downloadCards('d1'), isTrue);
    expect(store.cards['c1']?.hidden, isTrue);
    expect(store.cards['c1']?.dirty, isTrue);
  });

  test('commit does not delete a card already removed meanwhile', () async {
    store.decks['d1'] = const OfflineDeck(
      id: 'd1',
      name: 'Deck',
      fields: [],
      downloadedAt: 1,
    );
    store.cards['c1'] = _card('c1');
    store.beforeChangeCards = () => store.cards.remove('c1');

    expect(await build(remoteCards: []).downloadCards('d1'), isTrue);
    expect(store.cards.containsKey('c1'), isFalse);
  });

  test('a queued op during commit keeps a card the server dropped', () async {
    store.decks['d1'] = const OfflineDeck(
      id: 'd1',
      name: 'Deck',
      fields: [],
      downloadedAt: 1,
    );
    store.cards['c1'] = _card('c1');
    store.beforeChangeCards = () {
      store.ops.add(
        const StudySyncOperation(
          operationId: 'h',
          sequence: 1,
          deckId: 'd1',
          cardId: 'c1',
          type: StudySyncType.hide,
          createdAt: 1,
          hidden: true,
        ),
      );
    };

    expect(await build(remoteCards: []).downloadCards('d1'), isTrue);
    expect(store.cards.containsKey('c1'), isTrue);
  });

  test('a hide right before the delete keeps the dropped card', () async {
    store.decks['d1'] = const OfflineDeck(
      id: 'd1',
      name: 'Deck',
      fields: [],
      downloadedAt: 1,
    );
    store.cards['c1'] = _card('c1');
    store.beforeChangeCards = () {
      store.cards['c1'] = store.cards['c1']!.copyWith(
        hidden: true,
        dirty: true,
      );
      store.ops.add(
        const StudySyncOperation(
          operationId: 'h',
          sequence: 1,
          deckId: 'd1',
          cardId: 'c1',
          type: StudySyncType.hide,
          createdAt: 1,
          hidden: true,
        ),
      );
    };

    expect(await build(remoteCards: []).downloadCards('d1'), isTrue);
    expect(store.cards['c1']?.hidden, isTrue);
    expect(store.ops, isNotEmpty);
  });

  test('re-download keeps dirty cards and cards with queued ops', () async {
    store.cards['dirty'] = _card('dirty', lastReview: 77).copyWith(dirty: true);
    store.cards['queued'] = _card('queued', lastReview: 66);
    store.ops.add(
      const StudySyncOperation(
        operationId: 'op',
        sequence: 1,
        deckId: 'd1',
        cardId: 'queued',
        type: StudySyncType.review,
        createdAt: 1,
        status: StudySyncStatus.failed,
      ),
    );

    await build(
      remoteCards: [
        _card('dirty', lastReview: 1),
        _card('queued', lastReview: 2),
      ],
    ).download('d1');

    expect(store.cards['dirty']!.lastReview, 77);
    expect(store.cards['dirty']!.dirty, isTrue);
    expect(store.cards['queued']!.lastReview, 66);
  });

  test(
    're-download drops facts and clean cards deleted on the server',
    () async {
      store.facts['kept'] = _fact('kept');
      store.facts['gone'] = _fact('gone');
      store.cards['c1'] = _card('c1');
      store.cards['gone'] = _card('gone');
      store.cards['dirty'] = _card('dirty').copyWith(dirty: true);
      store.cards['queued'] = _card('queued');
      store.ops.add(
        const StudySyncOperation(
          operationId: 'op',
          sequence: 1,
          deckId: 'd1',
          cardId: 'queued',
          type: StudySyncType.review,
          createdAt: 1,
        ),
      );

      final ok = await build(
        pages: [
          [_fact('kept'), _fact('new')],
        ],
        factIds: ['kept', 'new'],
        remoteCards: [_card('c1')],
      ).download('d1');

      expect(ok, isTrue);
      expect(store.facts.keys, unorderedEquals(['kept', 'new']));
      expect(store.cards.keys, unorderedEquals(['c1', 'dirty', 'queued']));
    },
  );

  group('refreshing a study-ready deck', () {
    OfflineFact fact(String id, String text) =>
        _fact(id, entries: [FactEntry(text: text)]);
    Map<String, String> texts() => {
      for (final f in store.facts.values) f.id: f.entries.single.text,
    };

    setUp(() {
      store.decks['d1'] = const OfflineDeck(
        id: 'd1',
        name: 'Old',
        fields: ['Old'],
        downloadedAt: 1,
      );
      for (final id in ['f1', 'gone']) {
        store.facts[id] = fact(id, 'old');
      }
      store.cards['c1'] = _card('c1', dueDate: 5);
    });

    void expectOldCopy() {
      expect(texts(), {'f1': 'old', 'gone': 'old'});
      expect(store.decks['d1']!.fields, ['Old']);
      expect(store.cards['c1']!.dueDate, 5);
    }

    OfflinePackageDownloader refresher({
      bool Function()? pageFails,
      bool cardsFail = false,
      List<int>? offsets,
      ValueListenable<bool>? foreground,
    }) => build(
      fetchFactsPage: (_, _, offset) async {
        offsets?.add(offset);
        if (offset == 0) {
          return OfflineFactsPage(facts: [fact('f1', 'new')], hasMore: true);
        }
        if (pageFails?.call() ?? false) throw StateError('page failed');
        return OfflineFactsPage(facts: [fact('f2', 'new')], hasMore: false);
      },
      factIds: ['f1', 'f2'],
      cardsError: cardsFail ? StateError('cards failed') : null,
      remoteCards: [_card('c1', dueDate: 9)],
      foreground: foreground,
    );

    test('replaces the old copy once everything is fetched', () async {
      expect(await refresher().download('d1', fresh: true), isTrue);

      expect(texts(), {'f1': 'new', 'f2': 'new'});
      expect(store.decks['d1']!.fields, ['Front', 'Back']);
      expect(store.cards['c1']!.dueDate, 9);
      expect(store.staged, isEmpty);
    });

    test('a failure on a later page keeps the old copy', () async {
      final downloader = refresher(pageFails: () => true);

      expect(await downloader.download('d1', fresh: true), isFalse);

      expectOldCopy();
      expect(store.staged, isEmpty);
    });

    test('a failure on the cards keeps the old copy', () async {
      final downloader = refresher(cardsFail: true);

      expect(await downloader.download('d1', fresh: true), isFalse);

      expectOldCopy();
      expect(store.staged, isEmpty);
    });

    test('drops the media of a fact deleted during the refresh', () async {
      final downloader = build(
        pages: [
          [
            fact('f1', 'new'),
            _fact('f2', entries: const [FactEntry(audio: 'aud')]),
          ],
        ],
        factIds: ['f1'],
      );

      expect(await downloader.download('d1', fresh: true), isTrue);

      expect(downloadedUrls, ['/api/media/aud']);
      expect(texts(), {'f1': 'new'});
      expect(store.media, isEmpty);
    });

    test('a paused refresh keeps the old copy and resumes', () async {
      final foreground = ValueNotifier(true);
      final offsets = <int>[];
      var paused = false;
      final downloader = refresher(
        offsets: offsets,
        foreground: foreground,
        pageFails: () {
          if (paused) return false;
          paused = true;
          foreground.value = false;
          return true;
        },
      );

      expect(await downloader.download('d1', fresh: true), isFalse);
      expectOldCopy();
      expect(store.staged.keys, ['f1']);

      foreground.value = true;
      for (var i = 0; i < 50; i++) {
        await Future<void>.delayed(Duration.zero);
      }

      expect(offsets, [0, 1, 1]);
      expect(texts(), {'f1': 'new', 'f2': 'new'});
      expect(store.decks['d1']!.fields, ['Front', 'Back']);
      expect(store.staged, isEmpty);
    });
  });

  test('keeps a fact the paging skipped but the id list has', () async {
    store.facts['skipped'] = _fact('skipped');

    final ok = await build(
      fetchFactsPage: (_, _, offset) async {
        factOffsets.add(offset);
        return OfflineFactsPage(facts: [_fact('a')], hasMore: false);
      },
      factIds: ['a', 'skipped'],
    ).download('d1');

    expect(ok, isTrue);
    expect(factOffsets, [0, 0]);
    expect(store.facts.keys, unorderedEquals(['skipped', 'a']));
  });

  test('fetches the pages again when a fact id was not received', () async {
    var listings = 0;
    final ok = await build(
      fetchFactsPage: (_, _, offset) async {
        listings++;
        return OfflineFactsPage(
          facts: [_fact('a'), if (listings > 1) _fact('b')],
          hasMore: false,
        );
      },
      factIds: ['a', 'b'],
    ).download('d1');

    expect(ok, isTrue);
    expect(listings, 2);
    expect(store.facts.keys, unorderedEquals(['a', 'b']));
  });

  for (final (step, breakStore) in [
    ('read', (_FakeStore s) => s.failGetCheckpoint = true),
    ('saved', (_FakeStore s) => s.failPutCheckpoint = true),
  ]) {
    test('a checkpoint that cannot be $step fails the download', () async {
      breakStore(store);
      final downloader = build();

      expect(await downloader.download('d1'), isFalse);
      expect(downloader.failedOf('d1').value, isTrue);
      expect(store.decks, isEmpty);
    });
  }

  test('a checkpoint that cannot be deleted does not fail it', () async {
    store.failDeleteCheckpoint = true;

    expect(await build().download('d1'), isTrue);
    expect(store.decks['d1']!.isReady, isTrue);
  });

  test('drops facts by the id list read after the second fetch', () async {
    var listings = 0;
    var idReads = 0;
    final ok = await OfflinePackageDownloader(
      store: store,
      mediaRootDir: tmp.path,
      fetchDeck: (_) async => _deck,
      // 'c' is added between the first id read and the second fetch.
      fetchFactsPage: (_, _, _) async => OfflineFactsPage(
        facts: [
          _fact('a'),
          if (++listings > 1) ...[_fact('b'), _fact('c')],
        ],
        hasMore: false,
      ),
      fetchFactIds: (_) async => ++idReads < 3 ? ['a', 'b'] : ['a', 'b', 'c'],
      fetchCards: (_) async => [],
      fetchMediaVersions: (_, _) async => const {},
      nowSec: () => 1,
    ).download('d1');

    expect(ok, isTrue);
    expect(listings, 2);
    expect(store.facts.keys, unorderedEquals(['a', 'b', 'c']));
  });

  test('keeps stored facts when the fact id list cannot be read', () async {
    store.facts['old'] = _fact('old');

    expect(await build(factIdsError: StateError('x')).download('d1'), isTrue);

    expect(store.facts.keys, ['old']);
  });

  test(
    'downloads audio and image, skips video, json and cached media',
    () async {
      final cachedPath = '${tmp.path}/old/cached';
      File(cachedPath).createSync(recursive: true);
      store.media['cached'] = cachedPath;
      final ok = await build(
        pages: [
          [
            _fact(
              'f1',
              entries: const [
                FactEntry(text: 'a', audio: 'aud', video: 'vid', json: 'js'),
                FactEntry(image: 'img'),
                FactEntry(audio: 'cached'),
                FactEntry(audio: 'aud'),
              ],
            ),
          ],
        ],
      ).download('d1');

      expect(ok, isTrue);
      expect(downloadedUrls, ['/api/media/aud', '/api/media/img']);
      final audPath = '${tmp.path}/d1/aud';
      expect(store.media['aud'], audPath);
      expect(store.media['img'], '${tmp.path}/d1/img');
      expect(store.media['cached'], cachedPath);
      expect(File(audPath).existsSync(), isTrue);
      expect(File('$audPath.part').existsSync(), isFalse);
    },
  );

  test('imported deck downloads listed media at the pinned version', () async {
    final page = parseOfflineFactsPage('d1', {
      'facts': [
        {
          'id': 'f1',
          'entries': [
            {'audio': 'aud', 'image': 'ovl'},
          ],
          'media_versions': {'aud': 4},
        },
      ],
    }, limit: 200);

    await build(pages: [page.facts]).download('d1');

    expect(downloadedUrls, ['/api/media/aud?v=4', '/api/media/ovl']);
    expect(versionLookups, isEmpty);
    expect(store.media['aud?v=4'], '${tmp.path}/d1/aud_v=4');
    expect(store.media['ovl'], '${tmp.path}/d1/ovl');
    expect(store.facts['f1']!.mediaVersions, {'aud': 4});
  });

  group('imported deck media versions', () {
    FetchMediaVersionsFn lookup(Map<String, Map<String, int>?> byFact) =>
        (deckId, factId) async {
          expect(deckId, 'd1');
          versionLookups.add(factId);
          return byFact[factId];
        };

    test('looks up only facts with media and pins their downloads', () async {
      final ok = await build(
        pages: [
          [
            _fact(
              'f1',
              entries: const [FactEntry(audio: 'aud', video: 'vid')],
            ),
            _fact('f2', entries: const [FactEntry(text: 'no media')]),
            _fact('f3', entries: const [FactEntry(image: 'ovl')]),
          ],
        ],
        fetchMediaVersions: lookup({
          'f1': {'aud': 4, 'vid': 2},
          'f3': {},
        }),
      ).download('d1');

      expect(ok, isTrue);
      expect(versionLookups, unorderedEquals(['f1', 'f3']));
      expect(downloadedUrls, ['/api/media/aud?v=4', '/api/media/ovl']);
      expect(store.facts['f1']!.mediaVersions, {'aud': 4, 'vid': 2});
      expect(store.facts['f2']!.mediaVersions, isNull);
      expect(store.facts['f3']!.mediaVersions, isEmpty);
    });

    test('runs at most four lookups at a time', () async {
      var active = 0;
      var peak = 0;
      await build(
        pages: [
          [
            for (var i = 0; i < 10; i++)
              _fact('f$i', entries: [FactEntry(audio: 'a$i')]),
          ],
        ],
        fetchMediaVersions: (_, factId) async {
          versionLookups.add(factId);
          peak = ++active > peak ? active : peak;
          await Future<void>.delayed(Duration.zero);
          active--;
          return {};
        },
      ).download('d1');

      expect(versionLookups, hasLength(10));
      expect(peak, OfflinePackageDownloader.versionLookupConcurrency);
    });

    test('reuses stored versions of the same snapshot and media', () async {
      store.decks['d1'] = const OfflineDeck(
        id: 'd1',
        name: 'Deck',
        fields: [],
        sourceDeckId: 'src',
        sourceVersion: 3,
      );
      store.facts['f1'] = _fact(
        'f1',
        entries: const [FactEntry(audio: 'aud')],
      ).withMediaVersions({'aud': 4});
      store.facts['f2'] = _fact(
        'f2',
        entries: const [FactEntry(audio: 'old')],
      ).withMediaVersions({'old': 1});
      store.facts['f3'] = _fact('f3', entries: const [FactEntry(audio: 'a3')]);

      await build(
        pages: [
          [
            _fact('f1', entries: const [FactEntry(audio: 'aud')]),
            _fact('f2', entries: const [FactEntry(audio: 'new')]),
            _fact('f3', entries: const [FactEntry(audio: 'a3')]),
          ],
        ],
        fetchMediaVersions: lookup({
          'f2': {'new': 2},
          'f3': {'a3': 3},
        }),
      ).download('d1');

      expect(versionLookups, unorderedEquals(['f2', 'f3']));
      expect(store.facts['f1']!.mediaVersions, {'aud': 4});
      expect(downloadedUrls, [
        '/api/media/aud?v=4',
        '/api/media/new?v=2',
        '/api/media/a3?v=3',
      ]);
    });

    test('a new snapshot re-resolves and re-downloads pinned media', () async {
      store.decks['d1'] = const OfflineDeck(
        id: 'd1',
        name: 'Deck',
        fields: [],
        sourceDeckId: 'src',
        sourceVersion: 2,
      );
      store.facts['f1'] = _fact(
        'f1',
        entries: const [FactEntry(audio: 'aud')],
      ).withMediaVersions({'aud': 4});
      final oldPath = '${tmp.path}/d1/aud_v=4';
      File(oldPath).createSync(recursive: true);
      store.media['aud?v=4'] = oldPath;

      await build(
        pages: [
          [
            _fact('f1', entries: const [FactEntry(audio: 'aud')]),
          ],
        ],
        fetchMediaVersions: lookup({
          'f1': {'aud': 5},
        }),
      ).download('d1');

      expect(versionLookups, ['f1']);
      expect(downloadedUrls, ['/api/media/aud?v=5']);
      expect(store.media['aud?v=5'], '${tmp.path}/d1/aud_v=5');
    });

    test(
      'a failed lookup keeps the download and leaves media unpinned',
      () async {
        final ok = await build(
          pages: [
            [
              _fact('f1', entries: const [FactEntry(audio: 'a1')]),
              _fact('f2', entries: const [FactEntry(audio: 'a2')]),
            ],
          ],
          fetchMediaVersions: (_, factId) async {
            if (factId == 'f1') throw Exception('network');
            return null;
          },
        ).download('d1');

        expect(ok, isTrue);
        expect(store.decks['d1']!.isReady, isTrue);
        expect(downloadedUrls, ['/api/media/a1', '/api/media/a2']);
        expect(store.facts['f1']!.mediaVersions, isNull);
        expect(store.facts['f2']!.mediaVersions, isNull);
      },
    );

    test(
      'lookups cut off by leaving the app pause and retry the page',
      () async {
        final foreground = ValueNotifier(true);
        var cutOff = false;
        final pageFetches = <int>[];
        final downloader = build(
          foreground: foreground,
          fetchFactsPage: (_, _, offset) async {
            pageFetches.add(offset);
            return OfflineFactsPage(
              facts: [
                for (var i = 0; i < 10; i++)
                  _fact('f$i', entries: [FactEntry(audio: 'a$i')]),
              ],
              hasMore: false,
            );
          },
          fetchMediaVersions: (_, factId) async {
            versionLookups.add(factId);
            if (factId == 'f2' && !cutOff) {
              cutOff = true;
              foreground.value = false;
              throw StateError('connection lost');
            }
            return {'a${factId.substring(1)}': 7};
          },
        );

        expect(await downloader.download('d1'), isFalse);
        expect(downloader.failedOf('d1').value, isFalse);
        expect(store.facts, isEmpty);
        expect(downloadedUrls, isEmpty);

        foreground.value = true;
        // Media files are written to disk, which takes real time.
        for (var i = 0; i < 200 && store.decks['d1']?.isReady != true; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }

        expect(store.decks['d1']?.isReady, isTrue);
        expect(pageFetches, [0, 0]);
        expect(versionLookups.where((id) => id == 'f2'), hasLength(2));
        for (var i = 0; i < 10; i++) {
          expect(store.facts['f$i']!.mediaVersions, {'a$i': 7});
        }
        expect(downloadedUrls, hasLength(10));
        expect(downloadedUrls, everyElement(endsWith('?v=7')));
      },
    );

    test('leaving the app starts no new lookup', () async {
      final foreground = ValueNotifier(true);
      final gate = Completer<void>();
      const total = OfflinePackageDownloader.versionLookupConcurrency + 3;
      final downloader = build(
        foreground: foreground,
        pages: [
          [
            for (var i = 0; i < total; i++)
              _fact('f$i', entries: [FactEntry(audio: 'a$i')]),
          ],
        ],
        fetchMediaVersions: (_, factId) async {
          versionLookups.add(factId);
          await gate.future;
          return {'a${factId.substring(1)}': 7};
        },
      );

      final run = downloader.download('d1');
      await Future<void>.delayed(Duration.zero);
      foreground.value = false;
      gate.complete();

      expect(await run, isFalse);
      expect(
        versionLookups,
        hasLength(OfflinePackageDownloader.versionLookupConcurrency),
      );
      expect(store.facts, isEmpty);
      expect(downloader.failedOf('d1').value, isFalse);
    });

    test(
      'a lookup read as missing after leaving the app retries the page',
      () async {
        final foreground = ValueNotifier(true);
        var cutOff = false;
        final downloader = build(
          foreground: foreground,
          fetchFactsPage: (_, _, offset) async {
            factOffsets.add(offset);
            return OfflineFactsPage(
              facts: [
                _fact('f1', entries: const [FactEntry(audio: 'a1')]),
                _fact('f2', entries: const [FactEntry(audio: 'a2')]),
              ],
              hasMore: false,
            );
          },
          fetchMediaVersions: (_, factId) async {
            versionLookups.add(factId);
            if (factId == 'f2' && !cutOff) {
              // The real lookup returns null instead of throwing.
              cutOff = true;
              foreground.value = false;
              return null;
            }
            return {'a${factId.substring(1)}': 7};
          },
        );

        expect(await downloader.download('d1'), isFalse);
        expect(downloader.failedOf('d1').value, isFalse);
        expect(store.facts, isEmpty);

        foreground.value = true;
        for (var i = 0; i < 200 && store.decks['d1']?.isReady != true; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }

        expect(store.decks['d1']?.isReady, isTrue);
        expect(factOffsets, [0, 0]);
        expect(store.facts['f2']!.mediaVersions, {'a2': 7});
        expect(
          downloadedUrls,
          unorderedEquals(['/api/media/a1?v=7', '/api/media/a2?v=7']),
        );
      },
    );

    test('resuming looks up the versions a saved fact is missing', () async {
      final foreground = ValueNotifier(true);
      var lookups = 0;
      var mediaCalls = 0;
      final downloader = build(
        foreground: foreground,
        pages: [
          [
            _fact('f1', entries: const [FactEntry(audio: 'a1')]),
          ],
        ],
        factIds: ['f1'],
        fetchMediaVersions: (_, factId) async {
          versionLookups.add(factId);
          // The first lookup fails in front, so the fact is saved unpinned.
          return ++lookups == 1 ? null : {'a1': 7};
        },
        downloadMedia: (url, path) async {
          if (++mediaCalls == 1) {
            foreground.value = false;
            throw StateError('reset');
          }
          return writeMedia(url, path);
        },
      );

      expect(await downloader.download('d1'), isFalse);
      expect(store.facts['f1']!.mediaVersions, isNull);

      foreground.value = true;
      for (var i = 0; i < 200 && store.decks['d1']?.isReady != true; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      expect(store.decks['d1']?.isReady, isTrue);
      expect(factOffsets, [0]);
      expect(versionLookups, ['f1', 'f1']);
      expect(store.facts['f1']!.mediaVersions, {'a1': 7});
      expect(downloadedUrls, ['/api/media/a1?v=7']);
    });

    test('owned decks never look up versions', () async {
      await build(
        fetchDeck: (_) async =>
            Deck.fromJson({'id': 'd1', 'name': 'Mine', 'fields': []}),
        pages: [
          [
            _fact('f1', entries: const [FactEntry(audio: 'aud')]),
          ],
        ],
      ).download('d1');

      expect(versionLookups, isEmpty);
      expect(downloadedUrls, ['/api/media/aud']);
      expect(store.facts['f1']!.mediaVersions, isNull);
    });
  });

  test('re-downloads media whose cached file is gone', () async {
    store.media['aud'] = '${tmp.path}/gone/aud';

    await build(
      pages: [
        [
          _fact('f1', entries: const [FactEntry(audio: 'aud')]),
        ],
      ],
    ).download('d1');

    expect(downloadedUrls, ['/api/media/aud']);
    expect(store.media['aud'], '${tmp.path}/d1/aud');
  });

  test('names media files by their sniffed format', () async {
    final heads = <String, List<int>>{
      '.png': [0x89, 0x50, 0x4E, 0x47],
      '.jpg': [0xFF, 0xD8, 0xFF, 0xE0],
      '.gif': [0x47, 0x49, 0x46, 0x38],
      '.webp': [0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50],
      '.wav': [0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x41, 0x56, 0x45],
      '.mp3': [0x49, 0x44, 0x33, 4],
      '.ogg': [0x4F, 0x67, 0x67, 0x53],
      '.flac': [0x66, 0x4C, 0x61, 0x43],
      '.aac': [0xFF, 0xF1, 0x50],
      '.webm': [0x1A, 0x45, 0xDF, 0xA3],
      '.m4a': [0, 0, 0, 0x20, 0x66, 0x74, 0x79, 0x70],
      '': [0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 1, 2, 3, 4],
    };
    for (final MapEntry(key: ext, value: bytes) in heads.entries) {
      final path = '${tmp.path}/sniff$ext.bin';
      File(path).writeAsBytesSync(bytes);
      expect(await mediaFileExtension(path), ext);
    }
    // MP3 frame headers of every MPEG version and CRC setting.
    for (final second in [0xFB, 0xFA, 0xF3, 0xF2, 0xE3]) {
      final frameSync = '${tmp.path}/frame$second.bin';
      File(frameSync).writeAsBytesSync([0xFF, second, 0x90]);
      expect(await mediaFileExtension(frameSync), '.mp3', reason: '$second');
    }
    // MPEG layer II, and a lone 0xFF byte, are not MP3.
    final layer2 = '${tmp.path}/layer2.bin';
    File(layer2).writeAsBytesSync([0xFF, 0xFD, 0x90]);
    expect(await mediaFileExtension(layer2), '');
    final lone = '${tmp.path}/lone.bin';
    File(lone).writeAsBytesSync([0xFF]);
    expect(await mediaFileExtension(lone), '');
  });

  test('unreferenced media is deleted after a download', () async {
    final stale = File('${tmp.path}/stale.png')..writeAsBytesSync([1]);
    final kept = File('${tmp.path}/kept.png')..writeAsBytesSync([1]);
    final gone = File('${tmp.path}/gone.png');
    store.media['old'] = stale.path;
    store.media['aud'] = kept.path;
    store.media['missing'] = gone.path;

    await build(
      pages: [
        [
          _fact('f1', entries: const [FactEntry(audio: 'aud')]),
        ],
      ],
    ).download('d1');

    expect(store.media.keys, ['aud']);
    expect(stale.existsSync(), isFalse);
    expect(kept.existsSync(), isTrue);
  });

  test(
    'media of other decks and pinned versions survive the cleanup',
    () async {
      final other = File('${tmp.path}/other.png')..writeAsBytesSync([1]);
      store.decks['d2'] = const OfflineDeck(id: 'd2', name: 'Two', fields: []);
      store.facts['x'] = const OfflineFact(
        deckId: 'd2',
        id: 'x',
        entries: [FactEntry(image: 'shared')],
        mediaVersions: {'shared': 2},
      );
      store.media['shared?v=2'] = other.path;

      await build(pages: const [[]]).download('d1');

      expect(store.media.keys, ['shared?v=2']);
      expect(other.existsSync(), isTrue);
    },
  );

  test('media of a deck still downloading survive the cleanup', () async {
    // d2 is paused mid-download: facts and media saved, no deck row yet.
    final saved = File('${tmp.path}/saved.mp3')..writeAsBytesSync([1]);
    store.facts['x'] = const OfflineFact(
      deckId: 'd2',
      id: 'x',
      entries: [FactEntry(audio: 'pending')],
    );
    store.media['pending'] = saved.path;

    await build(pages: const [[]]).download('d1');

    expect(store.media.keys, ['pending']);
    expect(saved.existsSync(), isTrue);
  });

  test('a failing media cleanup does not fail the download', () async {
    store.failGetMediaPaths = true;

    final ok = await build(pages: const [[]]).download('d1');

    expect(ok, isTrue);
    expect(store.decks['d1']!.isReady, isTrue);
  });

  test('downloads at most sixty-four media files at a time', () async {
    var active = 0;
    var peak = 0;
    final ok = await build(
      pages: [
        [
          for (var i = 0; i < 100; i++)
            _fact('f$i', entries: [FactEntry(audio: 'a$i')]),
        ],
      ],
      downloadMedia: (url, path) async {
        peak = ++active > peak ? active : peak;
        await Future<void>.delayed(Duration.zero);
        active--;
        return writeMedia(url, path);
      },
    ).download('d1');

    expect(ok, isTrue);
    expect(downloadedUrls, hasLength(100));
    expect(store.media, hasLength(100));
    expect(OfflinePackageDownloader.mediaDownloadConcurrency, 64);
    expect(peak, OfflinePackageDownloader.mediaDownloadConcurrency);
  });

  test('media failures still return true', () async {
    final pages = [
      [
        _fact(
          'f1',
          entries: const [
            FactEntry(audio: 'empty'),
            FactEntry(image: 'null'),
            FactEntry(audio: 'boom'),
          ],
        ),
      ],
    ];
    final ok = await build(
      pages: pages,
      downloadMedia: (url, path) async {
        if (url.endsWith('boom')) throw Exception('network');
        return url.endsWith('empty') ? '' : null;
      },
    ).download('d1');

    expect(ok, isTrue);
    expect(store.media, isEmpty);
    expect(store.decks['d1']!.isReady, isTrue);
  });

  test('store media lookup failure does not fail download', () async {
    store.failGetMediaPath = true;
    final ok = await build(
      pages: [
        [
          _fact('f1', entries: const [FactEntry(audio: 'aud')]),
        ],
      ],
    ).download('d1');

    expect(ok, isTrue);
  });

  test('deck failure returns false and does not mark ready', () async {
    final ok = await build(
      fetchDeck: (_) => throw StateError('x'),
    ).download('d1');

    expect(ok, isFalse);
    expect(store.decks, isEmpty);
  });

  test('facts failure returns false and does not mark ready', () async {
    final ok = await build(factsError: StateError('x')).download('d1');

    expect(ok, isFalse);
    expect(store.decks, isEmpty);
  });

  test('cards failure returns false and does not mark ready', () async {
    final ok = await build(
      pages: [
        [_fact('f1')],
      ],
      cardsError: StateError('x'),
    ).download('d1');

    expect(ok, isFalse);
    expect(store.decks, isEmpty);
    expect(store.facts.keys, ['f1']);
  });

  group('parsing', () {
    test('parseOfflineFactsPage maps entries and tag ids', () {
      final page = parseOfflineFactsPage('d1', {
        'facts': [
          {
            'id': 'f1',
            'entries': [
              {'text': 'Apple', 'audio': 'a1'},
              'bad',
            ],
            'tags': [
              {'id': 't1', 'name': 'food'},
              {'name': 'no id'},
              {'id': 't2'},
            ],
          },
          {'id': 'f2'},
          'bad',
        ],
      }, limit: 3);

      expect(page.hasMore, isTrue);
      expect(page.facts, hasLength(2));
      final f1 = page.facts.first;
      expect([f1.deckId, f1.id], ['d1', 'f1']);
      expect(f1.entries.single.text, 'Apple');
      expect(f1.entries.single.audio, 'a1');
      expect(f1.tagIds, ['t1', 't2']);
      expect(page.facts[1].entries, isEmpty);
      expect(page.facts[1].tagIds, isEmpty);
    });

    test('parseOfflineFactsPage keeps listed media versions of the fact', () {
      final page = parseOfflineFactsPage('d1', {
        'facts': [
          {
            'id': 'f1',
            'entries': [
              {'audio': 'a', 'image': 'b', 'video': 'c', 'json': 'd'},
              {'audio': 'e', 'image': 'f', 'video': 'g'},
            ],
            'media_versions': {
              'a': 1,
              'b': 2.0,
              'c': '3',
              'd': 'x',
              'e': 0,
              'f': -1,
              'other': 9,
            },
          },
          {
            'id': 'f2',
            'entries': [
              {'audio': 'a'},
            ],
          },
        ],
        'media_versions': {'a': 7},
      }, limit: 200);

      expect(page.facts[0].mediaVersions, {'a': 1, 'b': 2, 'c': 3});
      expect(page.facts[1].mediaVersions, {'a': 7});
      final unlisted = parseOfflineFactsPage('d1', {
        'facts': [
          {'id': 'f1'},
        ],
      }, limit: 200);
      expect(unlisted.facts.single.mediaVersions, isNull);
    });

    test('parseOfflineFactsPage collects tag objects of every fact', () {
      final page = parseOfflineFactsPage('d1', {
        'facts': [
          {
            'id': 'f1',
            'tags': [
              {'id': 't2', 'name': 'verb', 'description': 'pos'},
              {'name': 'no id'},
              'bad',
            ],
          },
          {
            'id': 'f2',
            'tags': [
              {'id': 7, 'name': null},
            ],
          },
          {'id': 'f3'},
        ],
      }, limit: 200);

      expect(
        [for (final t in page.tags) t.toJson()],
        [
          const Tag(id: 't2', name: 'verb', description: 'pos').toJson(),
          const Tag(id: '7', name: '', description: '').toJson(),
        ],
      );
    });

    test('parseOfflineFactsPage reports no more on a short page', () {
      final page = parseOfflineFactsPage('d1', {'facts': []}, limit: 200);

      expect(page.hasMore, isFalse);
    });

    test('parseOfflineFactsPage throws on missing facts', () {
      expect(
        () => parseOfflineFactsPage('d1', null, limit: 1),
        throwsStateError,
      );
      expect(() => parseOfflineFactsPage('d1', {}, limit: 1), throwsStateError);
    });

    test('parseOfflineCards maps cards with deck id and clean state', () {
      final cards = parseOfflineCards('d1', {
        'stats': {},
        'cards': [
          {
            'id': 'c1',
            'fact_id': 'f1',
            'template': [
              [0],
              [1],
            ],
            'last_review': 5,
            'due_date': 6,
            'hidden': true,
            'created_at': 4,
            'dirty': true,
          },
          'bad',
        ],
      });

      final c = cards.single;
      expect([c.deckId, c.id, c.factId], ['d1', 'c1', 'f1']);
      expect(c.template, [
        [0],
        [1],
      ]);
      expect([c.lastReview, c.dueDate, c.createdAt], [5, 6, 4]);
      expect(c.hidden, isTrue);
      expect(c.dirty, isFalse);
    });

    test('parseOfflineCards throws on missing cards', () {
      expect(() => parseOfflineCards('d1', 'x'), throwsStateError);
      expect(() => parseOfflineCards('d1', {'stats': {}}), throwsStateError);
    });
  });

  group('media batches', () {
    const mp3 = [0x49, 0x44, 0x33, 0, 0];
    final updatedAt = DateTime.utc(2026, 11, 14, 12);

    /// [n] facts with one audio each, all confirmed by the fact id list, so
    /// only media decides whether the deck is complete.
    OfflinePackageDownloader batched(
      int n,
      DownloadMediaBatchFn downloadMediaBatch,
    ) => build(
      fetchDeck: (_) async => _remoteDeck(updatedAt: updatedAt),
      pages: [
        [
          for (var i = 0; i < n; i++)
            _fact('f$i', entries: [FactEntry(audio: 'a$i')]),
        ],
      ],
      factIds: [for (var i = 0; i < n; i++) 'f$i'],
      downloadMediaBatch: downloadMediaBatch,
    );

    test('fetches the files in batches instead of one by one', () async {
      final batches = <List<String>>[];
      final downloader = batched(OfflinePackageDownloader.mediaBatchSize + 1, (
        keys,
        onPart,
      ) async {
        batches.add(keys);
        for (final key in keys) {
          await onPart(key, Stream.value(mp3));
        }
      });

      expect(await downloader.download('d1'), isTrue);

      expect(batches.map((b) => b.length), [200, 1]);
      expect(downloadedUrls, isEmpty);
      expect(store.decks['d1']!.remoteUpdatedAt, updatedAt.toIso8601String());
      expect(store.media['a0'], '${tmp.path}/d1/a0.mp3');
      expect(File(store.media['a0']!).readAsBytesSync(), mp3);
      expect(File('${tmp.path}/d1/a0.part').existsSync(), isFalse);
    });

    test('batches run by the OS go on after the app leaves', () async {
      final foreground = ValueNotifier(true);
      final batches = <List<String>>[];
      const n = OfflinePackageDownloader.mediaBatchSize + 1;
      final downloader = build(
        foreground: foreground,
        fetchDeck: (_) async => _remoteDeck(updatedAt: updatedAt),
        pages: [
          [
            for (var i = 0; i < n; i++)
              _fact('f$i', entries: [FactEntry(audio: 'a$i')]),
          ],
        ],
        factIds: [for (var i = 0; i < n; i++) 'f$i'],
        backgroundMediaBatch: (keys, onPart, _) async {
          foreground.value = false;
          batches.add(keys);
          for (final key in keys) {
            await onPart(key, Stream.value(mp3));
          }
        },
      );

      // Every batch runs, but the deck is not marked ready in the background.
      expect(await downloader.download('d1'), isFalse);
      expect(batches.map((b) => b.length), [200, 1]);
      expect(store.decks, isEmpty);

      foreground.value = true;
      expect(await downloader.download('d1'), isTrue);

      expect(batches, hasLength(2));
      expect(downloadedUrls, isEmpty);
      expect(store.decks['d1']!.remoteUpdatedAt, updatedAt.toIso8601String());
    });

    group('with long media ids', () {
      const n = OfflinePackageDownloader.mediaBatchSize + 1;
      // Non-ASCII takes more bytes than UTF-16 units in the OS task.
      String key(int i) => 'fixcut-音频-0001zp7t-2-57722-${1785513000 + i}';

      OfflinePackageDownloader longKeys({
        DownloadMediaBatchFn? downloadMediaBatch,
        CancellableMediaBatchFn? backgroundMediaBatch,
      }) => build(
        fetchDeck: (_) async => _remoteDeck(updatedAt: updatedAt),
        pages: [
          [
            for (var i = 0; i < n; i++)
              _fact('f$i', entries: [FactEntry(audio: key(i))]),
          ],
        ],
        factIds: [for (var i = 0; i < n; i++) 'f$i'],
        downloadMediaBatch: downloadMediaBatch,
        backgroundMediaBatch: backgroundMediaBatch,
      );

      test('background batches stay small enough for the OS', () async {
        final batches = <List<String>>[];
        final downloader = longKeys(
          backgroundMediaBatch: (keys, onPart, _) async {
            batches.add(keys);
            for (final key in keys) {
              await onPart(key, Stream.value(mp3));
            }
          },
        );

        expect(await downloader.download('d1'), isTrue);

        expect(
          batches.first.length,
          lessThan(OfflinePackageDownloader.mediaBatchSize),
        );
        for (final batch in batches) {
          final escaped = jsonEncode(jsonEncode(mediaBatchRequest(batch)));
          expect(
            utf8.encode(escaped).length,
            lessThanOrEqualTo(
              OfflinePackageDownloader.backgroundBatchBodyBytes,
            ),
          );
        }
        expect(batches.expand((b) => b).toSet(), {
          for (var i = 0; i < n; i++) key(i),
        });
        expect(downloadedUrls, isEmpty);
      });

      test('foreground batches keep the full size', () async {
        final batches = <List<String>>[];
        final downloader = longKeys(
          downloadMediaBatch: (keys, onPart) async {
            batches.add(keys);
            for (final key in keys) {
              await onPart(key, Stream.value(mp3));
            }
          },
        );

        expect(await downloader.download('d1'), isTrue);

        expect(batches.map((b) => b.length), [200, 1]);
      });
    });

    test('asks only for files that are not recorded yet', () async {
      store.media['a0'] = '${tmp.path}/gone.mp3';
      final asked = <String>[];
      await batched(2, (keys, onPart) async {
        asked.addAll(keys);
        for (final key in keys) {
          await onPart(key, Stream.value(mp3));
        }
      }).download('d1');

      expect(asked, ['a1']);
      // The recorded file is gone, so the per-file download replaces it.
      expect(downloadedUrls, ['/api/media/a0']);
    });

    test('files saved before count toward progress from the start', () async {
      final saved = File('${tmp.path}/d1/a0.mp3')
        ..createSync(recursive: true)
        ..writeAsBytesSync(mp3);
      store.media['a0'] = saved.path;
      double? atBatch;
      late OfflinePackageDownloader downloader;
      downloader = batched(2, (keys, onPart) async {
        atBatch = downloader.progressOf('d1').value;
        for (final key in keys) {
          await onPart(key, Stream.value(mp3));
        }
      });

      expect(await downloader.download('d1'), isTrue);

      expect(atBatch, closeTo(0.65, 1e-9));
    });

    test('a recorded file fetched again is not counted twice', () async {
      store.media['a0'] = '${tmp.path}/gone.mp3';
      double? atCards;
      late OfflinePackageDownloader downloader;
      downloader = build(
        pages: [
          [
            _fact('f0', entries: const [FactEntry(audio: 'a0')]),
            _fact('f1', entries: const [FactEntry(audio: 'a1')]),
          ],
        ],
        factIds: ['f0', 'f1'],
        downloadMediaBatch: (keys, onPart) async {
          for (final key in keys) {
            await onPart(key, Stream.value(mp3));
          }
        },
        fetchCards: (_) async {
          atCards = downloader.progressOf('d1').value;
          return const [];
        },
      );

      expect(await downloader.download('d1'), isTrue);

      expect(downloadedUrls, ['/api/media/a0']);
      expect(atCards, closeTo(0.95, 1e-9));
    });

    test('a file the server refuses leaves the deck incomplete', () async {
      final downloader = batched(2, (keys, onPart) async {
        await onPart('a0', null);
        await onPart('a1', Stream.value(mp3));
      });

      expect(await downloader.download('d1'), isTrue);

      expect(downloadedUrls, isEmpty);
      expect(store.media.keys, ['a1']);
      expect(store.decks['d1']!.remoteUpdatedAt, '');
    });

    test('a broken batch retries its missing files in a new batch', () async {
      final batches = <List<String>>[];
      final downloader = batched(3, (keys, onPart) async {
        batches.add(keys);
        if (batches.length == 1) {
          await onPart(keys[0], Stream.value(mp3));
          await onPart(keys[1], Stream.error(StateError('cut off')));
        }
        for (final key in keys) {
          await onPart(key, Stream.value(mp3));
        }
      });

      expect(await downloader.download('d1'), isTrue);

      expect(batches, [
        ['a0', 'a1', 'a2'],
        ['a1', 'a2'],
      ]);
      expect(downloadedUrls, isEmpty);
      expect(store.media, hasLength(3));
      expect(store.decks['d1']!.remoteUpdatedAt, updatedAt.toIso8601String());
    });

    test('a file broken mid-stream leaves no partial file', () async {
      bool? partLeft;
      var calls = 0;
      final downloader = batched(1, (keys, onPart) async {
        if (calls++ == 0) {
          await onPart(
            keys[0],
            Stream.multi((c) {
              c.add(mp3);
              c.addError(StateError('cut off'));
              c.close();
            }),
          );
        }
        partLeft = File('${tmp.path}/d1/a0.part').existsSync();
        await onPart(keys[0], Stream.value(mp3));
      });

      expect(await downloader.download('d1'), isTrue);

      expect(calls, 2);
      expect(partLeft, isFalse);
      expect(File(store.media['a0']!).readAsBytesSync(), mp3);
    });

    test('a batch broken after its last file is not retried', () async {
      var calls = 0;
      final downloader = batched(2, (keys, onPart) async {
        calls++;
        for (final key in keys) {
          await onPart(key, Stream.value(mp3));
        }
        throw StateError('no closing boundary');
      });

      expect(await downloader.download('d1'), isTrue);

      expect(calls, 1);
      expect(downloadedUrls, isEmpty);
      expect(store.media, hasLength(2));
    });

    test('after the retries run out the rest go per file', () async {
      var calls = 0;
      final downloader = batched(2, (keys, onPart) async {
        calls++;
        throw StateError('connection reset');
      });

      expect(await downloader.download('d1'), isTrue);

      expect(OfflinePackageDownloader.mediaBatchRetries, 8);
      expect(calls, 9);
      expect(waits, [1, 2, 4, 8, 16, 30, 30, 30]);
      expect(downloadedUrls, ['/api/media/a0', '/api/media/a1']);
      expect(store.decks['d1']!.remoteUpdatedAt, updatedAt.toIso8601String());
    });

    test('a saved file starts the count of failures over', () async {
      const files = 12;
      final downloader = batched(files, (keys, onPart) async {
        await onPart(keys.first, Stream.value(mp3));
        throw StateError('connection reset');
      });

      expect(await downloader.download('d1'), isTrue);

      // The last batch broke after its last file.
      expect(waits, List.filled(files - 1, 1));
      expect(downloadedUrls, isEmpty);
      expect(store.media, hasLength(files));
    });

    test('batches cut off together count as one failure', () async {
      const together = OfflinePackageDownloader.mediaBatchConcurrency;
      const n = OfflinePackageDownloader.mediaBatchSize * together;
      var calls = 0;
      var cut = Completer<void>();
      final downloader = batched(n, (keys, onPart) async {
        final round = calls++ ~/ together;
        if (round < 3) {
          if (calls % together == 0) {
            cut.complete();
            cut = Completer<void>();
          } else {
            await cut.future;
          }
          throw StateError('connection reset');
        }
        for (final key in keys) {
          await onPart(key, Stream.value(mp3));
        }
      });

      expect(await downloader.download('d1'), isTrue);

      expect(calls, together * 4);
      expect(waits, [1, 2, 4]);
      expect(downloadedUrls, isEmpty);
    });

    test('a failure while offline waits for the network', () async {
      var online = false;
      var calls = 0;
      final network = StreamController<void>.broadcast();
      addTearDown(network.close);
      final downloader = build(
        pages: [
          [
            _fact('f1', entries: const [FactEntry(audio: 'a1')]),
          ],
        ],
        factIds: ['f1'],
        isOnline: () async => online,
        connectivityChanged: () => network.stream,
        downloadMediaBatch: (keys, onPart) async {
          if (calls++ == 0) throw StateError('network lost');
          await onPart(keys.single, Stream.value(mp3));
        },
      );

      expect(await downloader.download('d1'), isFalse);
      await pumpEventQueue();
      expect(calls, 1);
      expect(waits, isEmpty);
      expect(downloadedUrls, isEmpty);
      expect(downloader.failedOf('d1').value, isFalse);
      expect(downloader.progressOf('d1').value, isNotNull);

      online = true;
      network.add(null);
      while (store.decks.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(calls, 2);
      expect(downloadedUrls, isEmpty);
      expect(store.decks['d1']!.isReady, isTrue);
    });

    test('a failing connectivity check does not pause the retries', () async {
      var calls = 0;
      final downloader = build(
        pages: [
          [
            _fact('f1', entries: const [FactEntry(audio: 'a1')]),
          ],
        ],
        isOnline: () async => throw StateError('no connectivity'),
        downloadMediaBatch: (keys, onPart) async {
          if (calls++ == 0) throw StateError('connection reset');
          await onPart(keys.single, Stream.value(mp3));
        },
      );

      expect(await downloader.download('d1'), isTrue);
      expect(waits, [1]);
      expect(downloadedUrls, isEmpty);
    });

    test('a queued batch waits out a backoff that began meanwhile', () async {
      const size = OfflinePackageDownloader.mediaBatchSize;
      const slots = OfflinePackageDownloader.mediaBatchConcurrency;
      List<OfflineFact> facts(String prefix, int n) => [
        for (var i = 0; i < n; i++)
          _fact('$prefix$i', entries: [FactEntry(audio: '$prefix$i')]),
      ];
      final release = Completer<void>();
      final fail = Completer<void>();
      final retry = Completer<void>();
      var calls = 0;
      final downloader = build(
        fetchFactsPage: (deckId, _, _) async => OfflineFactsPage(
          facts: deckId == 'd1'
              ? facts('a', size * (slots - 1))
              : facts('b', size + 1),
          hasMore: false,
        ),
        wait: (_) => retry.future,
        downloadMediaBatch: (keys, onPart) async {
          if (keys.first.startsWith('b') && ++calls == 1) {
            await fail.future;
            throw StateError('server error');
          }
          if (keys.first.startsWith('a')) await release.future;
          for (final key in keys) {
            await onPart(key, Stream.value(mp3));
          }
        },
      );

      final first = downloader.download('d1');
      await pumpEventQueue();
      final second = downloader.download('d2');
      await pumpEventQueue();
      expect(calls, 1);

      fail.complete();
      await pumpEventQueue();
      expect(calls, 1);

      retry.complete();
      release.complete();
      expect(await first, isTrue);
      expect(await second, isTrue);
      expect(calls, 3);
    });

    test('removing a deck does not wait for other decks first', () async {
      const slots = OfflinePackageDownloader.factsDeckConcurrency;
      final release = Completer<void>();
      final fetched = <String>[];
      final downloader = build(
        fetchFactsPage: (deckId, _, _) async {
          fetched.add(deckId);
          await release.future;
          return const OfflineFactsPage(facts: [], hasMore: false);
        },
      );
      final others = [
        for (var i = 0; i < slots; i++) downloader.download('d$i'),
      ];
      final queued = downloader.download('queued');
      await pumpEventQueue();

      expect(await downloader.whileHalted('queued', () async => true), isTrue);
      expect(await queued, isFalse);

      release.complete();
      await Future.wait(others);
      expect(fetched, isNot(contains('queued')));
    });

    test('removing the deck ends the wait before a retry', () async {
      final waiting = Completer<void>();
      var calls = 0;
      final downloader = build(
        pages: [
          [
            _fact('f1', entries: const [FactEntry(audio: 'a1')]),
          ],
        ],
        wait: (_) {
          waiting.complete();
          return Completer<void>().future;
        },
        downloadMediaBatch: (_, _) async {
          calls++;
          throw StateError('connection reset');
        },
      );

      final running = downloader.download('d1');
      await waiting.future;

      expect(await downloader.whileHalted('d1', () async => true), isTrue);
      expect(await running, isFalse);
      expect(calls, 1);
      expect(store.decks, isEmpty);
    });

    test('a removal during the connectivity check starts no wait', () async {
      final checking = Completer<void>();
      final online = Completer<bool>();
      final downloader = build(
        pages: [
          [
            _fact('f1', entries: const [FactEntry(audio: 'a1')]),
          ],
        ],
        isOnline: () {
          checking.complete();
          return online.future;
        },
        downloadMediaBatch: (_, _) async =>
            throw StateError('connection reset'),
      );

      final running = downloader.download('d1');
      await checking.future;
      final halted = downloader.whileHalted('d1', () async => true);
      online.complete(true);

      expect(await halted, isTrue);
      expect(await running, isFalse);
      expect(waits, isEmpty);
    });

    test('a batch of the OS failing in the background waits', () async {
      final foreground = ValueNotifier(true);
      var calls = 0;
      final downloader = build(
        foreground: foreground,
        pages: [
          [
            _fact('f1', entries: const [FactEntry(audio: 'a1')]),
          ],
        ],
        backgroundMediaBatch: (keys, onPart, _) async {
          foreground.value = false;
          calls++;
          throw StateError('no network');
        },
      );

      expect(await downloader.download('d1'), isFalse);
      expect(calls, 1);
      expect(waits, isEmpty);
      expect(downloadedUrls, isEmpty);
      expect(downloader.failedOf('d1').value, isFalse);
    });

    test('tells when downloads start and when none is left', () async {
      final gates = {'a': Completer<Deck>(), 'b': Completer<Deck>()};
      final downloading = <bool>[];
      final downloader = build(
        fetchDeck: (id) => gates[id]!.future,
        fetchFactsPage: (_, _, _) async =>
            const OfflineFactsPage(facts: [], hasMore: false),
        onDownloading: downloading.add,
      );

      final a = downloader.download('a');
      final b = downloader.download('b');
      expect(downloading, [true]);

      gates['a']!.complete(_deck);
      await a;
      expect(downloading, [true]);

      gates['b']!.completeError(StateError('server down'));
      await b;
      expect(downloading, [true, false]);
    });

    group('a short switch to another app', () {
      final foreground = ValueNotifier(true);
      void switchAway() {
        foreground.value = false;
        foreground.value = true;
      }

      setUp(() => foreground.value = true);

      List<List<OfflineFact>> pagesOf(int n) => [
        [
          for (var i = 0; i < n; i++)
            _fact('f$i', entries: [FactEntry(audio: 'a$i')]),
        ],
      ];

      test('does not pause the batches', () async {
        const n =
            OfflinePackageDownloader.mediaBatchSize *
                OfflinePackageDownloader.mediaBatchConcurrency +
            1;
        var calls = 0;
        final downloader = build(
          foreground: foreground,
          pages: pagesOf(n),
          downloadMediaBatch: (keys, onPart) async {
            if (calls++ == 0) switchAway();
            for (final key in keys) {
              await onPart(key, Stream.value(mp3));
            }
          },
        );

        expect(await downloader.download('d1'), isTrue);
        expect(calls, OfflinePackageDownloader.mediaBatchConcurrency + 1);
        expect(downloadedUrls, isEmpty);
      });

      test('does not pause single files', () async {
        const n = OfflinePackageDownloader.mediaDownloadConcurrency + 1;
        final downloader = build(
          foreground: foreground,
          pages: pagesOf(n),
          downloadMedia: (url, path) {
            if (downloadedUrls.isEmpty) switchAway();
            return writeMedia(url, path);
          },
        );

        expect(await downloader.download('d1'), isTrue);
        expect(downloadedUrls, hasLength(n));
      });

      test('does not pause version lookups', () async {
        const n = OfflinePackageDownloader.versionLookupConcurrency + 1;
        final downloader = build(
          foreground: foreground,
          pages: pagesOf(n),
          fetchMediaVersions: (_, factId) async {
            if (versionLookups.isEmpty) switchAway();
            versionLookups.add(factId);
            return const {};
          },
        );

        expect(await downloader.download('d1'), isTrue);
        expect(versionLookups, hasLength(n));
      });

      test('resumes the batches when one ended meanwhile', () async {
        const n =
            OfflinePackageDownloader.mediaBatchSize *
                OfflinePackageDownloader.mediaBatchConcurrency +
            1;
        final gate = Completer<void>();
        var calls = 0;
        final downloader = build(
          foreground: foreground,
          fetchFactsPage: (_, _, _) async =>
              OfflineFactsPage(facts: pagesOf(n).single, hasMore: false),
          factIds: [for (var i = 0; i < n; i++) 'f$i'],
          downloadMediaBatch: (keys, onPart) async {
            final first = calls++ == 0;
            if (first) {
              foreground.value = false;
            } else {
              await gate.future;
            }
            for (final key in keys) {
              await onPart(key, Stream.value(mp3));
            }
          },
        );

        final running = downloader.download('d1');
        while (store.media.length < 200) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        await pumpEventQueue();
        foreground.value = true;
        gate.complete();

        expect(await running, isFalse);
        while (store.decks.isEmpty) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        expect(store.decks['d1']!.isReady, isTrue);
        expect(calls, OfflinePackageDownloader.mediaBatchConcurrency + 1);
        expect(downloadedUrls, isEmpty);
      });
    });

    test('a server without the batch endpoint is not retried', () async {
      var calls = 0;
      final downloader = batched(2, (keys, onPart) async {
        calls++;
        throw const MediaBatchUnsupported();
      });

      expect(await downloader.download('d1'), isTrue);

      expect(calls, 1);
      expect(downloadedUrls, ['/api/media/a0', '/api/media/a1']);
    });

    test('removing the deck mid-batch drops the file being saved', () async {
      late OfflinePackageDownloader downloader;
      downloader = batched(2, (keys, onPart) async {
        unawaited(downloader.whileHalted('d1', () async {}));
        await onPart(keys[0], Stream.value(mp3));
      });

      expect(await downloader.download('d1'), isFalse);

      expect(store.media, isEmpty);
      expect(downloadedUrls, isEmpty);
      expect(File('${tmp.path}/d1/a0.part').existsSync(), isFalse);
      expect(downloader.failedOf('d1').value, isFalse);
    });
  });

  group('production defaults', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await ApiService.clearToken();
      networkDioClient.configure(
        baseUrl: 'http://localhost',
        options: BaseOptions(),
      );
      networkDioClient.dio.httpClientAdapter = _FakeAdapter();
    });

    test('only a refresh of a sync keeps the session on HTTP 401', () async {
      final requests = <RequestOptions>[];
      final interceptor = InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          handler.reject(DioException(requestOptions: options));
        },
      );
      networkDioClient.dio.interceptors.add(interceptor);
      addTearDown(() => networkDioClient.dio.interceptors.remove(interceptor));
      final downloader = OfflinePackageDownloader(
        store: store,
        mediaRootDir: tmp.path,
      );

      await downloader.refreshPostponedCards('d1');
      expect(await downloader.downloadCards('d1'), isFalse);

      expect(
        [
          for (final r in requests)
            r.extra[ResponseNormalizeInterceptor.keepSessionOn401],
        ],
        [true, false],
      );
    });

    test('download uses the real API helpers', () async {
      store.facts['stale'] = _fact('stale');
      final downloader = OfflinePackageDownloader(
        store: store,
        mediaRootDir: tmp.path,
        wait: (_) async {},
      );

      expect(await downloader.download('d1'), isTrue);

      expect(store.decks['d1']!.isReady, isTrue);
      expect(store.facts.keys, ['f1']);
      expect(store.facts['f1']!.tagIds, ['t1']);
      expect(store.cards.keys, ['c1']);
      final path = store.media['m1']!;
      expect(File(path).readAsBytesSync(), [1, 2, 3]);
    });

    test('a failed fact id list keeps stored facts', () async {
      store.facts['stale'] = _fact('stale');
      networkDioClient.dio.httpClientAdapter = _FakeAdapter(failFactIds: true);

      final ok = await OfflinePackageDownloader(
        store: store,
        mediaRootDir: tmp.path,
        wait: (_) async {},
      ).download('d1');

      expect(ok, isTrue);
      expect(store.facts.keys, unorderedEquals(['stale', 'f1']));
    });

    test('imported deck fetches pinned versions per fact', () async {
      final adapter = _FakeAdapter(imported: true);
      networkDioClient.dio.httpClientAdapter = adapter;

      final ok = await OfflinePackageDownloader(
        store: store,
        mediaRootDir: tmp.path,
        wait: (_) async {},
      ).download('d1');

      expect(ok, isTrue);
      expect(store.facts['f1']!.mediaVersions, {'m1': 7});
      expect(adapter.mediaUris, ['/api/media/m1?v=7']);
      expect(File(store.media['m1?v=7']!).readAsBytesSync(), [1, 2, 3]);
    });

    test('download fetches media through the batch endpoint', () async {
      final adapter = _FakeAdapter(batch: true);
      networkDioClient.dio.httpClientAdapter = adapter;

      final ok = await OfflinePackageDownloader(
        store: store,
        mediaRootDir: tmp.path,
      ).download('d1');

      expect(ok, isTrue);
      expect(adapter.mediaUris, isEmpty);
      expect(adapter.batchBodies, [
        {
          'items': [
            {'id': 'm1'},
          ],
        },
      ]);
      expect(File(store.media['m1']!).readAsBytesSync(), [1, 2, 3]);
    });

    group('downloadOfflineMediaBatch', () {
      Future<List<(String, String?)>> fetch(_BatchAdapter adapter) async {
        networkDioClient.dio.httpClientAdapter = adapter;
        final parts = <(String, String?)>[];
        await downloadOfflineMediaBatch(['m1?v=7', 'm2'], (key, bytes) async {
          parts.add((
            key,
            bytes == null
                ? null
                : utf8.decode(await bytes.expand((c) => c).toList()),
          ));
        });
        return parts;
      }

      String part(List<String> headers, [String body = '']) =>
          '--b\r\n${[for (final h in headers) '$h\r\n'].join()}\r\n$body\r\n';

      final file = part([
        'X-Media-Id: m1',
        'X-Media-Version: 7',
        'X-Media-Status: 200',
        'Content-Length: 3',
      ], 'abc');
      final refused = part(['X-Media-Id: m2', 'X-Media-Status: 404']);

      test('sends ids with versions and hands over each part', () async {
        final adapter = _BatchAdapter('$file$refused--b--\r\n', chunk: 2);

        final parts = await fetch(adapter);

        expect(adapter.body, {
          'items': [
            {'id': 'm1', 'v': 7},
            {'id': 'm2'},
          ],
        });
        expect(adapter.extra[DownloadHttp2Adapter.extraKey], isTrue);
        expect(parts, [('m1?v=7', 'abc'), ('m2', null)]);
      });

      for (final (name, text, error) in [
        ('cut off before the closing boundary', '$file$refused', isStateError),
        (
          'cut off inside a file',
          file.substring(0, file.length - 4),
          isStateError,
        ),
        ('a wrong boundary', '--x\r\n', isFormatException),
        ('a header without a colon', part(['nonsense']), isFormatException),
        (
          'a file longer than stated',
          part(['X-Media-Status: 200', 'Content-Length: 1'], 'abc'),
          isFormatException,
        ),
      ]) {
        test('a body $name throws', () async {
          await expectLater(fetch(_BatchAdapter(text)), throwsA(error));
        });
      }

      for (final (name, text, failPart) in [
        ('a closing boundary with bytes after it', '$file--b--\r\nrest', false),
        ('a parser error', '--x\r\nrest', false),
        ('a failing part handler', '$file$refused--b--\r\n', true),
      ]) {
        test('$name cancels the response stream', () async {
          networkDioClient.dio.httpClientAdapter = _BatchAdapter(text);
          var cancelled = false;
          Stream<Uint8List> watched(Stream<Uint8List> body) async* {
            var done = false;
            try {
              yield* body;
              done = true;
            } finally {
              if (!done) cancelled = true;
            }
          }

          final watch = InterceptorsWrapper(
            onResponse: (res, handler) {
              final body = res.data as ResponseBody;
              res.data = ResponseBody(
                watched(body.stream),
                body.statusCode,
                headers: body.headers,
              );
              handler.next(res);
            },
          );
          networkDioClient.dio.interceptors.add(watch);
          addTearDown(() => networkDioClient.dio.interceptors.remove(watch));

          await downloadOfflineMediaBatch(['m1?v=7'], (key, bytes) async {
            if (failPart) throw StateError('disk full');
          }).catchError((_) {});

          expect(cancelled, isTrue);
        });
      }

      for (final status in [404, 405]) {
        test('a $status answer means no batch endpoint', () async {
          await expectLater(
            fetch(_BatchAdapter('', status: status)),
            throwsA(isA<MediaBatchUnsupported>()),
          );
        });
      }

      test('other failed answers are rethrown', () async {
        await expectLater(
          fetch(_BatchAdapter('', status: 500)),
          throwsA(isA<DioException>()),
        );
      });

      test('a response that is not multipart throws', () async {
        await expectLater(
          fetch(_BatchAdapter('{}', contentType: 'application/json')),
          throwsStateError,
        );
      });
    });
  });
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter({
    this.imported = false,
    this.failFactIds = false,
    this.batch = false,
  });

  final bool imported;
  final bool failFactIds;

  /// Serves POST /api/media/batch; otherwise it answers like an older server.
  final bool batch;
  final mediaUris = <String>[];
  final batchBodies = <Object?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (batch && path == '/api/media/batch') {
      batchBodies.add(await _readJson(requestStream));
      return ResponseBody(
        Stream.fromIterable([
          utf8.encode(
            '--b\r\nX-Media-Id: m1\r\nX-Media-Status: 200\r\n'
            'Content-Length: 3\r\n\r\n',
          ),
          Uint8List.fromList([1, 2, 3]),
          utf8.encode('\r\n--b--\r\n'),
        ]),
        200,
        headers: {
          Headers.contentTypeHeader: ['multipart/mixed; boundary=b'],
        },
      );
    }
    if (path == '/api/media/m1') {
      mediaUris.add(
        '$path${options.uri.hasQuery ? '?${options.uri.query}' : ''}',
      );
      return ResponseBody.fromBytes([1, 2, 3], 200);
    }
    if (path.endsWith('/facts/f1')) {
      return _ok({
        'fact': {'id': 'f1', 'entries': []},
        'media_versions': {'m1': 7},
      });
    }
    if (path.endsWith('/facts/ids')) {
      if (failFactIds) {
        return ResponseBody.fromString(
          jsonEncode({'code': -1, 'msg': 'boom', 'data': null}),
          500,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      return _ok({
        'fact_ids': ['f1'],
      });
    }
    if (path.endsWith('/facts')) {
      expect(options.queryParameters, {'limit': 200, 'offset': 0});
      return _ok({
        'facts': [
          {
            'id': 'f1',
            'entries': [
              {'text': 'x', 'audio': 'm1'},
            ],
            'tags': [
              {'id': 't1'},
            ],
          },
        ],
      });
    }
    if (path.endsWith('/cards')) {
      return _ok({
        'stats': {},
        'cards': [
          {'id': 'c1', 'fact_id': 'f1'},
        ],
      });
    }
    return _ok({
      'id': 'd1',
      'name': 'Deck',
      'fields': ['A', 'B'],
      if (imported) 'source_deck_id': 'src',
    });
  }

  ResponseBody _ok(Map<String, dynamic> data) => ResponseBody.fromString(
    jsonEncode({'code': 0, 'msg': 'ok', 'data': data}),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

Future<Object?> _readJson(Stream<Uint8List>? body) async =>
    jsonDecode(utf8.decode(await body!.expand((c) => c).toList()));

/// Answers every request with [text] as [contentType], recording the request.
class _BatchAdapter implements HttpClientAdapter {
  _BatchAdapter(
    this.text, {
    this.contentType = 'multipart/mixed; boundary=b',
    this.chunk = 1 << 20,
    this.status = 200,
  });

  final int status;

  final String text;
  final String contentType;

  /// Bytes per network chunk, to cut parts and lines across chunks.
  final int chunk;
  Object? body;
  Map<String, dynamic> extra = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    body = await _readJson(requestStream);
    extra = options.extra;
    final bytes = utf8.encode(text);
    return ResponseBody(
      Stream.fromIterable([
        for (var i = 0; i < bytes.length; i += chunk)
          bytes.sublist(i, min(i + chunk, bytes.length)),
      ]),
      status,
      headers: {
        Headers.contentTypeHeader: [contentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
