import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:retentio/core/network/connectivity_service.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_fact.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/features/offline_learning/domain/repositories/offline_learning_store.dart';
import 'package:retentio/features/offline_learning/domain/services/offline_card_detail_builder.dart';
import 'package:retentio/features/offline_learning/domain/services/offline_scheduler.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/utils/log.dart';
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
    void Function(String deckId)? onCardsMoved,
    Future<void> Function()? uploadQueue,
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
       _onCardsMoved = onCardsMoved,
       _uploadQueue = uploadQueue,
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
  final void Function(String deckId)? _onCardsMoved;
  final Future<void> Function()? _uploadQueue;

  /// The last postpone or outdated-cards check of each deck, see [_inTurn].
  static final Map<String, Future<void>> _turns = {};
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
  Future<DeckStudyLoadResult> loadNextDueCard({
    required String deckId,
    String? tagId,
  }) async {
    final deck = await _localDeck(deckId);
    if (deck == null) {
      if (await _isOnline()) {
        return _remote.loadNextDueCard(deckId: deckId, tagId: tagId);
      }
      return const DeckStudyLoadResult(cardDetail: null, needsDownload: true);
    }
    final store = (await _store)!;
    if (!await _hasCurrentCards(store, deckId)) {
      return const DeckStudyLoadResult(
        cardDetail: null,
        localCopyOutdated: true,
      );
    }
    final now = _nowSec();
    final cards = await store.getCards(deckId);
    final latestReview = _latestReview(cards);
    final facts = {for (final f in await store.getFacts(deckId)) f.id: f};
    final scoped = [
      for (final c in cards)
        if (facts[c.factId] case final fact?)
          if (tagId == null || fact.tagIds.contains(tagId)) c,
    ];
    final selection = selectNextCards(scoped, nowSec: now);
    var card = selection.card;
    if (card != null) {
      final clamped = clampFutureLastReview(card, now);
      if (!identical(clamped, card)) await store.putCards([clamped]);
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
      // The preview checks the rest once the reviews are uploaded.
      postponeSuggested:
          isPostponeBreak(latestReview, now) &&
          cards.where((c) => !c.hidden && c.dueDate <= now).length >=
              postponeDueRates * deck.rate,
    );
  }

  /// Latest review over the seen cards, hidden ones included; null without one.
  static int? _latestReview(List<OfflineCard> cards) => cards
      .where((c) => !isUnseen(c))
      .map((c) => c.lastReview)
      .fold(null, (latest, t) => max(latest ?? t, t));

  /// Runs [action] after the deck's earlier ones. Shared by all study screens:
  /// a deck left and opened again must not download the old cards, or clear
  /// the outdated mark, while a postpone is being sent.
  static Future<T> _inTurn<T>(
    String deckId,
    Future<T> Function() action,
  ) async {
    final before = _turns[deckId];
    final done = Completer<void>();
    final turn = _turns[deckId] = done.future;
    try {
      await before;
      return await action();
    } finally {
      if (identical(_turns[deckId], turn)) _turns.remove(deckId);
      done.complete();
    }
  }

  /// Downloads the cards again when a postpone left them outdated. False while
  /// that fails, so the pile from before the postpone is never dealt.
  Future<bool> _hasCurrentCards(OfflineLearningStore store, String deckId) =>
      _inTurn(deckId, () => _refreshOutdatedCards(store, deckId));

  Future<bool> _refreshOutdatedCards(
    OfflineLearningStore store,
    String deckId,
  ) async {
    if ((await store.getDeck(deckId))?.cardsOutdated != true) return true;
    if (!await _isOnline() || !await _downloadCards(deckId)) return false;
    final deck = await store.getDeck(deckId);
    if (deck != null) await store.putDeck(deck.copyWith(cardsOutdated: false));
    _localDecks.remove(deckId);
    return true;
  }

  Future<bool> _downloadCards(String deckId) async =>
      await _refreshLocalCards?.call(deckId) ?? false;

  /// Uploads the deck's queued reviews first: the server must know them all
  /// before it moves the schedule. The queue itself is checked because a sync
  /// can succeed while an earlier rejected review is still in it.
  @override
  Future<PostponePreview?> loadPostponePreview(String deckId) async {
    if (!await _isOnline()) return null;
    if (await _hasQueued(deckId)) {
      await _uploadQueue?.call();
      if (await _hasQueued(deckId)) return null;
    }
    final preview = await _remote.loadPostponePreview(deckId);
    final deck = await _localDeck(deckId);
    if (preview == null || deck == null) return preview;
    return preview.isSuggested(rate: deck.rate, nowSec: _nowSec())
        ? preview
        : null;
  }

  Future<bool> _hasQueued(String deckId) async =>
      (await (await _store)?.getOperations() ?? const []).any(
        (op) => op.deckId == deckId,
      );

  /// Marks the local copy before sending, so a lost response or a killed app
  /// cannot leave the old schedule in use. Without a copy the mark waits in a
  /// row that is not study-ready: a first download running now may hold the
  /// old cards, and keeps the mark when it finishes.
  ///
  /// Once applied, the local cards are moved the same way, so the user does
  /// not wait for a download.
  @override
  Future<PostponeResult> postpone({
    required String deckId,
    required int steps,
    required int latestReview,
  }) async {
    // Nothing is sent, so the local copy stays usable.
    if (!await _isOnline()) {
      return (outcome: PostponeOutcome.failed, movedAt: null);
    }
    return _inTurn(deckId, () => _sendPostpone(deckId, steps, latestReview));
  }

  Future<PostponeResult> _sendPostpone(
    String deckId,
    int steps,
    int latestReview,
  ) async {
    final store = await _store;
    if (store != null) {
      final deck =
          await store.getDeck(deckId) ??
          OfflineDeck(id: deckId, name: '', fields: const []);
      await store.putDeck(deck.copyWith(cardsOutdated: true));
    }
    final result = await _remote.postpone(
      deckId: deckId,
      steps: steps,
      latestReview: latestReview,
    );
    final movedAt = result.movedAt;
    if (store != null && movedAt != null) {
      try {
        await _writeCards(
          deckId,
          () => _moveLocalCards(store, deckId, steps, latestReview, movedAt),
        );
      } catch (e) {
        // The server has moved the cards; the mark makes the next load
        // download them.
        logger.w('postponed cards of deck=$deckId not moved locally: $e');
      }
    }
    return result;
  }

  /// Leaves the copy marked when it is not study-ready, or when its latest
  /// review is not the one the server moved from: then the cards differ from
  /// the server's, or a refresh already brought the moved ones.
  Future<void> _moveLocalCards(
    OfflineLearningStore store,
    String deckId,
    int steps,
    int latestReview,
    int movedAt,
  ) async {
    final deck = await store.getDeck(deckId);
    if (deck == null || !deck.isReady) return;
    final cards = await store.getCards(deckId);
    if (_latestReview(cards) != latestReview) return;
    await store.putCards(postponeCards(cards, steps: steps, nowSec: movedAt));
    // A refresh or removal may have changed the row while the cards were saved.
    final latest = await store.getDeck(deckId);
    if (latest == null) return;
    await store.putDeck(latest.copyWith(cardsOutdated: false));
    _onCardsMoved?.call(deckId);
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
  Future<bool> submitCard(DeckStudySubmitRequest request) async {
    final deck = await _localDeck(request.deckId);
    if (deck == null) return _remote.submitCard(request);
    final store = (await _store)!;
    final card = await store.getCard(request.deckId, request.cardId);
    if (card == null) return false;
    final now = _nowSec();
    final isReview = request.type == DeckStudySubmitType.review;
    final updated = isReview
        ? applyReview(
            card,
            intervalSec: request.intervalSeconds ?? 0,
            lastReviewSec: request.lastReviewSeconds ?? now,
            nowSec: now,
          )
        : applyHide(card);
    final op = StudySyncOperation(
      operationId: _newOperationId(),
      sequence: await store.nextSequence(),
      deckId: request.deckId,
      cardId: card.id,
      type: isReview ? StudySyncType.review : StudySyncType.hide,
      createdAt: now,
      interval: isReview ? request.intervalSeconds : null,
      lastReview: isReview ? updated.lastReview : null,
      hidden: isReview ? null : true,
    );
    await store.applyLocalChange(updated, op);
    _onLocalChange?.call();
    return true;
  }

  /// Downloaded decks cache the tags loaded online and serve them offline. An
  /// empty online result keeps the cache (the remote returns [] on errors).
  @override
  Future<List<Tag>> loadDeckTags({required String deckId}) async {
    if (await _localDeck(deckId) == null) {
      return _remote.loadDeckTags(deckId: deckId);
    }
    final store = (await _store)!;
    if (!await _isOnline()) {
      return (await store.getDeck(deckId))?.tags ?? const [];
    }
    final tags = await _remote.loadDeckTags(deckId: deckId);
    final latest = await store.getDeck(deckId);
    if (latest != null && tags.isNotEmpty) {
      await store.putDeck(latest.copyWith(tags: tags));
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
