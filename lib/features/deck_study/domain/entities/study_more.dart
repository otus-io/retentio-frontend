import 'dart:math';

import 'package:equatable/equatable.dart';

/// Which cards to study, as the `mode` parameter of `GET /api/decks/{id}/card`.
enum StudyMode {
  /// Due cards.
  due,

  /// Due cards, then seen cards last reviewed at least [reviewAheadMinSec] ago.
  ahead,

  /// Due cards, then every other seen card.
  again,

  /// Unseen cards that are not due yet.
  unseen,
}

/// How long ago a card must have been reviewed to be offered before it is due.
const reviewAheadMinSec = 12 * Duration.secondsPerHour;

/// What can be studied next when no card is due (`meta.more`). Hidden and
/// corrupt cards are not counted.
class StudyMore extends Equatable {
  const StudyMore({
    required this.unseen,
    required this.ahead,
    required this.seen,
    required this.deckDue,
    required this.deckUnseen,
    required this.nextDueIn,
  });

  /// Null when the response has no `meta.more`: there is nothing to study.
  static StudyMore? tryFromMeta(dynamic meta) {
    final more = meta is Map ? meta['more'] : null;
    if (more is! Map) return null;
    int read(String key) => (more[key] as num?)?.toInt() ?? 0;
    return StudyMore(
      unseen: read('unseen'),
      ahead: read('ahead'),
      seen: read('seen'),
      deckDue: read('deck_due'),
      deckUnseen: read('deck_unseen'),
      nextDueIn: read('next_due_in'),
    );
  }

  /// Unseen cards not due yet, within the tag filter.
  final int unseen;

  /// Seen cards that can be reviewed ahead, within the tag filter.
  final int ahead;

  /// All seen cards, within the tag filter.
  final int seen;

  /// Due cards in the whole deck.
  final int deckDue;

  /// Unseen cards not due yet in the whole deck.
  final int deckUnseen;

  /// Seconds from the response until the next card is due, 0 once it is.
  final int nextDueIn;

  /// The same counts [elapsed] later.
  StudyMore after(Duration elapsed) => StudyMore(
    unseen: unseen,
    ahead: ahead,
    seen: seen,
    deckDue: deckDue,
    deckUnseen: deckUnseen,
    nextDueIn: max(0, nextDueIn - elapsed.inSeconds),
  );

  @override
  List<Object?> get props => [
    unseen,
    ahead,
    seen,
    deckDue,
    deckUnseen,
    nextDueIn,
  ];
}
