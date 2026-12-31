import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:retentio/features/offline_learning/data/datasources/study_sync_remote_data_source.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/features/offline_learning/domain/repositories/offline_learning_store.dart';

enum OfflineSyncStatus { skipped, synced, partial, needsLogin }

class OfflineSyncResult {
  const OfflineSyncResult(this.status, {this.sent = 0, this.failed = 0});

  final OfflineSyncStatus status;
  final int sent;
  final int failed;
}

/// What the study UI shows about the upload queue.
enum OfflineSyncPhase { synced, offline, pending, syncing, failed, needsLogin }

enum _OpOutcome { sent, failed, removed, retry, offline, unauthorized }

/// Uploads the local study queue FIFO per card, then refreshes server review
/// counters. A postpone moves the whole deck, so it keeps its place among all
/// operations of the deck.
class OfflineSyncService {
  OfflineSyncService({
    required OfflineLearningStore store,
    required StudySyncRemoteDataSource remote,
    required Future<bool> Function() isOnline,
    required int Function() nowSec,
    String Function()? authToken,
    Future<void> Function(String deckId)? onPostponeSettled,
    this.threshold = 100,
  }) : _store = store,
       _remote = remote,
       _isOnline = isOnline,
       _nowSec = nowSec,
       _authToken = authToken,
       _onPostponeSettled = onPostponeSettled;

  static const backoffSeconds = [30, 120, 600, 1800, 7200];

  /// HTTP errors (not network errors) after which an op is marked failed.
  static const maxHttpAttempts = 8;

  /// Proxy errors that can follow a request the backend already applied.
  static const _gatewayStatuses = {502, 503, 504};

  final OfflineLearningStore _store;
  final StudySyncRemoteDataSource _remote;
  final Future<bool> Function() _isOnline;
  final int Function() _nowSec;

  /// Login that requests are sent with. A flush stops when it changes, so
  /// reviews of this account are never sent under another one's login.
  final String Function()? _authToken;

  /// Called once the server applied or refused a postpone, or it was discarded,
  /// so the local cards can take over its schedule. Called again by each flush
  /// while [OfflineDeck.cardsRefreshDue] is set. Not waited for.
  final Future<void> Function(String deckId)? _onPostponeSettled;
  final int threshold;

  final ValueNotifier<OfflineSyncPhase> phase = ValueNotifier(
    OfflineSyncPhase.synced,
  );

  Future<OfflineSyncResult>? _inFlight;
  var _inFlightForce = false;
  var _inFlightRetryNow = false;
  String? _inFlightPostponeOf;
  String? _inFlightToken;
  var _halts = 0;

  /// Decks whose server counters failed to load after an upload.
  final Set<String> _staleCountDecks = {};

  /// Uploads when [force] or the queue reached [threshold]. [retryNow] also
  /// sends operations still waiting out their backoff (manual retry). A
  /// stronger request arriving during a weaker flush runs after it, as does
  /// one under a new login, since the running flush stops.
  Future<OfflineSyncResult> flush({
    bool force = false,
    bool retryNow = false,
  }) => _request(force: force, retryNow: retryNow);

  /// Uploads only a queued postpone of [deckId] and the operations it waits
  /// for, also during their backoff. Such an early try does not count as an
  /// attempt, so that repeated calls cannot use up [maxHttpAttempts].
  Future<OfflineSyncResult> flushPostpone(String deckId) async {
    if (_lastPostpone(await _store.getOperations(), deckId) == null) {
      return const OfflineSyncResult(OfflineSyncStatus.skipped);
    }
    return _request(force: true, postponeOf: deckId);
  }

  static int? _lastPostpone(List<StudySyncOperation> queue, String deckId) => [
    for (final op in queue)
      if (op.deckId == deckId &&
          op.type == StudySyncType.postpone &&
          op.status == StudySyncStatus.pending)
        op.sequence,
  ].fold(null, (last, sequence) => max(last ?? sequence, sequence));

  Future<OfflineSyncResult> _request({
    required bool force,
    bool retryNow = false,
    String? postponeOf,
  }) {
    if (_halts > 0) {
      return Future.value(const OfflineSyncResult(OfflineSyncStatus.skipped));
    }
    final forced = force || retryNow;
    final token = _authToken?.call();
    final running = _inFlight;
    if (running != null) {
      final loggedOut = token == '' && _inFlightToken != '';
      if (loggedOut) return running;
      // Only one that sends the whole queue can be shared.
      if (postponeOf == null &&
          _inFlightPostponeOf == null &&
          token == _inFlightToken &&
          (!forced || _inFlightForce) &&
          (!retryNow || _inFlightRetryNow)) {
        return running;
      }
      Future<OfflineSyncResult> again() async => _authToken?.call() == token
          ? _request(force: forced, retryNow: retryNow, postponeOf: postponeOf)
          : const OfflineSyncResult(OfflineSyncStatus.skipped);
      return running.then((_) => again(), onError: (Object _) => again());
    }
    _inFlightForce = forced;
    _inFlightPostponeOf = postponeOf;
    _inFlightRetryNow = retryNow;
    _inFlightToken = token;
    return _inFlight = _flushAndReport(
      forced,
      retryNow,
      token,
      postponeOf,
    ).whenComplete(() => _inFlight = null);
  }

  /// Stops uploading after the op being sent, waits for the running flush,
  /// then runs [action] before any new flush can start. Used before deleting
  /// queued ops, which a running flush would otherwise write back.
  Future<T> whilePaused<T>(Future<T> Function() action) async {
    _halts++;
    try {
      for (var running = _inFlight; running != null; running = _inFlight) {
        await running.then<void>((_) {}, onError: (Object _) {});
      }
      return await action();
    } finally {
      _halts--;
    }
  }

  /// Ops the server rejected for good (400 or [maxHttpAttempts]).
  Future<int> failedCount() async => (await _failedOperations()).length;

  /// Puts rejected ops back in the queue and uploads immediately.
  Future<OfflineSyncResult> retryFailed() async {
    for (final op in await _failedOperations()) {
      await _store.updateOperation(
        op.copyWith(
          status: StudySyncStatus.pending,
          attempts: 0,
          httpAttempts: 0,
          nextRetryAt: 0,
          clearLastError: true,
        ),
      );
    }
    return flush(retryNow: true);
  }

  /// Drops rejected ops. Their local card changes stay until the next
  /// download replaces them with the server schedule.
  Future<void> discardFailed() async {
    final discarded = await _failedOperations();
    for (final op in discarded) {
      // The server never moved these cards.
      if (op.type == StudySyncType.postpone) await _markOutdated(op);
    }
    for (final op in discarded) {
      await _store.removeOperation(op.operationId);
    }
    final queued = {
      for (final op in await _store.getOperations()) (op.deckId, op.cardId),
    };
    for (final deckId in {for (final op in discarded) op.deckId}) {
      final cardIds = {
        for (final op in discarded)
          if (op.deckId == deckId) op.cardId,
      };
      final released = [
        for (final c in await _store.getCards(deckId))
          if (c.dirty &&
              cardIds.contains(c.id) &&
              !queued.contains((deckId, c.id)))
            c.copyWith(dirty: false),
      ];
      if (released.isNotEmpty) await _store.putCards(released);
    }
    await _reportSettled();
    phase.value = await _phaseAfter(
      const OfflineSyncResult(OfflineSyncStatus.skipped),
      await _isOnline(),
    );
  }

  Future<List<StudySyncOperation>> _failedOperations() async =>
      (await _store.getOperations())
          .where((op) => op.status == StudySyncStatus.failed)
          .toList();

  Future<OfflineSyncResult> _flushAndReport(
    bool force,
    bool retryNow,
    String? token,
    String? postponeOf,
  ) async {
    try {
      final online = await _isOnline();
      final result = online
          ? await _flush(force, retryNow, token, postponeOf)
          : const OfflineSyncResult(OfflineSyncStatus.skipped);
      phase.value = await _phaseAfter(result, online);
      return result;
    } catch (_) {
      phase.value = OfflineSyncPhase.failed;
      rethrow;
    }
  }

  Future<OfflineSyncPhase> _phaseAfter(
    OfflineSyncResult result,
    bool online,
  ) async {
    if (result.status == OfflineSyncStatus.needsLogin) {
      return OfflineSyncPhase.needsLogin;
    }
    final queue = await _store.getOperations();
    if (queue.any((op) => op.status == StudySyncStatus.failed)) {
      return OfflineSyncPhase.failed;
    }
    if (!online) return OfflineSyncPhase.offline;
    return queue.isEmpty ? OfflineSyncPhase.synced : OfflineSyncPhase.pending;
  }

  Future<OfflineSyncResult> _flush(
    bool force,
    bool retryNow,
    String? token,
    String? postponeOf,
  ) async {
    var queue = await _store.getOperations();
    if (postponeOf != null) {
      final last = _lastPostpone(queue, postponeOf);
      queue = [
        for (final op in queue)
          if (last != null && op.deckId == postponeOf && op.sequence <= last)
            op,
      ];
    }
    final pending = queue.where((op) => op.status == StudySyncStatus.pending);
    if (!force && pending.length < threshold) {
      return const OfflineSyncResult(OfflineSyncStatus.skipped);
    }
    final now = _nowSec();
    bool isStopped() => _halts > 0 || _authToken?.call() != token;
    bool isDue(StudySyncOperation op) =>
        retryNow || postponeOf != null || op.nextRetryAt <= now;
    if (pending.any(isDue)) phase.value = OfflineSyncPhase.syncing;
    final ordered = queue.toList()
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    // FIFO per card: a failed op, or one in backoff or failing now, holds
    // back later ops of the same card only. Sending them first would let a
    // retried failed op overwrite the newer schedule.
    final heldCards = <(String, String)>{};
    final heldDecks = <String>{};
    final syncedDecks = <String>{};
    final serverCards = <String, Future<List<OfflineCard>?>>{};
    var sent = 0;
    var failed = 0;
    var retry = false;
    for (final op in ordered) {
      if (isStopped()) {
        retry = true;
        break;
      }
      if (heldDecks.contains(op.deckId)) continue;
      final card = (op.deckId, op.cardId);
      final isPostpone = op.type == StudySyncType.postpone;
      if (isPostpone && heldCards.any((c) => c.$1 == op.deckId)) {
        heldDecks.add(op.deckId);
        continue;
      }
      if (heldCards.contains(card)) continue;
      if (op.status == StudySyncStatus.failed || !isDue(op)) {
        heldCards.add(card);
        if (isPostpone) heldDecks.add(op.deckId);
        continue;
      }
      final outcome = await _process(
        op,
        now,
        serverCards,
        isStopped,
        isEarly: postponeOf != null && op.nextRetryAt > now,
      );
      if (outcome == _OpOutcome.unauthorized) {
        return OfflineSyncResult(
          OfflineSyncStatus.needsLogin,
          sent: sent,
          failed: failed,
        );
      }
      if (outcome == _OpOutcome.sent) {
        sent++;
        syncedDecks.add(op.deckId);
      }
      if (outcome == _OpOutcome.failed) {
        failed++;
        heldCards.add(card);
      }
      if (outcome == _OpOutcome.retry) {
        retry = true;
        heldCards.add(card);
      }
      if (outcome == _OpOutcome.offline) {
        retry = true;
        break;
      }
      if (isPostpone && heldCards.contains(card)) heldDecks.add(op.deckId);
    }
    if (!isStopped()) await _reportSettled();
    _staleCountDecks.addAll(syncedDecks);
    for (final deckId in _staleCountDecks.toList()) {
      // A card load waits for a single postpone; the next flush has the time.
      if (isStopped() || postponeOf != null) break;
      try {
        if (await _refreshDeckCounts(deckId, now)) {
          _staleCountDecks.remove(deckId);
        }
      } on StudySyncUnauthorizedException {
        return OfflineSyncResult(
          OfflineSyncStatus.needsLogin,
          sent: sent,
          failed: failed,
        );
      }
    }
    final status = retry || failed > 0
        ? OfflineSyncStatus.partial
        : OfflineSyncStatus.synced;
    return OfflineSyncResult(status, sent: sent, failed: failed);
  }

  /// A refresh is refused while another postpone of the deck is queued.
  Future<void> _reportSettled() async {
    final postponed = {
      for (final op in await _store.getOperations())
        if (op.type == StudySyncType.postpone) op.deckId,
    };
    for (final deck in await _store.getDecks()) {
      if (deck.cardsRefreshDue == 0 || postponed.contains(deck.id)) continue;
      unawaited(_onPostponeSettled?.call(deck.id));
    }
  }

  Future<_OpOutcome> _process(
    StudySyncOperation op,
    int now,
    Map<String, Future<List<OfflineCard>?>> serverCards,
    bool Function() isStopped, {
    required bool isEarly,
  }) async {
    if (op.maybeApplied) {
      // Resending without knowing the server state could count it twice.
      final bool? applied;
      try {
        applied = await _appliedOnServer(op, serverCards);
      } on StudySyncUnauthorizedException {
        return _OpOutcome.unauthorized;
      }
      if (applied == null) return _OpOutcome.retry;
      if (applied) return _OpOutcome.sent;
      if (isStopped()) return _OpOutcome.retry;
    }
    final isPostpone = op.type == StudySyncType.postpone;
    final result = isPostpone
        ? await _remote.postpone(op.deckId, op.toBody())
        : await _remote.patchCard(
            op.deckId,
            op.toBody(),
            operationId: op.operationId,
          );
    if (result.isSuccess) {
      if (isPostpone) {
        // Saved first, so that a failed refresh or a restart does not lose it.
        await _store.updateDeck(
          op.deckId,
          (d) => d?.copyWith(cardsRefreshDue: op.sequence),
        );
      } else {
        await _confirmCard(op, result.data ?? const {});
      }
      await _store.removeOperation(op.operationId);
      return _OpOutcome.sent;
    }
    switch (result.httpStatus) {
      case 401:
        return _OpOutcome.unauthorized;
      // Applied before (409 after a lost response) or not possible any more.
      // Either way the server's schedule counts.
      case 400 || 403 || 404 || 409 when isPostpone && result.isApiError:
        await _markOutdated(op);
        await _store.removeOperation(op.operationId);
        return _OpOutcome.removed;
      // 400 (rejected body) and 403 (not the deck's owner any more) are
      // permanent; retrying cannot succeed.
      case 400 || 403:
        await _store.updateOperation(
          op.copyWith(
            status: StudySyncStatus.failed,
            lastError: result.message ?? 'HTTP ${result.httpStatus}',
          ),
        );
        return _OpOutcome.failed;
      case 404 when result.isApiError:
        await _store.removeOperation(op.operationId);
        await _store.deleteCard(op.deckId, op.cardId);
        return _OpOutcome.removed;
    }
    final offline = result.httpStatus == null;
    final attempts = op.attempts + 1;
    final httpAttempts = op.httpAttempts + (offline ? 0 : 1);
    final lastError =
        result.message ??
        (offline ? 'network error' : 'HTTP ${result.httpStatus}');
    final maybeApplied =
        (offline || _gatewayStatuses.contains(result.httpStatus)) &&
            op.type == StudySyncType.review
        ? true
        : null;
    if (isEarly) {
      await _store.updateOperation(
        op.copyWith(lastError: lastError, maybeApplied: maybeApplied),
      );
      return offline ? _OpOutcome.offline : _OpOutcome.retry;
    }
    if (httpAttempts >= maxHttpAttempts) {
      await _store.updateOperation(
        op.copyWith(
          attempts: attempts,
          httpAttempts: httpAttempts,
          status: StudySyncStatus.failed,
          lastError: lastError,
        ),
      );
      return _OpOutcome.failed;
    }
    await _store.updateOperation(
      op.copyWith(
        attempts: attempts,
        httpAttempts: httpAttempts,
        nextRetryAt:
            now + backoffSeconds[min(attempts - 1, backoffSeconds.length - 1)],
        lastError: lastError,
        maybeApplied: maybeApplied,
      ),
    );
    return offline ? _OpOutcome.offline : _OpOutcome.retry;
  }

  Future<void> _markOutdated(StudySyncOperation op) => _store.updateDeck(
    op.deckId,
    (d) => d?.copyWith(cardsOutdated: true, cardsRefreshDue: op.sequence),
  );

  /// The server ignores `Idempotency-Key`, so resending a review it already
  /// applied would count it twice. Confirms the op from the server card when
  /// its schedule is exactly the reviewed one. Null when the server cards
  /// could not be read, so the state is unknown; throws
  /// [StudySyncUnauthorizedException] on HTTP 401.
  Future<bool?> _appliedOnServer(
    StudySyncOperation op,
    Map<String, Future<List<OfflineCard>?>> serverCards,
  ) async {
    final cards = await (serverCards[op.deckId] ??= _remote.fetchCards(
      op.deckId,
    ));
    if (cards == null) return null;
    final server = cards.where((c) => c.id == op.cardId).firstOrNull;
    final lastReview = op.lastReview;
    if (server == null ||
        lastReview == null ||
        server.lastReview != lastReview ||
        server.dueDate != lastReview + (op.interval ?? 0)) {
      return false;
    }
    await _confirmCard(op, {
      'last_review': server.lastReview,
      'due_date': server.dueDate,
    });
    await _store.removeOperation(op.operationId);
    return true;
  }

  /// In one step, so that a postpone or review made meanwhile is not undone.
  Future<void> _confirmCard(StudySyncOperation op, Map<String, dynamic> data) =>
      _store.updateCard(op.deckId, op.cardId, (card, queued) {
        final others = queued.where((o) => o.operationId != op.operationId);
        // Newer local changes to this card are still queued (possibly added
        // during this flush); keep them.
        if (others.any((o) => o.cardId == op.cardId)) return null;
        // The card was moved since; the server learns of that next.
        if (others.any((o) => o.type == StudySyncType.postpone)) {
          return card.copyWith(dirty: false);
        }
        return op.type == StudySyncType.review
            ? card.copyWith(
                lastReview: (data['last_review'] as num?)?.toInt(),
                dueDate: (data['due_date'] as num?)?.toInt(),
                dirty: false,
              )
            : card.copyWith(
                hidden: data['hidden_status'] as bool? ?? op.hidden,
                dirty: false,
              );
      });

  /// Returns false when the counters could not be read (retried next flush).
  /// Throws [StudySyncUnauthorizedException] on HTTP 401.
  Future<bool> _refreshDeckCounts(String deckId, int now) async {
    final counts = await _remote.fetchDeckCounts(deckId);
    if (counts == null) return false;
    await _store.updateDeck(
      deckId,
      (deck) => deck?.copyWith(
        totalReviews: counts.totalReviews,
        totalReviewsToday: counts.totalReviewsToday,
        lastSyncedAt: now,
      ),
    );
    return true;
  }
}
