import 'dart:math';

import 'package:equatable/equatable.dart';

/// Full days without a review that make a break long enough to prompt for.
const postponeAwayDays = 3;

/// Days' worth of due cards (multiples of the deck rate) worth a prompt.
const postponeDueRates = 3;

/// The same without such a break: a backlog this large prompts at any time.
const postponeBacklogRates = 5;

/// One step of a postpone, which moves the latest review as far.
const postponeStepSec = postponeStepHours * Duration.secondsPerHour;

/// Length of a step, the same as on the server.
const postponeStepHours = 1;

/// True when [latestReview] is at least [postponeAwayDays] before [nowSec].
bool isPostponeBreak(int? latestReview, int nowSec) =>
    latestReview != null &&
    nowSec - latestReview >= postponeAwayDays * Duration.secondsPerDay;

/// Whether [due] cards are enough for a prompt. Not while the device clock is
/// behind the latest review, since the server refuses such an offline postpone.
/// A deck never reviewed has no [latestReview].
bool isPostponePile(
  int due, {
  required int? latestReview,
  required int rate,
  required int nowSec,
}) =>
    (latestReview == null || latestReview < nowSec) &&
    due >=
        rate *
            (isPostponeBreak(latestReview, nowSec)
                ? postponeDueRates
                : postponeBacklogRates);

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
    this.queueStart,
    this.seenSteps = 0,
  });

  /// Null when the deck was never reviewed.
  final int? latestReview;

  /// Steps that skip the whole break.
  final int breakSteps;
  final List<PostponeOption> options;

  /// Earliest due date of the visible unseen cards, null without one. Sent
  /// back, as [latestReview] stays the same when only unseen cards move.
  final int? queueStart;

  /// Seen cards move by at most this many steps. Only set for a preview built
  /// from local cards.
  final int seenSteps;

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

  /// Null when the payload is malformed, leaves nothing to skip, or counts in
  /// other steps than [postponeStepHours].
  static PostponePreview? tryFromApiData(dynamic data) {
    if (data
        case {
          'latest_review': final num? latestReview,
          'step_hours': postponeStepHours,
          'break_steps': final num breakSteps,
          'options': final List<dynamic> options,
        }
        when options.length > 1 &&
            breakSteps >= 0 &&
            breakSteps < options.length &&
            data['queue_start'] is num? &&
            options.every(_isOption)) {
      final preview = PostponePreview(
        latestReview: latestReview?.toInt(),
        breakSteps: breakSteps.toInt(),
        queueStart: (data['queue_start'] as num?)?.toInt(),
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
      isPostponePile(
        options.first.due,
        latestReview: latestReview,
        rate: rate,
        nowSec: nowSec,
      ) &&
      options.last.due < options.first.due;

  /// Whether the deck is the one of [before] after skipping [steps]. Seen or
  /// unseen cards may have stayed where they were. After more than
  /// [breakSteps], the latest review is the time of the skip. An actual review
  /// looks the same, but leaves an overdue queue in place, or without one
  /// about as many cards due as before.
  bool isAfter(PostponePreview before, int steps) {
    final moved = steps * postponeStepSec;
    final start = before.queueStart;
    if (start != null && queueStart == start + moved) return true;
    final latest = latestReview;
    final latestBefore = before.latestReview;
    if (latest == null || latestBefore == null) return false;
    if (latest == latestBefore + moved) return true;
    if (steps <= before.breakSteps ||
        latest <= latestBefore + before.breakSteps * postponeStepSec) {
      return false;
    }
    final expectedStart = _queueStartAfter(start, steps, latest);
    if (expectedStart != start) return queueStart == expectedStart;
    final due = options.first.due;
    return due - before.options[steps].due < before.options.first.due - due;
  }

  /// The queue moves by whole steps, never past the time of the skip.
  static int? _queueStartAfter(int? start, int steps, int nowSec) {
    if (start == null || start > nowSec) return start;
    final queueSteps = (nowSec - start) ~/ postponeStepSec;
    return start + min(steps, queueSteps) * postponeStepSec;
  }

  /// Full days of a break, null without one.
  int? daysAway(int nowSec) {
    final latest = latestReview;
    return latest != null && isPostponeBreak(latest, nowSec)
        ? (nowSec - latest) ~/ Duration.secondsPerDay
        : null;
  }

  @override
  List<Object?> get props => [
    latestReview,
    breakSteps,
    options,
    queueStart,
    seenSteps,
  ];
}

enum PostponeOutcome {
  applied,

  /// The preview no longer fits the deck: it was reviewed or postponed since
  /// (HTTP 409), or fewer steps are possible now (HTTP 400).
  conflict,

  /// Any other error; the server may still have applied the request.
  failed,
}

/// Nothing was sent, so the server cannot apply the postpone later.
class PostponeNotSent implements Exception {}
