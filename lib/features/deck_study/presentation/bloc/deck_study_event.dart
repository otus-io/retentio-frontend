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
  const DeckStudyIntervalSelected(this.intervalSeconds);

  final double intervalSeconds;

  @override
  List<Object?> get props => [intervalSeconds];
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

class DeckStudyTagFilterChanged extends DeckStudyEvent {
  const DeckStudyTagFilterChanged(this.tagId);

  /// `null` means "show all" (no filter).
  final String? tagId;

  @override
  List<Object?> get props => [tagId];
}
