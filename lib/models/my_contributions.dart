/// What a deck author did with one of the signed-in user's contributions.
class ContributionOutcome {
  const ContributionOutcome({
    required this.contributionId,
    required this.sourceDeckId,
    required this.deckName,
    required this.type,
    required this.status,
    required this.factPreview,
    required this.by,
    required this.at,
    required this.seen,
  });

  final String contributionId;
  final String sourceDeckId;
  final String deckName;
  final String type;

  /// `accepted`, `resolved` or `dismissed`.
  final String status;
  final String factPreview;
  final String by;

  /// Server timestamp, kept verbatim so `seen_until` matches it exactly.
  final String at;
  final bool seen;

  /// The author fixed what this contribution reported.
  bool get isFixedReport => type == 'report' && status == 'resolved';

  /// The contribution made it into the deck (accepted, or resolved by hand).
  bool get isThanked => status == 'accepted' || status == 'resolved';

  factory ContributionOutcome.fromJson(Map<String, dynamic> json) {
    String str(String key) => json[key]?.toString() ?? '';
    return ContributionOutcome(
      contributionId: str('contribution_id'),
      sourceDeckId: str('source_deck_id'),
      deckName: str('deck_name'),
      type: str('type'),
      status: str('status'),
      factPreview: str('fact_preview'),
      by: str('by'),
      at: str('at'),
      seen: json['seen'] == true,
    );
  }
}

/// `GET /api/contributions/mine`: counts by kind across decks and recent outcomes.
class MyContributions {
  const MyContributions({
    this.counts = const {},
    this.outcomes = const [],
    this.unseen = 0,
    this.unseenByDeck = const {},
  });

  final Map<String, int> counts;

  /// Newest first.
  final List<ContributionOutcome> outcomes;
  final int unseen;

  /// Unseen outcomes per source deck id (decks with none are absent).
  final Map<String, int> unseenByDeck;

  List<ContributionOutcome> get unseenOutcomes =>
      outcomes.where((o) => !o.seen).toList();

  factory MyContributions.fromJson(Map<String, dynamic> json) {
    final counts = <String, int>{};
    if (json['counts'] case final Map raw) {
      raw.forEach((k, v) {
        if (v is num && v > 0) counts[k.toString()] = v.toInt();
      });
    }
    final outcomes = <ContributionOutcome>[
      if (json['outcomes'] case final List raw)
        for (final o in raw)
          if (o is Map)
            ContributionOutcome.fromJson(Map<String, dynamic>.from(o)),
    ];
    final unseen = json['unseen'];
    final unseenByDeck = <String, int>{};
    if (json['unseen_by_deck'] case final Map raw) {
      raw.forEach((k, v) {
        if (v is num && v > 0) unseenByDeck[k.toString()] = v.toInt();
      });
    }
    return MyContributions(
      counts: counts,
      outcomes: outcomes,
      unseen: unseen is num ? unseen.toInt() : 0,
      unseenByDeck: unseenByDeck,
    );
  }
}
