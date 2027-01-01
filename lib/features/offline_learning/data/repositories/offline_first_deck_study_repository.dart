import 'dart:async';
import 'dart:io';

import 'package:retentio/core/network/connectivity_service.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_fact.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/features/offline_learning/domain/repositories/offline_learning_store.dart';
import 'package:retentio/features/offline_learning/domain/services/deck_turns.dart';
import 'package:retentio/features/offline_learning/domain/services/offline_card_detail_builder.dart';
import 'package:retentio/features/offline_learning/domain/services/offline_scheduler.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/utils/media_client_id.dart';

/// Deals and records cards from the local store for downloaded decks and falls
/// back to [remote] otherwise. A downloaded deck stays local for the session;
/// a deck served remotely switches to local once its download is ready (cards
/// are seeded last, so reviews made online meanwhile are in the copy).
/// [remoteMediaUrl] receives an [OfflineFact.mediaKey] (`id` or `id?v=N`).
class OfflineFirstDeckStudyRepository implements DeckStudyRepository {
  OfflineFirstDeckStudyRepository({
    required Future<OfflineLearningStore?> store,
    required DeckStudyRepository remote,
    required String Function(String mediaId) remoteMediaUrl,
    void Function()? onLocalChange,
    Future<bool> Function(String deckId)? refreshLocalCopy,
    Future<bool> Function(String deckId)? refreshLocalCards,
    Future<void> Function(String deckId, Future<void> Function() write)?
    writeCards,
    Object Function(String deckId)? removalsOf,
    Future<PostponeOutcome> Function(
      String deckId,
      Future<PostponeOutcome> Function() send,
    )?
    trackPostpone,
    bool Function(String deckId)? mayStillPostpone,
    Future<bool> Function()? isOnline,
    int Function()? nowSec,
    String Function()? newOperationId,
  }) : _store = store,
       _remote = remote,
       _remoteMediaUrl = remoteMediaUrl,
       _onLocalChange = onLocalChange,
       _refreshLocalCopy = refreshLocalCopy,
       _refreshLocalCards = refreshLocalCards,
       _writeCards = writeCards ?? ((_, write) => write()),
       _removalsOf = removalsOf ?? ((_) => 0),
       _trackPostpone = trackPostpone ?? ((_, send) => send()),
       _mayStillPostpone = mayStillPostpone ?? ((_) => false),
       _isOnline = isOnline ?? hasNetworkConnection,
       _nowSec = nowSec ?? _unixNow,
       _newOperationId = newOperationId ?? (() => 'op-${newMediaClientId()}');

  final Future<OfflineLearningStore?> _store;
  final DeckStudyRepository _remote;
  final String Function(String mediaId) _remoteMediaUrl;
  final void Function()? _onLocalChange;
  final Future<bool> Function(String deckId)? _refreshLocalCopy;
  final Future<bool> Function(String deckId)? _refreshLocalCards;

  /// Runs a card write so that removing the deck or its account waits for it.
  final Future<void> Function(String deckId, Future<void> Function() write)
  _writeCards;

  /// Changes whenever the deck or its account is removed.
  final Object Function(String deckId) _removalsOf;

  /// Sends an online postpone, so that a download knows of it.
  final Future<PostponeOutcome> Function(
    String deckId,
    Future<PostponeOutcome> Function() send,
  )
  _trackPostpone;

  /// Whether the server may still apply an online postpone of the deck.
  final bool Function(String deckId) _mayStillPostpone;

  /// Postpones and local loads of each deck. Shared by all study screens: a
  /// deck left and opened again must not download the old cards, clear the
  /// outdated mark or deal an old card while a postpone is being sent.
  static final DeckTurns _turns = DeckTurns();

  /// Numbers the online tag loads of all study screens, and the newest one
  /// saved per deck: a late older answer must not replace newer tags.
  static int _tagLoads = 0;
  static final Map<String, int> _tagLoadSaved = {};
  final Future<bool> Function() _isOnline;
  final int Function() _nowSec;
  final String Function() _newOperationId;
  final Map<String, Future<OfflineDeck?>> _localDecks = {};

  static int _unixNow() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  Future<OfflineDeck?> _localDeck(String deckId) async {
    final lookup = _localDecks[deckId] ??= _store.then((store) async {
      final deck = await store?.getDeck(deckId);
      return deck != null && deck.isReady ? deck : null;
    });
    OfflineDeck? deck;
    try {
      deck = await lookup;
    } finally {
      // Not ready yet, or the lookup failed: look again next time, so a
      // finished download is used and a retry can succeed.
      if (deck == null && identical(_localDecks[deckId], lookup)) {
        _localDecks.remove(deckId);
      }
    }
    return deck;
  }

  /// Re-syncs a downloaded deck whose facts just changed online. Re-reads the
  /// deck row afterwards (name and fields may have changed); a deck served
  /// remotely stays remote. True only when the refresh completed.
  @override
  Future<bool> resyncLocalCopy(String deckId) async {
    final refresh = _refreshLocalCopy;
    if (refresh == null || await _localDeck(deckId) == null) return false;
    if (!await _isOnline()) return false;
    final refreshed = await refresh(deckId);
    _localDecks.remove(deckId);
    return refreshed;
  }

  @override
  Future<bool> isCardCurrent(String deckId, Card card) async {
    if (await _localDeck(deckId) == null) return true;
    final store = (await _store)!;
    // The mark is read last: it is set before any card changes.
    final local = await store.getCard(deckId, card.id);
    if ((await store.getDeck(deckId))?.cardsOutdated ?? true) return false;
    return local != null &&
        !local.hidden &&
        local.dueDate == card.dueDate &&
        local.lastReview == card.lastReview;
  }

  @override
  Future<DeckStudyLoadResult> loadNextDueCard({
    required String deckId,
    String? tagId,
    StudyMode? mode,
  }) async {
    final deck = await _localDeck(deckId);
    if (deck == null) {
      if (await _isOnline()) {
        return _remote.loadNextDueCard(
          deckId: deckId,
          tagId: tagId,
          mode: mode,
        );
      }
      return const DeckStudyLoadResult(cardDetail: null, needsDownload: true);
    }
    final store = (await _store)!;
    return _turns.run(deckId, () => _loadLocalCard(store, deck, tagId, mode));
  }

  /// Selects again, up to [retries] times, when the cards change meanwhile.
  Future<DeckStudyLoadResult> _loadLocalCard(
    OfflineLearningStore store,
    OfflineDeck deck,
    String? tagId,
    StudyMode? mode, {
    int retries = 2,
  }) async {
    final deckId = deck.id;
    if (!await _hasCurrentCards(store, deckId)) {
      return const DeckStudyLoadResult(
        cardDetail: null,
        localCopyOutdated: true,
      );
    }
    final now = _nowSec();
    final sinceNow = Stopwatch()..start();
    final cards = await _cappedCards(store, deck, now);
    final snapshot = {for (final c in cards) c.id: c};
    final latestReview = latestReviewOf(cards);
    final facts = {for (final f in await store.getFacts(deckId)) f.id: f};
    final scoped = [
      for (final c in cards)
        if (facts[c.factId] case final fact?)
          if (tagId == null || fact.tagIds.contains(tagId)) c,
    ];
    final selection = selectNextCards(scoped, nowSec: now, mode: mode);
    var card = selection.card;
    if (card != null) {
      final clamped = clampFutureLastReview(card, now);
      // A study mode only shows the card: saving it would take an unseen card
      // out of the queue even if the user leaves without reviewing it.
      if (mode == null && !identical(clamped, card)) {
        await store.putCards([clamped]);
        snapshot[clamped.id] = clamped;
      }
      card = clamped;
    }
    final detail = await _detail(store, deck, facts, card, selection.urgency);
    final next = await _detail(
      store,
      deck,
      facts,
      selection.nextCard,
      selection.nextUrgency,
    );
    // A postpone refused while this load ran marks the copy outdated after
    // the check above. Cards listed while the server may still postpone stay.
    // The settle window can also end during the load, or a refresh can
    // replace the cards and clear the mark.
    final current = await _currentRow(store, deck);
    if (current.cardsOutdated && !_mayStillPostpone(deckId) ||
        await _missesSnapshot(store, deckId, snapshot)) {
      if (retries > 0) {
        return _loadLocalCard(store, deck, tagId, mode, retries: retries - 1);
      }
      return const DeckStudyLoadResult(
        cardDetail: null,
        localCopyOutdated: true,
      );
    }
    return DeckStudyLoadResult(
      cardDetail: detail,
      nextCardDetail: next,
      refreshedCardsCount: tagId != null || detail == null
          ? scoped.length
          : null,
      refreshedDueCardsCount: scoped
          .where((c) => !c.hidden && c.dueDate <= now)
          .length,
      latestReview: latestReview,
      // The preview checks the rest. An outdated copy cannot be postponed.
      postponeSuggested:
          !current.cardsOutdated &&
          isPostponePile(
            cards.where((c) => !c.hidden && c.dueDate <= now).length,
            latestReview: latestReview,
            rate: current.rate,
            nowSec: now,
          ),
      more: mode == StudyMode.due && card == null
          ? buildStudyMore(scoped, [
              for (final c in cards)
                if (facts.containsKey(c.factId)) c,
            ], nowSec: now)
          : null,
      sinceResponse: sinceNow,
    );
  }

  /// The cards after moving new cards that piled up later, see [capNewCards].
  /// Nothing is queued: the server does the same when it gets the first review
  /// of a new card.
  Future<List<OfflineCard>> _cappedCards(
    OfflineLearningStore store,
    OfflineDeck deck,
    int now,
  ) async {
    final cards = await store.getCards(deck.id);
    final rate = (await _currentRow(store, deck)).rate;
    if (identical(capNewCards(cards, rate: rate, nowSec: now), cards)) {
      return cards;
    }
    await _writeCards(
      deck.id,
      () => store.applyDeckChange(
        deck.id,
        (row, current) => row == null
            ? null
            : (capNewCards(current, rate: row.rate, nowSec: now), null),
      ),
    );
    return store.getCards(deck.id);
  }

  /// Downloads the cards again when a postpone left them outdated. False while
  /// that fails, so the pile from before the postpone is never dealt. While the
  /// server may still apply it, each load downloads them again.
  Future<bool> _hasCurrentCards(
    OfflineLearningStore store,
    String deckId,
  ) async {
    if ((await store.getDeck(deckId))?.cardsOutdated != true) return true;
    // A list requested while the server may still postpone can be the old one.
    final settled = !_mayStillPostpone(deckId);
    if (!await _isOnline() || !await _downloadCards(deckId)) return false;
    if (settled && !_mayStillPostpone(deckId)) {
      await store.updateDeck(deckId, (d) => d?.copyWith(cardsOutdated: false));
    }
    _localDecks.remove(deckId);
    return true;
  }

  Future<bool> _downloadCards(String deckId) async =>
      await _refreshLocalCards?.call(deckId) ?? false;

  /// The rate and mark may have changed since [deck] was cached.
  Future<OfflineDeck> _currentRow(
    OfflineLearningStore store,
    OfflineDeck deck,
  ) async => await store.getDeck(deck.id) ?? deck;

  /// Built from the local cards for a downloaded deck, also online: they
  /// already hold the reviews still queued. Without the store nobody knows
  /// whether there is a copy to keep in step, so nothing is offered.
  @override
  Future<PostponePreview?> loadPostponePreview(String deckId) async {
    final store = await _store;
    if (store == null) return null;
    final deck = await _localDeck(deckId);
    if (deck == null) {
      return await _isOnline() ? _remote.loadPostponePreview(deckId) : null;
    }
    final now = _nowSec();
    final row = await _currentRow(store, deck);
    if (row.cardsOutdated) return null;
    final preview = buildPostponePreview(
      await store.getCards(deckId),
      nowSec: now,
    );
    return preview.isSuggested(rate: row.rate, nowSec: now) ? preview : null;
  }

  @override
  Future<PostponeOutcome> postpone({
    required String deckId,
    required int steps,
    required int? latestReview,
    required int? queueStart,
  }) {
    // Read before waiting for the turn or the store.
    final removals = _removalsOf(deckId);
    return _turns.run(deckId, () async {
      final store = await _store;
      if (store == null) return PostponeOutcome.failed;
      Future<void> write(Future<void> Function() action) =>
          _writeCards(deckId, () async {
            if (_removalsOf(deckId) == removals) await action();
          });
      return await _localDeck(deckId) == null
          ? _sendPostpone(store, write, deckId, steps, latestReview, queueStart)
          : _postponeLocally(
              store,
              write,
              deckId,
              steps,
              latestReview,
              queueStart,
            );
    });
  }

  /// Moves the local cards and queues the request, without waiting for the
  /// network. The outcome stays failed when the deck was or is being removed,
  /// as [write] then does nothing.
  Future<PostponeOutcome> _postponeLocally(
    OfflineLearningStore store,
    Future<void> Function(Future<void> Function() action) write,
    String deckId,
    int steps,
    int? latestReview,
    int? queueStart,
  ) async {
    var outcome = PostponeOutcome.failed;
    await write(() async {
      final sequence = await store.nextSequence();
      var isConflict = false;
      await store.applyDeckChange(deckId, (deck, cards) {
        final now = _nowSec();
        final current = deck == null || deck.cardsOutdated
            ? null
            : buildPostponePreview(cards, nowSec: now);
        if (current == null ||
            current.latestReview != latestReview ||
            current.queueStart != queueStart ||
            steps > current.maxSteps) {
          isConflict = true;
          return null;
        }
        return (
          postponeCards(cards, steps: steps, nowSec: now),
          StudySyncOperation(
            operationId: _newOperationId(),
            sequence: sequence,
            deckId: deckId,
            type: StudySyncType.postpone,
            createdAt: now,
            lastReview: latestReview,
            steps: steps,
            queueStart: queueStart,
          ),
        );
      });
      outcome = isConflict ? PostponeOutcome.conflict : PostponeOutcome.applied;
    });
    if (outcome == PostponeOutcome.applied) _onLocalChange?.call();
    return outcome;
  }

  /// Marks the deck before sending, in a row that is not study-ready: a first
  /// download running now may hold the old cards, and keeps the mark when it
  /// finishes. Not sent when [write] did nothing because of a removal.
  Future<PostponeOutcome> _sendPostpone(
    OfflineLearningStore store,
    Future<void> Function(Future<void> Function() action) write,
    String deckId,
    int steps,
    int? latestReview,
    int? queueStart,
  ) async {
    if (!await _isOnline()) return PostponeOutcome.failed;
    // Track before the mark: a download that started after the mark must see
    // this postpone, or it can clear the mark with the old cards.
    try {
      return await _trackPostpone(deckId, () async {
        var marked = false;
        await write(() async {
          await store.updateDeck(
            deckId,
            (d) => (d ?? OfflineDeck(id: deckId, name: '', fields: const []))
                .copyWith(cardsOutdated: true),
          );
          marked = true;
        });
        if (!marked) throw PostponeNotSent();
        return _remote.postpone(
          deckId: deckId,
          steps: steps,
          latestReview: latestReview,
          queueStart: queueStart,
        );
      });
    } on PostponeNotSent {
      return PostponeOutcome.failed;
    }
  }

  /// Whether the cards changed in the store after they were read.
  /// A chosen card still misses a refresh that added or moved another card.
  Future<bool> _missesSnapshot(
    OfflineLearningStore store,
    String deckId,
    Map<String, OfflineCard> snapshot,
  ) async {
    final latest = {for (final c in await store.getCards(deckId)) c.id: c};
    if (latest.length != snapshot.length) return true;
    for (final current in latest.values) {
      final before = snapshot[current.id];
      if (before == null ||
          current.lastReview != before.lastReview ||
          current.dueDate != before.dueDate ||
          current.hidden != before.hidden) {
        return true;
      }
    }
    return false;
  }

  Future<CardDetail?> _detail(
    OfflineLearningStore store,
    OfflineDeck deck,
    Map<String, OfflineFact> facts,
    OfflineCard? card,
    double urgency,
  ) async {
    if (card == null) return null;
    final fact = facts[card.factId]!;
    final paths = <String, String>{};
    for (final e in fact.entries) {
      for (final id in [e.audio, e.image, e.video, e.json]) {
        final path = id.isEmpty
            ? null
            : await store.getMediaPath(fact.mediaKey(id));
        if (path != null && await File(path).exists()) paths[id] = path;
      }
    }
    return buildOfflineCardDetail(
      card: card,
      fact: fact,
      deckFields: deck.fields,
      urgency: urgency,
      resolveMedia: (id) => paths[id] ?? _remoteMediaUrl(fact.mediaKey(id)),
    );
  }

  @override
  Future<List<Card>> loadCards(
    String deckId,
    bool Function(Card card) test,
  ) async {
    if (await _localDeck(deckId) == null) {
      return _remote.loadCards(deckId, test);
    }
    final store = (await _store)!;
    if (!await _turns.run(deckId, () => _hasCurrentCards(store, deckId))) {
      throw StateError('local cards are outdated');
    }
    final deck = await store.getDeck(deckId);
    if (deck == null) throw StateError('deck was removed');
    final facts = {for (final f in await store.getFacts(deckId)) f.id: f};
    return [
      for (final c in await store.getCards(deckId))
        if (facts[c.factId] case final fact?)
          buildOfflineCardDetail(
            card: c,
            fact: fact,
            deckFields: deck.fields,
            urgency: 0,
            resolveMedia: (id) => id,
          ).card,
    ].where(test).toList();
  }

  @override
  Future<bool> submitCard(DeckStudySubmitRequest request) async {
    final deck = await _localDeck(request.deckId);
    if (deck == null) return _remote.submitCard(request);
    final store = (await _store)!;
    final removals = _removalsOf(request.deckId);
    var submitted = false;
    Future<void> persist() async {
      if (_removalsOf(request.deckId) != removals) return;
      var accepted = false;
      final sequence = await store.nextSequence();
      await store.applyDeckChange(request.deckId, (row, cards) {
        final card = cards
            .where((card) => card.id == request.cardId)
            .firstOrNull;
        if (card == null) return null;
        final isCorrection = request.expectedDueDate != null;
        if (isCorrection &&
            (row == null ||
                row.cardsOutdated ||
                !request.corrects(card.lastReview, card.dueDate))) {
          return null;
        }
        final now = _nowSec();
        final isReview = request.type == DeckStudySubmitType.review;
        final updated = isReview
            ? applyReview(
                card,
                intervalSec: request.intervalSeconds ?? 0,
                lastReviewSec: request.lastReviewSeconds ?? now,
                nowSec: now,
              )
            : applyHide(card, hidden: request.hidden ?? true);
        // More new cards can fall due while the card is open. The server moves
        // them as of the review, so the same happens here.
        final capped = isReview && isUnseen(card) && row != null
            ? capNewCards(cards, rate: row.rate, nowSec: updated.lastReview)
            : cards;
        accepted = true;
        return (
          [
            if (!identical(capped, cards))
              for (final c in capped)
                if (c.id != card.id && isUnseen(c)) c,
            updated,
          ],
          StudySyncOperation(
            operationId: _newOperationId(),
            sequence: sequence,
            deckId: request.deckId,
            cardId: card.id,
            type: isReview ? StudySyncType.review : StudySyncType.hide,
            createdAt: now,
            interval: isReview ? request.intervalSeconds : null,
            lastReview: isReview ? updated.lastReview : null,
            hidden: isReview ? null : updated.hidden,
            isCorrection: isCorrection,
          ),
        );
      });
      // [_writeCards] may only log a failed write, so not before it is done.
      submitted = accepted;
    }

    await _writeCards(request.deckId, persist);
    if (submitted) _onLocalChange?.call();
    return submitted;
  }

  @override
  Future<List<Tag>> savedDeckTags(String deckId) async {
    if (await _localDeck(deckId) == null) return const [];
    return (await (await _store)!.getDeck(deckId))?.tags ?? const [];
  }

  /// Downloaded decks save the tags loaded online for [savedDeckTags].
  @override
  Future<List<Tag>> loadDeckTags({required String deckId}) async {
    if (await _localDeck(deckId) == null) {
      return _remote.loadDeckTags(deckId: deckId);
    }
    // Not the saved tags: they may be older than those shown.
    if (!await _isOnline()) throw StateError('Offline: no tags loaded');
    final store = (await _store)!;
    final tagLoad = ++_tagLoads;
    final tags = await _remote.loadDeckTags(deckId: deckId);
    if (tagLoad > (_tagLoadSaved[deckId] ?? 0)) {
      _tagLoadSaved[deckId] = tagLoad;
      await store.updateDeck(deckId, (d) => d?.copyWith(tags: tags));
    }
    return tags;
  }

  @override
  Future<bool> deleteCard({
    required String deckId,
    required String cardId,
  }) async {
    final deleted = await _remote.deleteCard(deckId: deckId, cardId: cardId);
    if (deleted) await (await _store)?.deleteCard(deckId, cardId);
    return deleted;
  }
}
