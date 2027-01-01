import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/features/deck_study/data/daily_log.dart';
import 'package:retentio/features/deck_study/data/postpone_prompt_log.dart';
import 'package:retentio/features/deck_study/data/recent_review_log.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/entities/recent_review.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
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
import 'package:retentio/models/tag.dart';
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
    DailyLog celebrationLog = const DailyLog('study_celebrated'),
    RecentReviewLog recentReviewLog = const RecentReviewLog(),
    DateTime Function()? now,
  }) : _getNextDueCardUseCase = getNextDueCardUseCase,
       _submitCardReviewUseCase = submitCardReviewUseCase,
       _deleteStudyCardUseCase = deleteStudyCardUseCase,
       _loadDeckTagsUseCase = loadDeckTagsUseCase,
       _postponeReviewsUseCase = postponeReviewsUseCase,
       _postponePromptLog = postponePromptLog,
       _celebrationLog = celebrationLog,
       _recentReviewLog = recentReviewLog,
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
  final DailyLog _celebrationLog;
  final RecentReviewLog _recentReviewLog;
  final DateTime Function() _now;

  /// Being away this long ends studying more.
  static const studyMoreAwayLimit = Duration(hours: 12);

  /// When the app was last left with this screen open.
  DateTime? _leftAt;

  /// When the countdown of [DeckStudyState.done] was right.
  late DateTime _doneAt;

  /// Updates of [DeckStudyState.done] so far, see [StudyDone.load].
  int _doneUpdates = 0;

  /// A due card was reviewed since the user last went to the due cards.
  bool _hasReviewedDue = false;

  /// Cards reviewed since [StudyMode.again] was chosen.
  final Set<String> _reviewedAgain = {};

  /// The first card waits at most this long for the postpone preview.
  static const postponePreviewTimeout = Duration(seconds: 10);

  /// Latest review of the deck (Unix seconds) as far as this screen knows.
  int? _latestReview;

  /// Last successful card load that could offer the prompt (Unix seconds).
  /// Stands in for [_latestReview] in a deck never reviewed.
  int? _loadedAt;

  /// Local day on which the card was last loaded after a break. Returning
  /// again that day keeps the card on screen.
  String? _breakCheckedOn;

  /// The prompt was suggested but could not be offered, e.g. offline, so the
  /// next return tries again.
  bool _offerPending = false;

  /// The next card load that succeeds offers the prompt: the first one, and
  /// the one after a break or a refused postpone.
  bool _offerOnLoad = true;

  /// The postpone refused last, which may have been applied before, e.g. when
  /// its response was lost.
  ({PostponePreview preview, int steps})? _refused;

  /// A postpone request failed without telling whether it was applied.
  bool _postponeUnconfirmed = false;

  /// Card loads so far: a lookahead requested before the last one is outdated.
  int _loads = 0;

  /// Tag loads so far, and the latest one shown: an older answer is outdated.
  int _tagLoads = 0;
  int _tagLoadShown = 0;

  /// Tags that were listed and are not anymore.
  final Set<String> _removedTagIds = {};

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

  /// The app became inactive. Not an event: the app may be suspended before the
  /// queue gets to it.
  void markLeft() => _leftAt = _now();

  /// The app is active again. The time away is taken now: the event may wait
  /// behind a slow request while the user leaves again.
  void markReturned() {
    final leftAt = _leftAt;
    add(
      DeckStudyReturned(
        away: leftAt == null ? Duration.zero : _now().difference(leftAt),
      ),
    );
  }

  Future<void> _onEvent(DeckStudyEvent event) async {
    if (event is DeckStudyStarted) {
      unawaited(_loadDeckTagsInBackground());
      await _loadCard(resetProgress: false, offerPostpone: true);
      return;
    }
    if (event is DeckStudyReturned) {
      await _handleReturned(event.away);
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
    if (event is DeckStudyActiveTagRemoved) {
      // Meanwhile another tag may be picked, or this one be back.
      if (state.activeTagId != event.tagId ||
          !_removedTagIds.contains(event.tagId)) {
        return;
      }
      _emit(state.copyWith(clearActiveTagId: true));
      await _startStudy(StudyMode.due, offerPostpone: false);
      return;
    }
    if (event is DeckStudyTagFilterChanged) {
      // The tag may be removed while the pick waits behind a slow request.
      if (_removedTagIds.contains(event.tagId)) return;
      _emit(
        state.copyWith(
          activeTagId: event.tagId,
          clearActiveTagId: event.tagId == null,
        ),
      );
      await _startStudy(StudyMode.due, offerPostpone: false);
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
    if (event is DeckStudyDueRequested) {
      await _startStudy(StudyMode.due);
      return;
    }
    if (event is DeckStudyMoreRequested) {
      // A second tap must not start over.
      final done = state.done;
      if (done == null) return;
      final isAgain = event.mode == StudyMode.again;
      await _startStudy(
        event.mode,
        batchSize: isAgain ? done.more.seen : event.batchSize,
      );
      return;
    }
    if (event is DeckStudyTagsRequested) {
      unawaited(_refreshDeckTags());
      return;
    }
    if (event is DeckStudyCardChanged) {
      await _handleCardChanged(event.cardId);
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
    if (event is DeckStudyDeleteCardRequested) {
      await _handleDeleteCard(event.cardId, event.card);
    }
  }

  bool _isCurrent(String? cardId) =>
      cardId == null || cardId == state.cardDetail?.card.id;

  /// Shows the cards of [mode] from the start: every change of mode or tag
  /// drops the cards on hand and starts new counts.
  Future<void> _startStudy(
    StudyMode mode, {
    int batchSize = 0,
    bool offerPostpone = true,
  }) async {
    final offer = offerPostpone || state.postponePreview != null;
    _hasReviewedDue = false;
    _reviewedAgain.clear();
    _emit(_restarted(state, mode: mode, batchSize: batchSize));
    await _loadCard(resetProgress: true, offerPostpone: offer);
  }

  static DeckStudyState _restarted(
    DeckStudyState base, {
    StudyMode mode = StudyMode.due,
    int batchSize = 0,
  }) => base.copyWith(
    mode: mode,
    batchSize: batchSize,
    batchReviewed: 0,
    clearDone: true,
    isLoading: true,
    resetCardDetail: true,
    clearPostponePreview: true,
    clearPrefetchedCard: true,
    clearRefreshedCardsCount: true,
    clearRefreshedDueCardsCount: true,
    clearSessionDueTarget: true,
  );

  /// The card on screen stays unless it is the changed one. The next card may
  /// have been loaded before the change, so it is loaded again.
  Future<void> _handleCardChanged(String cardId) async {
    _loads++;
    _emit(state.copyWith(clearPrefetchedCard: true));
    final current = state.cardDetail?.card.id;
    // Also behind the postpone prompt: declining it shows this card again.
    if (current == cardId) {
      await _loadCard(resetProgress: false);
      return;
    }
    // Behind the postpone prompt, the next card is loaded when it is needed.
    if (state.postponePreview != null) return;
    if (current == null) {
      await _startStudy(StudyMode.due);
      return;
    }
    unawaited(_refillLookahead(cardId: current, tagId: state.activeTagId));
  }

  Future<void> _handleReload() async {
    // An edit may have added or renamed a tag.
    unawaited(_refreshDeckTags());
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
    final card = state.cardDetail?.card;
    final cardId = card?.id;
    if (card == null || cardId == null || cardId.isEmpty) {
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
    final review = RecentReview(
      cardId: cardId,
      reviewedAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      interval: state.selectedInterval.round(),
      lastReviewBefore: card.lastReview,
      dueDateBefore: card.dueDate,
    );
    bool success;
    try {
      success = hideCurrentCard
          ? await _submitCardReviewUseCase.hide(deckId: deckId, cardId: cardId)
          : await _submitCardReviewUseCase.review(
              deckId: deckId,
              cardId: cardId,
              intervalSeconds: review.interval,
              lastReviewSeconds: review.reviewedAt,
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

    _countAgain(card, isRemoved: hideCurrentCard);
    if (!hideCurrentCard) {
      unawaited(_logReview(review));
      // The break is over, so there is nothing left to offer.
      _offerPending = false;
      _latestReview = _nowSec();
      if (state.mode == StudyMode.due) _hasReviewedDue = true;
      if (state.mode == StudyMode.unseen) {
        final reviewed = state.batchReviewed + 1;
        if (reviewed >= state.batchSize) {
          await _startStudy(StudyMode.due);
          return;
        }
        _emit(state.copyWith(batchReviewed: reviewed));
      }
    }
    if (await _promotePrefetchedCard(cardId)) {
      return;
    }

    await _loadCard(
      resetProgress: false,
      cardsStudiedOverride: state.cardsStudied + 1,
    );
  }

  Future<void> _logReview(RecentReview review) async {
    try {
      await _recentReviewLog.add(state.deckId, review);
    } catch (e) {
      logger.w('recent review not saved: $e');
    }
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

  /// Counts each card once. A card never reviewed was not in the total, so
  /// reviewing it adds it.
  void _countAgain(Card card, {required bool isRemoved}) {
    if (state.mode != StudyMode.again) return;
    final wasUnseen = card.dueDate - card.lastReview == 1;
    if (isRemoved) {
      _reviewedAgain.remove(card.id);
    } else {
      _reviewedAgain.add(card.id);
    }
    final change = switch ((wasUnseen, isRemoved)) {
      (true, false) => 1,
      (false, true) => -1,
      _ => 0,
    };
    _emit(
      state.copyWith(
        batchSize: state.batchSize + change,
        batchReviewed: _reviewedAgain.length,
      ),
    );
  }

  Future<void> _handleDeleteCard(String cardId, Card? requested) async {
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

    final shownCard = state.cardDetail?.card;
    final card = requested ?? (shownCard?.id == cardId ? shownCard : null);
    if (card != null) _countAgain(card, isRemoved: true);
    await _loadCard(resetProgress: false);
  }

  int _nowSec() => _now().millisecondsSinceEpoch ~/ 1000;

  /// Same card still on screen, with the schedule the last load showed.
  bool _sameShownCard(CardDetail? shown, CardDetail? fetched) {
    if (shown == null || fetched == null) return false;
    final a = shown.card;
    final b = fetched.card;
    return a.id == b.id &&
        a.factId == b.factId &&
        a.dueDate == b.dueDate &&
        a.lastReview == b.lastReview &&
        a.hidden == b.hidden;
  }

  /// After a break the card on screen may be outdated, and answering it would
  /// end the break before the prompt appears, so it is requested again first.
  /// When that fails, the old card is replaced by the retry screen.
  Future<void> _handleReturned(Duration away) async {
    if (state.mode != StudyMode.due) {
      if (away >= studyMoreAwayLimit) await _startStudy(StudyMode.due);
      return;
    }
    if (state.done != null && state.postponePreview == null) {
      // In the background: the choices on the screen stay usable.
      unawaited(_refreshDone());
      return;
    }
    if (!isPostponeBreak(_latestReview ?? _loadedAt, _nowSec()) ||
        _breakCheckedOn == PostponePromptLog.localDay(_now())) {
      if (_offerPending) {
        // Without a spinner, which would hide the card and turn it back to the
        // front. Answers wait behind this event.
        // Another device may have reviewed, so ask whether a prompt still
        // applies instead of forcing the earlier suggestion.
        final result = await _fetchCard();
        // A failed reload is not a refusal: keep the offer for the next return,
        // and the card, unless its local copy is outdated.
        if (!result.isKnown) {
          if (state.cardDetail != null && !result.localCopyOutdated) return;
          await _showResult(result, offerPostpone: false);
          return;
        }
        // Another device may have reviewed, removed or rescheduled the card.
        if (!_sameShownCard(state.cardDetail, result.cardDetail)) {
          await _showResult(result, offerPostpone: true);
          return;
        }
        _latestReview = result.latestReview ?? _latestReview;
        if (!result.postponeSuggested) _refused = null;
        final preview = await _postponePreview(
          suggested: result.postponeSuggested,
        );
        _emit(
          _withLookahead(
            _withRefreshedCounts(state, result),
            result.nextCardDetail,
          ).copyWith(
            // The content may have been edited. The chosen interval stays.
            cardDetail: result.cardDetail,
            postponePreview: preview,
            clearPostponePreview: preview == null,
          ),
        );
      }
      return;
    }
    _emit(state.copyWith(isLoading: true));
    final result = await _fetchCard();
    _offerOnLoad = true;
    _hasReviewedDue = false;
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

  /// Updates the done screen after the app was away. On a failure, or when the
  /// user has moved on, only the countdown changes.
  Future<void> _refreshDone() async {
    final fetch = _fetchCard();
    final loads = _loads;
    _correctCountdown();
    final result = await fetch;
    if (!result.isKnown || loads != _loads) return;
    final preview = await _postponePreview(suggested: result.postponeSuggested);
    final done = state.done;
    if (done == null || loads != _loads) return;
    _latestReview = result.latestReview ?? _latestReview;
    final more = result.more;
    _doneAt = _now();
    _emit(
      state.copyWith(
        postponePreview: preview,
        clearDone: !result.hasCard && more == null,
        done: StudyDone(
          more: more?.after(_ageOf(result)) ?? done.more,
          load: ++_doneUpdates,
          isCelebrated: done.isCelebrated,
          isCardDue: result.hasCard,
        ),
      ),
    );
  }

  /// The countdown may have stopped while the app was suspended.
  void _correctCountdown() {
    final done = state.done!;
    final elapsed = _now().difference(_doneAt);
    // The device clock was set back.
    if (elapsed.isNegative) return;
    _doneAt = _now();
    _emit(
      state.copyWith(
        done: StudyDone(
          more: done.more.after(elapsed),
          load: ++_doneUpdates,
          isCelebrated: done.isCelebrated,
          isCardDue: done.isCardDue,
        ),
      ),
    );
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
        queueStart: preview.queueStart,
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
      _refused = (preview: preview, steps: steps);
    }
    await _reloadAfterPostpone(isAnswered: !isConflict);
  }

  Future<void> _handlePostponeDeclined() async {
    if (state.postponePreview == null) return;
    // The done screen behind the prompt may be out of date.
    if (_postponeUnconfirmed ||
        state.mode != StudyMode.due ||
        state.done != null) {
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
    _hasReviewedDue = false;
    _emit(_restarted(state));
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
      final refused = _refused;
      if (preview == null || refused == null) return preview;
      _refused = null;
      if (!preview.isAfter(refused.preview, refused.steps)) return preview;
      await _recordAnswer();
      return null;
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
    final result = await _fetchCard();
    if (state.mode != StudyMode.due && result.isKnown && !result.hasCard) {
      await _startStudy(StudyMode.due);
      return;
    }
    await _showResult(
      result,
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
        mode: state.mode,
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
    if (result.isKnown) {
      if (offerPostpone) _loadedAt = _nowSec();
      _offerOnLoad = false;
      if (_refused case final refused?) {
        final before = refused.preview.latestReview;
        wasApplied =
            before != null &&
            result.latestReview == before + refused.steps * postponeStepSec;
        if (wasApplied) await _recordAnswer();
        // Otherwise the preview tells, once it could be loaded.
        if (wasApplied || !result.postponeSuggested) _refused = null;
      }
    } else if (state.postponePreview != null) {
      // The retry screen replaces the prompt, which was not answered yet.
      _offerOnLoad = true;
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

    final more = result.more;
    final isCelebrated = more != null && await _shouldCelebrate();
    _doneAt = _now();
    final done = more == null
        ? null
        : StudyDone(
            more: more.after(_ageOf(result)),
            load: ++_doneUpdates,
            isCelebrated: isCelebrated,
          );
    _emit(
      _withRefreshedCounts(state, result).copyWith(
        done: done,
        clearDone: done == null,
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

  static Duration _ageOf(DeckStudyLoadResult result) =>
      result.sinceResponse?.elapsed ?? Duration.zero;

  /// True once per local day for each deck and tag, when the last due card was
  /// just reviewed.
  Future<bool> _shouldCelebrate() async {
    if (!_hasReviewedDue || state.postponePreview != null) return false;
    final id = [state.deckId, ?state.activeTagId].join('/');
    try {
      if (await _celebrationLog.contains(id, _now())) return false;
      await _celebrationLog.add(id, _now());
      return true;
    } catch (e) {
      logger.w('celebration not recorded: $e');
      return false;
    }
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
      result = await _getNextDueCardUseCase(
        deckId: state.deckId,
        tagId: tagId,
        mode: state.mode,
      );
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
      clearDone: true,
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
      final saved = await _loadDeckTagsUseCase.saved(state.deckId);
      // Any loaded answer is newer than the saved tags.
      if (_tagLoadShown == 0) _showDeckTags(saved);
    } catch (_) {
      // The refresh loads them.
    }
    await _refreshDeckTags();
  }

  /// The API and offline copies list tags by id.
  void _showDeckTags(List<Tag> tags) =>
      _emit(state.copyWith(deckTags: sortedNaturally(tags, (tag) => tag.name)));

  Future<void> _refreshDeckTags() async {
    final tagLoad = ++_tagLoads;
    try {
      final tags = await _loadDeckTagsUseCase(deckId: state.deckId);
      if (tagLoad > _tagLoadShown) {
        _tagLoadShown = tagLoad;
        _removedTagIds
          ..addAll([...state.deckTags.map((tag) => tag.id), ?state.activeTagId])
          ..removeAll(tags.map((tag) => tag.id));
        _showDeckTags(tags);
        final active = state.activeTagId;
        if (active != null && _removedTagIds.contains(active)) {
          add(DeckStudyActiveTagRemoved(active));
        }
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
