import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/core/error/raw_api_error_message.dart';
import 'package:retentio/features/offline_learning/offline_learning_session.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/review_stats.dart';
import 'package:retentio/services/apis/deck_service.dart';
import 'package:retentio/services/apis/review_stats_service.dart';
import 'package:retentio/utils/log.dart';
import 'package:retentio/utils/utc_offset.dart';

typedef LoadDecks = Future<List<Deck>> Function();
typedef LoadReviewStats =
    Future<ReviewStatsSeries> Function(String deckId, int days);

enum StatisticsStatus { loading, loaded, error }

const _unset = Object();

class StatisticsState {
  const StatisticsState({
    this.decks = const [],
    this.selectedDeckId,
    this.rangeDays = 30,
    this.series,
    this.status = StatisticsStatus.loading,
    this.isRefreshing = false,
    this.error,
    this.refreshError,
  });

  final List<Deck> decks;
  final String? selectedDeckId;
  final int rangeDays;
  final ReviewStatsSeries? series;
  final StatisticsStatus status;
  final bool isRefreshing;
  final String? error;
  final String? refreshError;

  bool get hasDecks => decks.isNotEmpty;

  StatisticsState copyWith({
    List<Deck>? decks,
    Object? selectedDeckId = _unset,
    int? rangeDays,
    Object? series = _unset,
    StatisticsStatus? status,
    bool? isRefreshing,
    Object? error = _unset,
    Object? refreshError = _unset,
  }) {
    return StatisticsState(
      decks: decks ?? this.decks,
      selectedDeckId: identical(selectedDeckId, _unset)
          ? this.selectedDeckId
          : selectedDeckId as String?,
      rangeDays: rangeDays ?? this.rangeDays,
      series: identical(series, _unset)
          ? this.series
          : series as ReviewStatsSeries?,
      status: status ?? this.status,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      error: identical(error, _unset) ? this.error : error as String?,
      refreshError: identical(refreshError, _unset)
          ? this.refreshError
          : refreshError as String?,
    );
  }
}

const _uploadWait = Duration(seconds: 5);

class StatisticsCubit extends Cubit<StatisticsState> {
  StatisticsCubit({
    this.deckId,
    LoadDecks? loadDecks,
    LoadReviewStats? loadReviewStats,
    Future<OfflineLearningSession?> Function()? offlineSession,
    int Function() utcOffset = utcOffsetMinutes,
  }) : _loadDecks =
           loadDecks ??
           (deckId == null
               ? DeckService.of.getDecks
               : () async => [await DeckService.of.getDeckDetail(deckId)]),
       _loadReviewStats =
           loadReviewStats ??
           ((deckId, days) =>
               ReviewStatsService.of.getByDay(deckId: deckId, days: days)),
       _offlineSession =
           offlineSession ??
           (() => OfflineLearningSessions.instance.current(
             fetchMissingUsername: false,
           )),
       _utcOffset = utcOffset,
       super(const StatisticsState()) {
    loadInitial();
  }

  /// Limits the statistics to one deck; null covers every deck.
  final String? deckId;
  final LoadDecks _loadDecks;
  final LoadReviewStats _loadReviewStats;
  final Future<OfflineLearningSession?> Function() _offlineSession;
  final int Function() _utcOffset;
  final Map<(String, int), ReviewStatsSeries> _cache = {};
  int? _cacheUtcOffset;
  (String?, int)? _failedSelection;
  int _requestId = 0;

  Future<void> loadInitial() async {
    _failedSelection = null;
    final requestId = ++_requestId;
    emit(const StatisticsState());
    try {
      final decks = await _fetchDecks();
      if (requestId != _requestId || isClosed) return;
      if (decks.isEmpty) {
        emit(const StatisticsState(status: StatisticsStatus.loaded, decks: []));
        return;
      }
      final series = await _loadSelection(
        decks: decks,
        selectedDeckId: null,
        days: state.rangeDays,
      );
      if (requestId != _requestId || isClosed) return;
      emit(
        state.copyWith(
          decks: decks,
          series: series,
          status: StatisticsStatus.loaded,
        ),
      );
    } catch (error) {
      if (requestId != _requestId || isClosed) return;
      emit(
        state.copyWith(
          status: StatisticsStatus.error,
          error: rawApiErrorMessage(error),
        ),
      );
    }
  }

  /// The single-deck view opens from the study screen, whose latest reviews
  /// may still be queued on this device; upload them so they are counted. A
  /// long upload goes on in the background instead of holding up the screen.
  Future<List<Deck>> _fetchDecks() async {
    if (deckId != null) {
      try {
        await _uploadQueuedReviews().timeout(_uploadWait);
      } catch (error) {
        logger.w('statistics review upload: $error');
      }
    }
    return _loadDecks();
  }

  Future<void> _uploadQueuedReviews() async {
    final session = await _offlineSession();
    await session?.sync.flush(force: true);
  }

  Future<void> selectDeck(String? deckId) async {
    if (deckId == state.selectedDeckId) return;
    await _loadChangedSelection(deckId: deckId, days: state.rangeDays);
  }

  Future<void> selectRange(int days) async {
    if (!ReviewStatsService.supportedRanges.contains(days)) return;
    if (days == state.rangeDays) return;
    await _loadChangedSelection(deckId: state.selectedDeckId, days: days);
  }

  Future<void> _loadChangedSelection({
    required String? deckId,
    required int days,
  }) async {
    _failedSelection = null;
    final requestId = ++_requestId;
    final current = state;
    emit(
      current.copyWith(
        selectedDeckId: deckId,
        rangeDays: days,
        status: StatisticsStatus.loaded,
        isRefreshing: true,
        error: null,
        refreshError: null,
      ),
    );
    try {
      final series = await _loadSelection(
        decks: current.decks,
        selectedDeckId: deckId,
        days: days,
      );
      if (requestId != _requestId || isClosed) return;
      emit(
        current.copyWith(
          selectedDeckId: deckId,
          rangeDays: days,
          series: series,
          status: StatisticsStatus.loaded,
          isRefreshing: false,
          error: null,
          refreshError: null,
        ),
      );
    } catch (error) {
      if (requestId != _requestId || isClosed) return;
      _failedSelection = (deckId, days);
      emit(
        current.copyWith(
          status: StatisticsStatus.loaded,
          isRefreshing: false,
          error: null,
          refreshError: rawApiErrorMessage(error),
        ),
      );
    }
  }

  Future<void> retry() async {
    final failedSelection = _failedSelection;
    if (failedSelection != null) {
      await _loadChangedSelection(
        deckId: failedSelection.$1,
        days: failedSelection.$2,
      );
      return;
    }
    await refresh();
  }

  Future<void> refresh() async {
    final current = state;
    if (current.isRefreshing) return;
    if (current.series == null) {
      await loadInitial();
      return;
    }
    _failedSelection = null;
    final requestId = ++_requestId;
    emit(
      current.copyWith(
        status: StatisticsStatus.loaded,
        isRefreshing: true,
        error: null,
        refreshError: null,
      ),
    );
    try {
      final selectedIds = current.selectedDeckId == null
          ? current.decks.map((deck) => deck.id)
          : [current.selectedDeckId!];
      for (final deckId in selectedIds) {
        _cache.remove((deckId, current.rangeDays));
      }
      var decks = current.decks;
      if (deckId != null) {
        // The reloaded card counts must match every range shown next to them.
        _cache.clear();
        decks = await _fetchDecks();
      }
      final series = await _loadSelection(
        decks: decks,
        selectedDeckId: current.selectedDeckId,
        days: current.rangeDays,
      );
      if (requestId != _requestId || isClosed) return;
      emit(
        current.copyWith(
          decks: decks,
          series: series,
          status: StatisticsStatus.loaded,
          isRefreshing: false,
          error: null,
          refreshError: null,
        ),
      );
    } catch (error) {
      if (requestId != _requestId || isClosed) return;
      emit(
        current.copyWith(
          status: StatisticsStatus.loaded,
          isRefreshing: false,
          error: null,
          refreshError: rawApiErrorMessage(error),
        ),
      );
    }
  }

  Future<ReviewStatsSeries> _loadSelection({
    required List<Deck> decks,
    required String? selectedDeckId,
    required int days,
  }) async {
    if (selectedDeckId != null) {
      return _loadOne(selectedDeckId, days);
    }

    final results = <ReviewStatsSeries>[];
    try {
      for (var start = 0; start < decks.length; start += 4) {
        final end = (start + 4).clamp(0, decks.length);
        final batch = decks.sublist(start, end);
        results.addAll(
          await Future.wait(batch.map((deck) => _loadOne(deck.id, days))),
        );
      }
      return ReviewStatsSeries.aggregate(results);
    } catch (_) {
      // A failed aggregate is never reusable: clear the whole selection so a
      // retry cannot mix cached dates from before and after UTC midnight.
      for (final deck in decks) {
        _cache.remove((deck.id, days));
      }
      rethrow;
    }
  }

  Future<ReviewStatsSeries> _loadOne(String deckId, int days) async {
    final utcOffset = _utcOffset();
    if (utcOffset != _cacheUtcOffset) {
      // Days of different time zones do not line up.
      _cache.clear();
      _cacheUtcOffset = utcOffset;
    }
    final key = (deckId, days);
    final cached = _cache[key];
    if (cached != null) return cached;
    final series = await _loadReviewStats(deckId, days);
    _cache[key] = series;
    return series;
  }
}
