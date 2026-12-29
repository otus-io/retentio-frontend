import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/features/deck_study/data/postpone_prompt_log.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/features/deck_study/domain/usecases/delete_study_card_usecase.dart';
import 'package:retentio/features/deck_study/domain/usecases/get_next_due_card_usecase.dart';
import 'package:retentio/features/deck_study/domain/usecases/load_deck_tags_usecase.dart';
import 'package:retentio/features/deck_study/domain/usecases/postpone_reviews_usecase.dart';
import 'package:retentio/features/deck_study/domain/usecases/submit_card_review_usecase.dart';
import 'package:retentio/features/deck_study/domain/value_objects/review_interval_range.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_event.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_state.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/utils/audio_cache_utils.dart';
import 'package:retentio/utils/log.dart';
import 'package:retentio/utils/natural_sort.dart';

class DeckStudyBloc extends Cubit<DeckStudyState> {
  DeckStudyBloc({
    required String deckId,
    required GetNextDueCardUseCase getNextDueCardUseCase,
    required SubmitCardReviewUseCase submitCardReviewUseCase,
    required DeleteStudyCardUseCase deleteStudyCardUseCase,
    required LoadDeckTagsUseCase loadDeckTagsUseCase,
    required PostponeReviewsUseCase postponeReviewsUseCase,
    PostponePromptLog postponePromptLog = const PostponePromptLog(),
    DateTime Function()? now,
  }) : _getNextDueCardUseCase = getNextDueCardUseCase,
       _submitCardReviewUseCase = submitCardReviewUseCase,
       _deleteStudyCardUseCase = deleteStudyCardUseCase,
       _loadDeckTagsUseCase = loadDeckTagsUseCase,
       _postponeReviewsUseCase = postponeReviewsUseCase,
       _postponePromptLog = postponePromptLog,
       _now = now ?? DateTime.now,
       super(DeckStudyState(deckId: deckId)) {
    _eventSubscription = _eventController.stream
        .asyncMap(_onEvent)
        .listen(null);
  }

  final GetNextDueCardUseCase _getNextDueCardUseCase;
  final SubmitCardReviewUseCase _submitCardReviewUseCase;
  final DeleteStudyCardUseCase _deleteStudyCardUseCase;
  final LoadDeckTagsUseCase _loadDeckTagsUseCase;
  final PostponeReviewsUseCase _postponeReviewsUseCase;
  final PostponePromptLog _postponePromptLog;
  final DateTime Function() _now;

  /// The first card waits at most this long for the postpone preview.
  static const postponePreviewTimeout = Duration(seconds: 10);

  /// Latest review of the deck (Unix seconds) as far as this screen knows.
  int? _latestReview;

  /// Local day on which the card was last loaded after a break. Returning
  /// again that day keeps the card on screen.
  String? _breakCheckedOn;

  /// The prompt was suggested but could not be offered, e.g. offline, so the
  /// next return tries again.
  bool _offerPending = false;

  /// The next card load that succeeds offers the prompt: the first one, and
  /// the one after a break or a refused postpone.
  bool _offerOnLoad = true;

  /// Latest review the deck has if the postpone refused last was applied
  /// before, e.g. when its response was lost.
  int? _refusedLatestReview;

  /// A postpone request failed without telling whether it was applied.
  bool _postponeUnconfirmed = false;

  /// Card loads so far: a lookahead requested before the last one is outdated.
  int _loads = 0;

  final StreamController<DeckStudyEvent> _eventController =
      StreamController<DeckStudyEvent>();
  late final StreamSubscription<void> _eventSubscription;

  bool _isClosed = false;

  void add(DeckStudyEvent event) {
    if (_isClosed) {
      return;
    }
    _eventController.add(event);
  }

  Future<void> _onEvent(DeckStudyEvent event) async {
    if (event is DeckStudyStarted) {
      unawaited(_loadDeckTagsInBackground());
      await _loadCard(resetProgress: false, offerPostpone: true);
      return;
    }
    if (event is DeckStudyReturned) {
      await _handleReturned();
      return;
    }
    if (event is DeckStudyPostponeRequested) {
      await _handlePostpone(event.steps);
      return;
    }
    if (event is DeckStudyPostponeDeclined) {
      await _handlePostponeDeclined();
      return;
    }
    if (event is DeckStudyTagFilterChanged) {
      await _handleTagFilterChanged(event.tagId);
      return;
    }
    if (event is DeckStudyIntervalSelected) {
      if (!_isCurrent(event.cardId)) return;
      // A zero-width range gives the slider max = min + 1; never store more than the range allows.
      final interval = event.intervalSeconds
          .clamp(state.minInterval, state.maxInterval)
          .toDouble();
      _emit(state.copyWith(selectedInterval: interval));
      return;
    }
    if (event is DeckStudyReviewAgainRequested) {
      await _handleReviewAgain();
      return;
    }
    if (event is DeckStudyReloadRequested) {
      await _handleReload();
      return;
    }
    if (event is DeckStudyLocalCopyResynced) {
      await _loadCard(resetProgress: false);
      return;
    }
    if (event is DeckStudyNextCardRequested) {
      // Answering would end the break before the prompt is answered.
      if (state.postponePreview != null) return;
      // Events queue behind a running load, which may bring another card.
      if (!_isCurrent(event.cardId)) return;
      await _handleNextCard(event.hideCurrentCard);
      return;
    }
    if (event is DeckStudyDeleteCurrentCardRequested) {
      await _handleDeleteCurrentCard();
    }
  }

  bool _isCurrent(String? cardId) =>
      cardId == null || cardId == state.cardDetail?.card.id;

  Future<void> _handleTagFilterChanged(String? tagId) async {
    _emit(
      state.copyWith(
        activeTagId: tagId,
        clearActiveTagId: tagId == null,
        cardsStudied: 0,
        resetCardDetail: true,
        clearPrefetchedCard: true,
        clearRefreshedCardsCount: true,
        clearRefreshedDueCardsCount: true,
        clearSessionDueTarget: true,
      ),
    );
    await _loadCard(resetProgress: false);
  }

  Future<void> _handleReviewAgain() async {
    _emit(
      state.copyWith(
        loadingPhase: DeckStudyLoadingPhase.initial,
        isHide: false,
        cardsStudied: 0,
        isLoading: true,
        resetCardDetail: true,
        clearPrefetchedCard: true,
        clearRefreshedCardsCount: true,
        clearRefreshedDueCardsCount: true,
        clearSessionDueTarget: true,
      ),
    );
    await _loadCard(resetProgress: false);
  }

  Future<void> _handleReload() async {
    // Caught-up/empty sessions reset counters so newly added cards show.
    final wasCaughtUp = state.cardDetail == null && !state.loadFailed;
    if (wasCaughtUp) {
      _emit(
        state.copyWith(
          clearRefreshedCardsCount: true,
          clearRefreshedDueCardsCount: true,
          clearSessionDueTarget: true,
        ),
      );
    }
    await _loadCard(resetProgress: wasCaughtUp);
    unawaited(_resyncInBackground());
  }

  /// A local copy picks up the edit only after a re-download, which can take
  /// long; the card shows at once and is redrawn when the copy is fresh.
  Future<void> _resyncInBackground() async {
    try {
      if (await _getNextDueCardUseCase.resyncLocalCopy(state.deckId)) {
        add(const DeckStudyLocalCopyResynced());
      }
    } catch (_) {
      // The local copy stays as it was; the next refresh retries.
    }
  }

  Future<void> _handleNextCard(bool hideCurrentCard) async {
    final cardId = state.cardDetail?.card.id;
    if (cardId == null || cardId.isEmpty) {
      await _loadCard(resetProgress: false);
      return;
    }

    _emit(
      state.copyWith(
        loadingPhase: DeckStudyLoadingPhase.initial,
        isHide: hideCurrentCard,
        clearErrorMessage: true,
      ),
    );

    final deckId = state.deckId;
    bool success;
    try {
      success = hideCurrentCard
          ? await _submitCardReviewUseCase.hide(deckId: deckId, cardId: cardId)
          : await _submitCardReviewUseCase.review(
              deckId: deckId,
              cardId: cardId,
              intervalSeconds: state.selectedInterval.round(),
              lastReviewSeconds: DateTime.now().millisecondsSinceEpoch ~/ 1000,
            );
    } catch (e, s) {
      logger.e('card submit failed: $e', stackTrace: s);
      success = false;
    }

    if (!success) {
      _emit(
        state.copyWith(
          loadingPhase: DeckStudyLoadingPhase.error,
          errorMessage: 'submit_card_failed',
        ),
      );
      return;
    }

    if (!hideCurrentCard) _latestReview = _nowSec();
    if (await _promotePrefetchedCard(cardId)) {
      return;
    }

    await _loadCard(
      resetProgress: false,
      cardsStudiedOverride: state.cardsStudied + 1,
    );
  }

  /// Shows the prefetched card at once and refills the lookahead in the
  /// background. Returns false when there is no usable card to promote, also
  /// when a sync changed the schedule after it was prefetched.
  Future<bool> _promotePrefetchedCard(String reviewedCardId) async {
    final prefetched = state.prefetchedCard;
    if (prefetched == null || prefetched.card.id == reviewedCardId) {
      return false;
    }
    try {
      if (!await _getNextDueCardUseCase.isCardCurrent(
        state.deckId,
        prefetched.card,
      )) {
        return false;
      }
    } catch (e) {
      logger.w('prefetched card not checked: $e');
      return false;
    }
    _emit(
      _stateWithCard(
        state.copyWith(
          cardsStudied: state.cardsStudied + 1,
          clearPrefetchedCard: true,
        ),
        prefetched,
      ),
    );
    unawaited(
      _refillLookahead(cardId: prefetched.card.id, tagId: state.activeTagId),
    );
    return true;
  }

  Future<void> _handleDeleteCurrentCard() async {
    final cardId = state.cardDetail?.card.id;
    if (cardId == null || cardId.isEmpty) {
      return;
    }

    final success = await _deleteStudyCardUseCase(
      deckId: state.deckId,
      cardId: cardId,
    );
    if (!success) {
      _emit(
        state.copyWith(
          loadingPhase: DeckStudyLoadingPhase.error,
          errorMessage: 'delete_card_failed',
        ),
      );
      return;
    }

    await _loadCard(resetProgress: false);
  }

  int _nowSec() => _now().millisecondsSinceEpoch ~/ 1000;

  /// After a break the card on screen may be outdated, and answering it would
  /// end the break before the prompt appears, so it is requested again first.
  /// When that fails, the old card is replaced by the retry screen.
  Future<void> _handleReturned() async {
    if (!isPostponeBreak(_latestReview, _nowSec())) return;
    if (_breakCheckedOn == PostponePromptLog.localDay(_now())) {
      if (_offerPending) {
        final preview = await _postponePreview(suggested: true);
        _emit(state.copyWith(postponePreview: preview));
      }
      return;
    }
    _emit(state.copyWith(isLoading: true));
    final result = await _fetchCard();
    _offerOnLoad = true;
    // Days have passed, so this is a new session.
    _emit(
      state.copyWith(
        cardsStudied: 0,
        clearRefreshedCardsCount: true,
        clearRefreshedDueCardsCount: true,
        clearSessionDueTarget: true,
      ),
    );
    await _showResult(result, offerPostpone: true);
  }

  Future<void> _handlePostpone(int steps) async {
    final preview = state.postponePreview;
    if (preview == null) return;
    _emit(state.copyWith(isLoading: true, clearErrorMessage: true));
    PostponeOutcome outcome;
    try {
      outcome = await _postponeReviewsUseCase(
        deckId: state.deckId,
        steps: steps,
        latestReview: preview.latestReview,
      );
    } catch (e, s) {
      logger.e('postpone failed: $e', stackTrace: s);
      outcome = PostponeOutcome.failed;
    }
    if (outcome == PostponeOutcome.failed) {
      _postponeUnconfirmed = true;
      _emit(state.copyWith(isLoading: false, errorMessage: 'postpone_failed'));
      return;
    }
    final isConflict = outcome == PostponeOutcome.conflict;
    if (isConflict) {
      _refusedLatestReview = preview.latestReview + steps * postponeStepSec;
    }
    await _reloadAfterPostpone(isAnswered: !isConflict);
  }

  Future<void> _handlePostponeDeclined() async {
    if (state.postponePreview == null) return;
    if (_postponeUnconfirmed) {
      await _reloadAfterPostpone();
      return;
    }
    _emit(state.copyWith(clearPostponePreview: true));
    await _recordAnswer();
  }

  Future<void> _recordAnswer() async {
    try {
      await _postponePromptLog.recordAnswer(state.deckId, _now());
    } catch (e) {
      logger.w('postpone answer not saved: $e');
    }
  }

  /// The due pile changed, so the session starts over with fresh counts. When
  /// not [isAnswered], the prompt is offered again if it still applies.
  Future<void> _reloadAfterPostpone({bool isAnswered = true}) async {
    _postponeUnconfirmed = false;
    _emit(
      state.copyWith(
        isLoading: true,
        resetCardDetail: true,
        clearPostponePreview: true,
        clearPrefetchedCard: true,
        clearRefreshedCardsCount: true,
        clearRefreshedDueCardsCount: true,
        clearSessionDueTarget: true,
      ),
    );
    if (isAnswered) {
      await _recordAnswer();
    } else {
      _offerOnLoad = true;
    }
    await _loadCard(resetProgress: true);
  }

  /// Preview for the postpone prompt, or null when it should not show. Any
  /// error only skips the prompt.
  Future<PostponePreview?> _postponePreview({required bool suggested}) async {
    _offerPending = false;
    if (!suggested) return null;
    final deckId = state.deckId;
    try {
      if (await _postponePromptLog.isAnswered(deckId, _now())) return null;
      final preview = await _postponeReviewsUseCase
          .preview(deckId)
          .timeout(postponePreviewTimeout);
      _offerPending = preview == null;
      return preview;
    } catch (e) {
      logger.w('postpone preview failed: $e');
      _offerPending = true;
      return null;
    }
  }

  Future<void> _loadCard({
    required bool resetProgress,
    int? cardsStudiedOverride,
    bool offerPostpone = false,
  }) async {
    _emit(
      state.copyWith(
        isLoading: true,
        loadingPhase: DeckStudyLoadingPhase.loading,
        cardsStudied:
            cardsStudiedOverride ?? (resetProgress ? 0 : state.cardsStudied),
        clearErrorMessage: true,
        needsDownload: false,
        loadFailed: false,
        localCopyOutdated: false,
      ),
    );
    await _showResult(
      await _fetchCard(),
      // An edit made while the prompt is open can change what it offers.
      offerPostpone:
          offerPostpone || _offerOnLoad || state.postponePreview != null,
    );
  }

  Future<DeckStudyLoadResult> _fetchCard() async {
    _loads++;
    try {
      return await _getNextDueCardUseCase(
        deckId: state.deckId,
        tagId: state.activeTagId,
      );
    } catch (e, s) {
      // A downloaded deck's local store can throw; don't leave the spinner up.
      logger.e('card load failed: $e', stackTrace: s);
      return const DeckStudyLoadResult(cardDetail: null, loadFailed: true);
    }
  }

  Future<void> _showResult(
    DeckStudyLoadResult result, {
    required bool offerPostpone,
  }) async {
    _latestReview = result.latestReview ?? _latestReview;
    var wasApplied = false;
    if (!result.loadFailed &&
        !result.needsDownload &&
        !result.localCopyOutdated) {
      _offerOnLoad = false;
      if (_refusedLatestReview case final refused?) {
        _refusedLatestReview = null;
        wasApplied = result.latestReview == refused;
        if (wasApplied) await _recordAnswer();
      }
    }
    if (offerPostpone) {
      if (isPostponeBreak(result.latestReview, _nowSec())) {
        _breakCheckedOn = PostponePromptLog.localDay(_now());
      }
      final preview = await _postponePreview(
        suggested: result.postponeSuggested && !wasApplied,
      );
      _emit(
        state.copyWith(
          postponePreview: preview,
          clearPostponePreview: preview == null,
        ),
      );
    }
    final detail = result.cardDetail;

    if (detail != null) {
      _emit(
        _stateWithCard(
          _withLookahead(
            _withRefreshedCounts(state, result),
            result.nextCardDetail,
          ),
          detail,
        ),
      );
      return;
    }

    _emit(
      _withRefreshedCounts(state, result).copyWith(
        resetCardDetail: true,
        needsDownload: result.needsDownload,
        loadFailed: result.loadFailed,
        localCopyOutdated: result.localCopyOutdated,
        clearPrefetchedCard: true,
        isLoading: false,
        isHide: false,
        loadingPhase: DeckStudyLoadingPhase.loaded,
        minInterval: 0,
        maxInterval: 0,
        midInterval: 0,
        selectedInterval: 0,
      ),
    );
  }

  /// Refreshes counts and the lookahead after a prefetched card was promoted,
  /// so the visible card never waits on this request.
  Future<void> _refillLookahead({
    required String cardId,
    required String? tagId,
  }) async {
    final loads = _loads;
    final DeckStudyLoadResult result;
    try {
      result = await _getNextDueCardUseCase(deckId: state.deckId, tagId: tagId);
    } catch (_) {
      return;
    }

    // Drop stale refills: the user may have advanced or changed filter, or the
    // card was loaded again meanwhile.
    if (loads != _loads ||
        state.cardDetail?.card.id != cardId ||
        state.activeTagId != tagId) {
      return;
    }
    _latestReview = result.latestReview ?? _latestReview;

    // A failed or empty refill teaches us nothing while a card is on screen;
    // keep the current counts and let the next advance load synchronously.
    final serverCard = result.cardDetail;
    if (serverCard == null) {
      return;
    }

    // When the server now ranks another card first, keep the visible card and
    // queue that card next instead of swapping content under the user.
    final lookahead = serverCard.card.id != cardId
        ? serverCard
        : result.nextCardDetail;

    _emit(_withLookahead(_withRefreshedCounts(state, result), lookahead));
  }

  DeckStudyState _withRefreshedCounts(
    DeckStudyState base,
    DeckStudyLoadResult result,
  ) {
    return base.copyWith(
      clearRefreshedCardsCount:
          base.activeTagId == null && result.refreshedCardsCount == null,
      refreshedCardsCount: base.activeTagId != null
          ? (result.refreshedCardsCount ?? base.refreshedCardsCount)
          : result.refreshedCardsCount,
      refreshedDueCardsCount:
          result.refreshedDueCardsCount ?? base.refreshedDueCardsCount,
      // Option A: freeze due target at first known value for this session.
      sessionDueTarget:
          base.sessionDueTarget ??
          result.refreshedDueCardsCount ??
          base.refreshedDueCardsCount,
    );
  }

  DeckStudyState _withLookahead(DeckStudyState base, CardDetail? lookahead) {
    if (lookahead != null) {
      // Warm the audio cache so the next card plays without waiting on download.
      unawaited(prefetchCardAudio(lookahead.card));
    }
    return base.copyWith(
      prefetchedCard: lookahead,
      clearPrefetchedCard: lookahead == null,
    );
  }

  DeckStudyState _stateWithCard(DeckStudyState base, CardDetail detail) {
    // Warm cache for the visible card too (first open has no prior lookahead).
    unawaited(prefetchCardAudio(detail.card));
    final nowSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    final interval = ReviewIntervalRange.fromTimestamps(
      nowSec: nowSec,
      lastReview: detail.card.lastReview,
      dueDate: detail.card.dueDate,
    );
    return base.copyWith(
      cardDetail: detail,
      isLoading: false,
      isHide: false,
      loadingPhase: DeckStudyLoadingPhase.loaded,
      minInterval: interval.minInterval,
      maxInterval: interval.maxInterval,
      midInterval: interval.midInterval,
      selectedInterval: interval.midInterval,
    );
  }

  Future<void> _loadDeckTagsInBackground() async {
    try {
      final tags = await _loadDeckTagsUseCase(deckId: state.deckId);
      if (tags.isNotEmpty) {
        // The API and offline copies list tags by id.
        final sorted = sortedNaturally(tags, (tag) => tag.name);
        _emit(state.copyWith(deckTags: sorted));
      }
    } catch (_) {
      // Keep tag preload best-effort so it never bubbles as an uncaught future.
    }
  }

  void _emit(DeckStudyState nextState) {
    if (_isClosed) {
      return;
    }
    emit(nextState);
  }

  @override
  Future<void> close() async {
    if (_isClosed) {
      return;
    }
    _isClosed = true;
    await _eventSubscription.cancel();
    await _eventController.close();
    await super.close();
  }
}
