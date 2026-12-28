import 'package:equatable/equatable.dart';

sealed class DeckStudyEvent extends Equatable {
  const DeckStudyEvent();

  @override
  List<Object?> get props => const [];
}

class DeckStudyStarted extends DeckStudyEvent {
  const DeckStudyStarted();
}

class DeckStudyIntervalSelected extends DeckStudyEvent {
  const DeckStudyIntervalSelected(this.intervalSeconds, {this.cardId});

  final double intervalSeconds;

  /// When set, the interval is dropped unless this is still the current card.
  final String? cardId;

  @override
  List<Object?> get props => [intervalSeconds, cardId];
}

class DeckStudyNextCardRequested extends DeckStudyEvent {
  const DeckStudyNextCardRequested({this.hideCurrentCard = false, this.cardId});

  final bool hideCurrentCard;

  /// When set, the request is dropped unless this is still the current card.
  final String? cardId;

  @override
  List<Object?> get props => [hideCurrentCard, cardId];
}

class DeckStudyReviewAgainRequested extends DeckStudyEvent {
  const DeckStudyReviewAgainRequested();
}

class DeckStudyReloadRequested extends DeckStudyEvent {
  const DeckStudyReloadRequested();
}

/// The deck's local copy was re-downloaded after an edit.
class DeckStudyLocalCopyResynced extends DeckStudyEvent {
  const DeckStudyLocalCopyResynced();
}

class DeckStudyDeleteCurrentCardRequested extends DeckStudyEvent {
  const DeckStudyDeleteCurrentCardRequested();
}

/// The app is active again with the deck still open.
class DeckStudyReturned extends DeckStudyEvent {
  const DeckStudyReturned();
}

/// "Skip time" in the postpone prompt.
class DeckStudyPostponeRequested extends DeckStudyEvent {
  const DeckStudyPostponeRequested(this.steps);

  final int steps;

  @override
  List<Object?> get props => [steps];
}

/// "Don't skip" in the postpone prompt.
class DeckStudyPostponeDeclined extends DeckStudyEvent {
  const DeckStudyPostponeDeclined();
}

class DeckStudyTagFilterChanged extends DeckStudyEvent {
  const DeckStudyTagFilterChanged(this.tagId);

  /// `null` means "show all" (no filter).
  final String? tagId;

  @override
  List<Object?> get props => [tagId];
}
