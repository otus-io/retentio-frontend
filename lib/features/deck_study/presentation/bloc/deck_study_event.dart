import 'package:equatable/equatable.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/models/card.dart';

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

/// Goes back to the due cards: "Stop" while studying more, or "Continue" once
/// a card is due again.
class DeckStudyDueRequested extends DeckStudyEvent {
  const DeckStudyDueRequested();
}

/// A choice on the done screen. [batchSize] is the number of cards to learn
/// with [StudyMode.unseen].
class DeckStudyMoreRequested extends DeckStudyEvent {
  const DeckStudyMoreRequested(this.mode, {this.batchSize = 0});

  final StudyMode mode;
  final int batchSize;

  @override
  List<Object?> get props => [mode, batchSize];
}

/// The user opens the tag list, which is refreshed meanwhile.
class DeckStudyTagsRequested extends DeckStudyEvent {
  const DeckStudyTagsRequested();
}

/// The tag studied by is no longer on any card of the deck.
class DeckStudyActiveTagRemoved extends DeckStudyEvent {
  const DeckStudyActiveTagRemoved(this.tagId);

  final String tagId;

  @override
  List<Object?> get props => [tagId];
}

/// The schedule or visibility of [cardId] was changed outside of the study.
class DeckStudyCardChanged extends DeckStudyEvent {
  const DeckStudyCardChanged(this.cardId);

  final String cardId;

  @override
  List<Object?> get props => [cardId];
}

class DeckStudyReloadRequested extends DeckStudyEvent {
  const DeckStudyReloadRequested();
}

/// The deck's local copy was re-downloaded after an edit.
class DeckStudyLocalCopyResynced extends DeckStudyEvent {
  const DeckStudyLocalCopyResynced();
}

class DeckStudyDeleteCardRequested extends DeckStudyEvent {
  const DeckStudyDeleteCardRequested(this.cardId, {this.card});

  final String cardId;

  /// The card as it was shown when asked for, which a reload may replace.
  final Card? card;

  @override
  List<Object?> get props => [cardId, card];
}

/// The app is active again with the deck still open.
class DeckStudyReturned extends DeckStudyEvent {
  const DeckStudyReturned({this.away = Duration.zero});

  /// How long the app was inactive.
  final Duration away;

  @override
  List<Object?> get props => [away];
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
