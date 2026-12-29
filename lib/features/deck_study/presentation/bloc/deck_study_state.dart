import 'package:equatable/equatable.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/models/tag.dart';

enum DeckStudyLoadingPhase { initial, loading, loaded, error }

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
  ];
}
