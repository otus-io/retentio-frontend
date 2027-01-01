import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/models/tag.dart';

enum DeckStudySubmitType { review, hide }

class DeckStudySubmitRequest {
  const DeckStudySubmitRequest._({
    required this.deckId,
    required this.cardId,
    required this.type,
    this.intervalSeconds,
    this.hidden,
    this.lastReviewSeconds,
    this.expectedDueDate,
  });

  final String deckId;
  final String cardId;
  final DeckStudySubmitType type;
  final int? intervalSeconds;
  final bool? hidden;
  final int? lastReviewSeconds;

  /// Set when this corrects the card's latest review: it is refused unless the
  /// card still has this due date and [lastReviewSeconds].
  final int? expectedDueDate;

  bool corrects(int lastReview, int dueDate) =>
      lastReview == lastReviewSeconds && dueDate == expectedDueDate;

  factory DeckStudySubmitRequest.review({
    required String deckId,
    required String cardId,
    required int intervalSeconds,
    required int lastReviewSeconds,
  }) {
    return DeckStudySubmitRequest._(
      deckId: deckId,
      cardId: cardId,
      type: DeckStudySubmitType.review,
      intervalSeconds: intervalSeconds,
      lastReviewSeconds: lastReviewSeconds,
    );
  }

  /// Gives the latest review of [card] another interval. It keeps its time, so
  /// it is not counted as another review.
  factory DeckStudySubmitRequest.correction({
    required String deckId,
    required Card card,
    required int intervalSeconds,
  }) {
    return DeckStudySubmitRequest._(
      deckId: deckId,
      cardId: card.id,
      type: DeckStudySubmitType.review,
      intervalSeconds: intervalSeconds,
      lastReviewSeconds: card.lastReview,
      expectedDueDate: card.dueDate,
    );
  }

  factory DeckStudySubmitRequest.hide({
    required String deckId,
    required String cardId,
    bool hidden = true,
  }) {
    return DeckStudySubmitRequest._(
      deckId: deckId,
      cardId: cardId,
      type: DeckStudySubmitType.hide,
      hidden: hidden,
    );
  }
}

class DeckStudyLoadResult {
  const DeckStudyLoadResult({
    required this.cardDetail,
    this.nextCardDetail,
    this.refreshedCardsCount,
    this.refreshedDueCardsCount,
    this.needsDownload = false,
    this.loadFailed = false,
    this.localCopyOutdated = false,
    this.latestReview,
    this.postponeSuggested = false,
    this.more,
    this.sinceResponse,
  });

  final CardDetail? cardDetail;

  /// Second-most urgent card, kept as a lookahead so the next review renders
  /// without waiting for another request. Null when the queue has no more cards.
  final CardDetail? nextCardDetail;

  /// Set when no due card exists and the deck detail endpoint is used to refresh.
  /// With a tag filter, total cards for that tag from card stats.
  final int? refreshedCardsCount;

  /// Live due count from card stats (deck-wide or tag-scoped).
  final int? refreshedDueCardsCount;

  /// The deck is not downloaded for offline study and the device is offline.
  final bool needsDownload;

  /// The next card could not be loaded, so the queue is unknown, not empty.
  final bool loadFailed;

  /// The downloaded copy still has the schedule from before a postpone and
  /// could not be updated, so it serves no card.
  final bool localCopyOutdated;

  /// Latest review of the whole deck (Unix seconds); null when never reviewed.
  final int? latestReview;

  /// The user is back after a break and may skip some of it.
  final bool postponeSuggested;

  /// Set when [StudyMode.due] has no card but there is something to study.
  final StudyMore? more;

  /// Runs since [more] was right; reading or requesting the rest takes time.
  final Stopwatch? sinceResponse;

  bool get hasCard => cardDetail != null;

  /// The cards could be read, so having none means there are none.
  bool get isKnown => !loadFailed && !needsDownload && !localCopyOutdated;
}

abstract class DeckStudyRepository {
  /// Without a [mode], the most urgent card is returned even if it is not due.
  Future<DeckStudyLoadResult> loadNextDueCard({
    required String deckId,
    String? tagId,
    StudyMode? mode,
  });

  /// Re-downloads a local copy after facts changed online. Returns false
  /// without doing anything when the deck is served remotely.
  Future<bool> resyncLocalCopy(String deckId);

  /// False when the local copy of [card], loaded earlier, was changed or marked
  /// outdated since. Always true for a deck served remotely.
  Future<bool> isCardCurrent(String deckId, Card card);

  /// Tags saved with a downloaded deck, without waiting for the network. Empty
  /// for a deck served remotely.
  Future<List<Tag>> savedDeckTags(String deckId);

  /// Throws when they could not be loaded: an empty list means no tags.
  Future<List<Tag>> loadDeckTags({required String deckId});

  /// The cards of the deck that pass [test], with the text of both sides. [test]
  /// gets them without it. Throws when they cannot be read.
  Future<List<Card>> loadCards(String deckId, bool Function(Card card) test);

  Future<bool> submitCard(DeckStudySubmitRequest request);

  Future<bool> deleteCard({required String deckId, required String cardId});

  /// Null when a postpone cannot be offered now: nothing to skip, or offline
  /// without a downloaded copy.
  Future<PostponePreview?> loadPostponePreview(String deckId);

  /// Moves the deck's schedule later by [steps] of the preview taken at
  /// [latestReview] and [queueStart]. A deck never reviewed has only the latter.
  Future<PostponeOutcome> postpone({
    required String deckId,
    required int steps,
    required int? latestReview,
    required int? queueStart,
  });
}
