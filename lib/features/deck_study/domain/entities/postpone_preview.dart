import 'dart:math';

import 'package:equatable/equatable.dart';

/// Full days without a review that make a break long enough to prompt for.
const postponeAwayDays = 3;

/// Days' worth of due cards (multiples of the deck rate) worth a prompt.
const postponeDueRates = 3;

/// True when [latestReview] is at least [postponeAwayDays] before [nowSec].
bool isPostponeBreak(int? latestReview, int nowSec) =>
    latestReview != null &&
    nowSec - latestReview >= postponeAwayDays * Duration.secondsPerDay;

/// The deck after skipping some steps. Hidden cards are not counted.
class PostponeOption extends Equatable {
  const PostponeOption({
    required this.dueReviews,
    required this.dueNew,
    this.oldestDueDays,
  });

  factory PostponeOption.fromJson(Map<String, dynamic> json) => PostponeOption(
    dueReviews: (json['due_reviews'] as num).toInt(),
    dueNew: (json['due_new'] as num).toInt(),
    oldestDueDays: (json['oldest_due_days'] as num?)?.toInt(),
  );

  final int dueReviews;
  final int dueNew;

  /// Null when no review is due.
  final int? oldestDueDays;

  int get due => dueReviews + dueNew;

  @override
  List<Object?> get props => [dueReviews, dueNew, oldestDueDays];
}

/// `GET /api/decks/{id}/postpone`: what skipping time does to the deck.
/// `options[s]` is the result of skipping `s` steps.
class PostponePreview extends Equatable {
  const PostponePreview({
    required this.latestReview,
    required this.breakSteps,
    required this.options,
  });

  final int latestReview;

  /// Steps that skip the whole break.
  final int breakSteps;
  final List<PostponeOption> options;

  int get maxSteps => options.length - 1;

  /// The steps worth offering, from the fewest due cards to all of them. Many
  /// steps can leave the same number due; of those only the one closest to the
  /// whole break is kept, and leaving every card due skips nothing.
  List<int> get stops {
    final stepsByDue = <int, int>{};
    for (var steps = 0; steps < options.length; steps++) {
      final kept = stepsByDue[options[steps].due];
      if (kept == null ||
          (steps - breakSteps).abs() < (kept - breakSteps).abs()) {
        stepsByDue[options[steps].due] = steps;
      }
    }
    stepsByDue[options.first.due] = 0;
    return stepsByDue.values.toList()..sort((a, b) => b.compareTo(a));
  }

  /// Null when the payload is malformed or leaves nothing to skip.
  static PostponePreview? tryFromApiData(dynamic data) {
    if (data
        case {
          'latest_review': final num latestReview,
          'break_steps': final num breakSteps,
          'options': final List<dynamic> options,
        }
        when options.length > 1 &&
            breakSteps >= 0 &&
            breakSteps < options.length &&
            options.every(_isOption)) {
      final preview = PostponePreview(
        latestReview: latestReview.toInt(),
        breakSteps: breakSteps.toInt(),
        options: [
          for (final o in options)
            PostponeOption.fromJson(Map<String, dynamic>.from(o as Map)),
        ],
      );
      return preview.stops.length > 1 ? preview : null;
    }
    return null;
  }

  static bool _isOption(dynamic option) =>
      option is Map &&
      option['due_reviews'] is num &&
      option['due_new'] is num &&
      option['oldest_due_days'] is num?;

  /// The server's conditions for a prompt, for a deck that deals its cards
  /// locally and so never gets `postpone_suggested`.
  bool isSuggested({required int rate, required int nowSec}) =>
      isPostponeBreak(latestReview, nowSec) &&
      options.first.due >= postponeDueRates * rate &&
      options.last.due < options.first.due;

  /// At least [postponeAwayDays], also when the device clock is behind.
  int daysAway(int nowSec) =>
      max(postponeAwayDays, (nowSec - latestReview) ~/ Duration.secondsPerDay);

  @override
  List<Object?> get props => [latestReview, breakSteps, options];
}

/// [movedAt] is the server time (Unix seconds) the cards were moved at; null
/// when they were not, or when the server does not tell.
typedef PostponeResult = ({PostponeOutcome outcome, int? movedAt});

enum PostponeOutcome {
  applied,

  /// The preview no longer fits the deck: it was reviewed or postponed since
  /// (HTTP 409), or fewer steps are possible now (HTTP 400).
  conflict,

  /// Any other error; the server may still have applied the request.
  failed,
}
