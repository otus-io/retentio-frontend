import 'dart:math';

import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/models/deck.dart';

/// Interval from which a card counts as remembered (backend
/// `rememberedIntervalSec`).
const _rememberedIntervalSec = 28 * Duration.secondsPerDay;

/// Backend `ComputeStats` over local cards. Review counters are the server
/// values from the last flush plus reviews still queued locally;
/// [utcOffsetSec] sets the calendar day of today's reviews.
DeckStats computeOfflineDeckStats({
  required OfflineDeck deck,
  required List<OfflineCard> cards,
  required int factsCount,
  required List<StudySyncOperation> queued,
  required int nowSec,
  int utcOffsetSec = 0,
}) {
  bool unseen(OfflineCard c) => c.dueDate - c.lastReview == 1;
  final today = _utcDay(nowSec);
  int localDay(int unixSec) => _utcDay(unixSec + utcOffsetSec);
  final localToday = localDay(nowSec);
  final countersDay = localDay(max(deck.lastSyncedAt, deck.downloadedAt));
  final seen = cards.where((c) => !unseen(c));
  final pendingReviews = queued.where(
    (op) =>
        op.deckId == deck.id &&
        op.type == StudySyncType.review &&
        !op.isCorrection,
  );
  return DeckStats(
    cardsCount: cards.length,
    factsCount: factsCount,
    unseenCards: cards.where((c) => !c.hidden && unseen(c)).length,
    reviewedCards: seen.length,
    rememberedCards: cards
        .where(
          (c) => c.hidden || c.dueDate - c.lastReview >= _rememberedIntervalSec,
        )
        .length,
    dueCards: cards.where((c) => !c.hidden && c.dueDate <= nowSec).length,
    hiddenCards: cards.where((c) => c.hidden).length,
    newCardsToday: cards.where((c) => _utcDay(c.createdAt) == today).length,
    totalReviews: deck.totalReviews + pendingReviews.length,
    totalReviewsToday:
        (countersDay == localToday ? deck.totalReviewsToday : 0) +
        pendingReviews
            .where((op) => localDay(op.createdAt) == localToday)
            .length,
    lastReviewedAt: seen.fold(0, (latest, c) => max(latest, c.lastReview)),
  );
}

int _utcDay(int unixSec) => unixSec ~/ Duration.secondsPerDay;
