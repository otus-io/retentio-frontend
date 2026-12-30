import 'package:equatable/equatable.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/models/tag.dart';

enum DeckStudyLoadingPhase { initial, loading, loaded, error }

/// The done screen: no card is due in what is being studied.
class StudyDone extends Equatable {
  const StudyDone({
    required this.more,
    required this.load,
    this.isCelebrated = false,
    this.isCardDue = false,
  });

  final StudyMore more;

  /// Changes with each update of [more], whose countdown then starts over.
  final int load;

  /// The user just completed the daily goal.
  final bool isCelebrated;

  /// A card became due while the screen was open.
  final bool isCardDue;

  @override
  List<Object?> get props => [more, load, isCelebrated, isCardDue];
}

class DeckStudyState extends Equatable {
  const DeckStudyState({
    required this.deckId,
    this.deckTags = const [],
    this.activeTagId,
    this.cardDetail,
    this.prefetchedCard,
    this.isLoading = false,
    this.cardsStudied = 0,
    this.loadingPhase = DeckStudyLoadingPhase.initial,
    this.selectedInterval = 0,
    this.isHide = false,
    this.refreshedCardsCount,
    this.refreshedDueCardsCount,
    this.sessionDueTarget,
    this.minInterval = 0,
    this.maxInterval = 0,
    this.midInterval = 0,
    this.errorMessage,
    this.needsDownload = false,
    this.loadFailed = false,
    this.localCopyOutdated = false,
    this.postponePreview,
    this.mode = StudyMode.due,
    this.batchSize = 0,
    this.batchReviewed = 0,
    this.done,
  });

  final String deckId;
  final List<Tag> deckTags;
  final String? activeTagId;
  final CardDetail? cardDetail;

  /// Next card served alongside [cardDetail]; shown immediately on advance so
  /// the user does not wait for the network.
  final CardDetail? prefetchedCard;
  final bool isLoading;
  final int cardsStudied;
  final DeckStudyLoadingPhase loadingPhase;
  final double selectedInterval;
  final bool isHide;
  final int? refreshedCardsCount;

  /// Live due count (deck-wide or tag-scoped).
  final int? refreshedDueCardsCount;

  /// Frozen due count at session/filter start for progress-bar target (option A).
  final int? sessionDueTarget;
  final double minInterval;
  final double maxInterval;

  /// Default interval for the current card; reviews below it count as "hard".
  final double midInterval;
  final String? errorMessage;

  /// Offline and the deck has no offline download, so nothing can be served.
  final bool needsDownload;

  /// The last card load failed; the screen offers a retry.
  final bool loadFailed;

  /// The downloaded cards could not be updated after a postpone; the screen
  /// offers a retry.
  final bool localCopyOutdated;

  /// Set while the postpone prompt is shown in place of the card.
  final PostponePreview? postponePreview;

  final StudyMode mode;

  /// Cards to learn, and learned so far, with [StudyMode.unseen]. All seen
  /// cards, and those reviewed so far, with [StudyMode.again].
  final int batchSize;
  final int batchReviewed;

  /// Set while the done screen is shown.
  final StudyDone? done;

  bool get hasCard => cardDetail != null;

  DeckStudyState copyWith({
    List<Tag>? deckTags,
    String? activeTagId,
    bool clearActiveTagId = false,
    CardDetail? cardDetail,
    bool resetCardDetail = false,
    CardDetail? prefetchedCard,
    bool clearPrefetchedCard = false,
    bool? isLoading,
    int? cardsStudied,
    DeckStudyLoadingPhase? loadingPhase,
    double? selectedInterval,
    bool? isHide,
    int? refreshedCardsCount,
    bool clearRefreshedCardsCount = false,
    int? refreshedDueCardsCount,
    bool clearRefreshedDueCardsCount = false,
    int? sessionDueTarget,
    bool clearSessionDueTarget = false,
    double? minInterval,
    double? maxInterval,
    double? midInterval,
    String? errorMessage,
    bool clearErrorMessage = false,
    bool? needsDownload,
    bool? loadFailed,
    bool? localCopyOutdated,
    PostponePreview? postponePreview,
    bool clearPostponePreview = false,
    StudyMode? mode,
    int? batchSize,
    int? batchReviewed,
    StudyDone? done,
    bool clearDone = false,
  }) {
    return DeckStudyState(
      deckId: deckId,
      deckTags: deckTags ?? this.deckTags,
      activeTagId: clearActiveTagId ? null : (activeTagId ?? this.activeTagId),
      cardDetail: resetCardDetail ? null : (cardDetail ?? this.cardDetail),
      prefetchedCard: clearPrefetchedCard
          ? null
          : (prefetchedCard ?? this.prefetchedCard),
      isLoading: isLoading ?? this.isLoading,
      cardsStudied: cardsStudied ?? this.cardsStudied,
      loadingPhase: loadingPhase ?? this.loadingPhase,
      selectedInterval: selectedInterval ?? this.selectedInterval,
      isHide: isHide ?? this.isHide,
      refreshedCardsCount: clearRefreshedCardsCount
          ? null
          : (refreshedCardsCount ?? this.refreshedCardsCount),
      refreshedDueCardsCount: clearRefreshedDueCardsCount
          ? null
          : (refreshedDueCardsCount ?? this.refreshedDueCardsCount),
      sessionDueTarget: clearSessionDueTarget
          ? null
          : (sessionDueTarget ?? this.sessionDueTarget),
      minInterval: minInterval ?? this.minInterval,
      maxInterval: maxInterval ?? this.maxInterval,
      midInterval: midInterval ?? this.midInterval,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      needsDownload: needsDownload ?? this.needsDownload,
      loadFailed: loadFailed ?? this.loadFailed,
      localCopyOutdated: localCopyOutdated ?? this.localCopyOutdated,
      postponePreview: clearPostponePreview
          ? null
          : (postponePreview ?? this.postponePreview),
      mode: mode ?? this.mode,
      batchSize: batchSize ?? this.batchSize,
      batchReviewed: batchReviewed ?? this.batchReviewed,
      done: clearDone ? null : (done ?? this.done),
    );
  }

  @override
  List<Object?> get props => [
    deckId,
    deckTags,
    activeTagId,
    cardDetail,
    prefetchedCard,
    isLoading,
    cardsStudied,
    loadingPhase,
    selectedInterval,
    isHide,
    refreshedCardsCount,
    refreshedDueCardsCount,
    sessionDueTarget,
    minInterval,
    maxInterval,
    midInterval,
    errorMessage,
    needsDownload,
    loadFailed,
    localCopyOutdated,
    postponePreview,
    mode,
    batchSize,
    batchReviewed,
    done,
  ];
}
