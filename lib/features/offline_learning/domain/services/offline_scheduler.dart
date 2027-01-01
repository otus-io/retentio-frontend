import 'dart:math' as math;
import 'dart:typed_data';

import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';

/// Result of local next-card selection (mirrors backend `GetNextCard`).
class OfflineSelection {
  const OfflineSelection({
    this.card,
    this.urgency = 0,
    this.nextCard,
    this.nextUrgency = 0,
  });

  final OfflineCard? card;
  final double urgency;
  final OfflineCard? nextCard;
  final double nextUrgency;

  bool get isEmpty => card == null;
}

/// Picks the first card of [mode] plus a lookahead card, exactly as backend
/// `SelectStudyCards`; without a mode, the most urgent cards even if not due.
/// Ties go to the smaller id.
OfflineSelection selectNextCards(
  List<OfflineCard> cards, {
  required int nowSec,
  StudyMode? mode,
  Set<String>? allowedFactIds,
}) {
  final ranked = <(OfflineCard, double)>[];
  for (final card in cards) {
    if (allowedFactIds != null && !allowedFactIds.contains(card.factId)) {
      continue;
    }
    if (!_isStudiable(card) || !_isInMode(card, mode, nowSec)) continue;
    final span = card.dueDate - card.lastReview;
    ranked.add((card, _float32Urgency(nowSec - card.lastReview, span)));
  }
  if (ranked.isEmpty) return const OfflineSelection();
  ranked.sort((a, b) {
    final byMode = _compareInMode(a, b, mode, nowSec);
    return byMode != 0 ? byMode : a.$1.id.compareTo(b.$1.id);
  });
  final second = ranked.length > 1 ? ranked[1] : null;
  return OfflineSelection(
    card: ranked[0].$1,
    urgency: ranked[0].$2,
    nextCard: second?.$1,
    nextUrgency: second?.$2 ?? 0,
  );
}

/// Neither hidden nor corrupt.
bool _isStudiable(OfflineCard card) =>
    !card.hidden && card.dueDate > card.lastReview;

bool _isAhead(OfflineCard card, int nowSec) =>
    !isUnseen(card) &&
    card.dueDate > nowSec &&
    card.lastReview <= nowSec - reviewAheadMinSec;

bool _isInMode(OfflineCard card, StudyMode? mode, int nowSec) {
  final due = card.dueDate <= nowSec;
  return switch (mode) {
    null => true,
    StudyMode.due => due,
    StudyMode.ahead => due || _isAhead(card, nowSec),
    StudyMode.again => due || !isUnseen(card),
    StudyMode.unseen => !due && isUnseen(card),
  };
}

/// Due cards are compared first because the float32 urgency of a long interval
/// that is almost due rounds up to 1.
int _compareInMode(
  (OfflineCard, double) a,
  (OfflineCard, double) b,
  StudyMode? mode,
  int nowSec,
) {
  final aDue = a.$1.dueDate <= nowSec;
  final bDue = b.$1.dueDate <= nowSec;
  if (mode != null && aDue != bDue) return aDue ? -1 : 1;
  return switch (mode) {
    StudyMode.unseen => a.$1.dueDate.compareTo(b.$1.dueDate),
    _ => b.$2.compareTo(a.$2),
  };
}

/// What is left to study when none of the [scope] cards is due, exactly as
/// backend `BuildStudyMore`. Null when [scope] has nothing to study at all.
StudyMore? buildStudyMore(
  List<OfflineCard> scope,
  List<OfflineCard> deckCards, {
  required int nowSec,
}) {
  final cards = scope.where(_isStudiable).toList();
  if (cards.isEmpty) return null;
  int count(List<OfflineCard> of, StudyMode mode) =>
      of.where((c) => _isStudiable(c) && _isInMode(c, mode, nowSec)).length;
  final nextDue = cards.map((c) => c.dueDate).reduce(math.min);
  return StudyMore(
    unseen: count(cards, StudyMode.unseen),
    ahead: cards.where((c) => _isAhead(c, nowSec)).length,
    seen: cards.where((c) => !isUnseen(c)).length,
    deckDue: count(deckCards, StudyMode.due),
    deckUnseen: count(deckCards, StudyMode.unseen),
    nextDueIn: math.max(1, nextDue - nowSec),
  );
}

double _float32Urgency(int elapsed, int span) {
  final f = Float32List(1);
  double toF32(double v) => (f..[0] = v)[0];
  return toF32(toF32(elapsed.toDouble()) / toF32(span.toDouble()));
}

/// Moves a future `lastReview` back to [nowSec], keeping the interval.
OfflineCard clampFutureLastReview(OfflineCard card, int nowSec) {
  if (card.lastReview <= nowSec) return card;
  return card.copyWith(
    lastReview: nowSec,
    dueDate: nowSec + (card.dueDate - card.lastReview),
  );
}

/// Local equivalent of a review PATCH (`interval`, `last_review`).
OfflineCard applyReview(
  OfflineCard card, {
  required int intervalSec,
  required int lastReviewSec,
  required int nowSec,
}) {
  final last = math.min(lastReviewSec, nowSec);
  return card.copyWith(
    lastReview: last,
    dueDate: last + intervalSec,
    dirty: true,
  );
}

/// Local equivalent of a hide PATCH; [hidden] false shows the card again.
OfflineCard applyHide(OfflineCard card, {bool hidden = true}) =>
    card.copyWith(hidden: hidden, dirty: true);

/// Never reviewed: `lastReview` is a queue placeholder.
bool isUnseen(OfflineCard card) => card.dueDate - card.lastReview == 1;

const _postponeStepSec = postponeStepSec;

int _overdueSec(OfflineCard card, int nowSec) =>
    nowSec - math.max(card.dueDate, 0);

/// Earliest due date of the visible unseen cards, null without one.
int? queueStartOf(List<OfflineCard> cards) => cards
    .where((c) => !c.hidden && isUnseen(c))
    .map((c) => c.dueDate)
    .fold(null, (start, due) => math.min(start ?? due, due));

/// Whole steps since the start of the queue, 0 when no unseen card is overdue.
/// Unseen cards move by at most this many steps.
int _queueSteps(List<OfflineCard> cards, int nowSec) {
  final start = queueStartOf(cards) ?? nowSec;
  return math.max(0, nowSec - math.max(start, 0)) ~/ _postponeStepSec;
}

/// Latest review over the seen cards, hidden ones included; null without one.
int? latestReviewOf(List<OfflineCard> cards) => cards
    .where((c) => !isUnseen(c))
    .map((c) => c.lastReview)
    .fold(null, (latest, t) => math.max(latest ?? t, t));

/// What skipping time, up to the whole break, does to the deck, exactly as
/// backend `BuildPostponePreview` computes it.
PostponePreview buildPostponePreview(
  List<OfflineCard> cards, {
  required int nowSec,
}) {
  final latest = latestReviewOf(cards);
  final breakSteps = latest == null
      ? 0
      : math.max(0, nowSec - latest) ~/ _postponeStepSec;
  final queueSteps = _queueSteps(cards, nowSec);
  final due = cards.where((c) => !c.hidden && c.dueDate <= nowSec);
  // Seconds overdue, -1 when no review is due.
  final oldestReview = due
      .where((c) => !isUnseen(c))
      .map((c) => _overdueSec(c, nowSec))
      .fold(-1, math.max);
  final oldestSteps = oldestReview ~/ _postponeStepSec;

  // A due card stays due until more time is skipped than it is overdue, so one
  // running total per kind counts every option.
  final size = [breakSteps, queueSteps, oldestSteps].reduce(math.max) + 1;
  final dueReviews = List.filled(size, 0);
  final dueNew = List.filled(size, 0);
  for (final card in due) {
    final counts = isUnseen(card) ? dueNew : dueReviews;
    counts[_overdueSec(card, nowSec) ~/ _postponeStepSec]++;
  }
  for (var s = size - 2; s >= 0; s--) {
    dueReviews[s] += dueReviews[s + 1];
    dueNew[s] += dueNew[s + 1];
  }

  PostponeOption optionAfter(int steps) {
    final late = oldestReview - steps * _postponeStepSec;
    return PostponeOption(
      dueReviews: dueReviews[steps],
      dueNew: dueNew[math.min(steps, queueSteps)],
      oldestDueDays: late < 0 ? null : late ~/ Duration.secondsPerDay,
    );
  }

  return PostponePreview(
    latestReview: latest,
    breakSteps: breakSteps,
    queueStart: queueStartOf(cards),
    options: [for (var s = 0; s <= breakSteps; s++) optionAfter(s)],
  );
}

/// Moves the unseen queue later by the fewest steps that leave at most a day's
/// worth, [rate], due, exactly as backend `CapNewCards` does. Seen cards stay.
/// The queue stops before its first visible card would move past [nowSec], see
/// [_queueSteps], so more than [rate] can stay due. Returns [cards] itself when
/// nothing moves, also when that first card is less than a step overdue.
List<OfflineCard> capNewCards(
  List<OfflineCard> cards, {
  required int rate,
  required int nowSec,
}) {
  final overdue = [
    for (final c in cards)
      if (!c.hidden && isUnseen(c) && c.dueDate <= nowSec)
        _overdueSec(c, nowSec),
  ]..sort();
  if (rate < 1 || overdue.length <= rate) return cards;
  // The latest of the cards that must wait: [rate] cards are more overdue.
  final wait = overdue[overdue.length - 1 - rate];
  final steps = math.min(
    wait ~/ _postponeStepSec + 1,
    _queueSteps(cards, nowSec),
  );
  if (steps == 0) return cards;
  return [
    for (final c in cards)
      isUnseen(c) ? _movedLater(c, steps * _postponeStepSec) : c,
  ];
}

/// Moves the schedule later by up to [steps] steps of [postponeStepHours],
/// exactly as backend `PostponeCards` does. Intervals do not change. A review
/// never moves past [nowSec], and unseen cards stop once the first of them is
/// less than a step overdue.
List<OfflineCard> postponeCards(
  List<OfflineCard> cards, {
  required int steps,
  required int nowSec,
}) {
  final unseenOffset =
      math.min(steps, _queueSteps(cards, nowSec)) * _postponeStepSec;
  return [
    for (final card in cards)
      _movedLater(
        card,
        isUnseen(card)
            ? unseenOffset
            : math.max(
                0,
                math.min(steps * _postponeStepSec, nowSec - card.lastReview),
              ),
      ),
  ];
}

OfflineCard _movedLater(OfflineCard card, int seconds) => card.copyWith(
  lastReview: card.lastReview + seconds,
  dueDate: card.dueDate + seconds,
);
