import 'package:retentio/features/deck_study/domain/value_objects/review_interval_range.dart';
import 'package:retentio/models/card.dart';

/// A review made on this device, with the schedule the card had before it. All
/// times are Unix seconds.
class RecentReview {
  const RecentReview({
    required this.cardId,
    required this.reviewedAt,
    required this.interval,
    required this.lastReviewBefore,
    required this.dueDateBefore,
  });

  final String cardId;
  final int reviewedAt;

  /// The chosen interval in seconds.
  final int interval;
  final int lastReviewBefore;
  final int dueDateBefore;

  /// The scale the review was answered on. The schedule after the review
  /// cannot give it: right after a review its range is a single value.
  ReviewIntervalRange get range => ReviewIntervalRange.fromTimestamps(
    nowSec: reviewedAt,
    lastReview: lastReviewBefore,
    dueDate: dueDateBefore,
  );

  /// Whether [card] still has the schedule of this review. A later review or a
  /// postpone moves its last review on. It can be earlier than [reviewedAt],
  /// since the server moves a time ahead of its own clock back.
  bool isLatestOf(Card card) =>
      card.dueDate - card.lastReview == interval &&
      card.lastReview <= reviewedAt;

  RecentReview withInterval(int interval) => RecentReview(
    cardId: cardId,
    reviewedAt: reviewedAt,
    interval: interval,
    lastReviewBefore: lastReviewBefore,
    dueDateBefore: dueDateBefore,
  );

  factory RecentReview.fromJson(Map<String, dynamic> json) => RecentReview(
    cardId: json['card_id'] as String,
    reviewedAt: json['reviewed_at'] as int,
    interval: json['interval'] as int,
    lastReviewBefore: json['last_review_before'] as int,
    dueDateBefore: json['due_date_before'] as int,
  );

  Map<String, dynamic> toJson() => {
    'card_id': cardId,
    'reviewed_at': reviewedAt,
    'interval': interval,
    'last_review_before': lastReviewBefore,
    'due_date_before': dueDateBefore,
  };
}
