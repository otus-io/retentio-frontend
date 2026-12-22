/// One side of a shared suggestion: whether a recording exists, and the text
/// for a correction.
class SharedSuggestionSide {
  const SharedSuggestionSide({this.audio = false, this.text = ''});

  final bool audio;
  final String text;

  factory SharedSuggestionSide.fromJson(Object? json) {
    if (json is! Map) return const SharedSuggestionSide();
    return SharedSuggestionSide(
      audio: json['audio'] == true,
      text: json['text']?.toString() ?? '',
    );
  }
}

/// One suggestion from a trusted signer for a card of the deck.
class SharedSuggestion {
  const SharedSuggestion({
    required this.factId,
    required this.label,
    required this.aspect,
    required this.kind,
    this.preview = '',
    this.signer = '',
    this.sourceDeckName = '',
    this.before = const SharedSuggestionSide(),
    this.after = const SharedSuggestionSide(),
    this.translation = const [],
  });

  final String factId;
  final String label;

  /// `audio` or `text`.
  final String aspect;

  /// `add`, `replace` or `correct`.
  final String kind;
  final String preview;
  final String signer;
  final String sourceDeckName;
  final SharedSuggestionSide before;
  final SharedSuggestionSide after;

  /// For a correction: the card's other columns whose sign-offs it removes.
  final List<String> translation;

  bool get isCorrection => kind == 'correct';

  /// Stable id of the entry inside the deck's suggestion list.
  String get key => '$factId:$label:$aspect';

  Map<String, dynamic> get scope => {
    'scope': 'entry',
    'fact_id': factId,
    'label': label,
    'aspect': aspect,
  };

  factory SharedSuggestion.fromJson(Map<String, dynamic> json) {
    final translation = json['translation'];
    return SharedSuggestion(
      factId: json['fact_id']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      aspect: json['aspect']?.toString() ?? '',
      kind: json['kind']?.toString() ?? '',
      preview: json['preview']?.toString() ?? '',
      signer: json['signer']?.toString() ?? '',
      sourceDeckName: json['source_deck_name']?.toString() ?? '',
      before: SharedSuggestionSide.fromJson(json['before']),
      after: SharedSuggestionSide.fromJson(json['after']),
      translation: translation is List
          ? translation.map((e) => e.toString()).toList()
          : const [],
    );
  }
}

/// Counts of a deck's suggestions by status.
class SharedSuggestionSummary {
  const SharedSuggestionSummary({
    this.open = 0,
    this.accepted = 0,
    this.dismissed = 0,
    this.withdrawn = 0,
  });

  final int open;
  final int accepted;
  final int dismissed;
  final int withdrawn;

  factory SharedSuggestionSummary.fromJson(Object? json) {
    if (json is! Map) return const SharedSuggestionSummary();
    int count(String key) => (json[key] as num?)?.toInt() ?? 0;
    return SharedSuggestionSummary(
      open: count('open'),
      accepted: count('accepted'),
      dismissed: count('dismissed'),
      withdrawn: count('withdrawn'),
    );
  }
}

/// One page of suggestions.
class SharedSuggestionPage {
  const SharedSuggestionPage({
    this.summary = const SharedSuggestionSummary(),
    this.items = const [],
    this.nextCursor = '',
  });

  final SharedSuggestionSummary summary;
  final List<SharedSuggestion> items;
  final String nextCursor;

  bool get hasMore => nextCursor.isNotEmpty;

  factory SharedSuggestionPage.fromJson(Map<String, dynamic> json) {
    final items = json['items'];
    return SharedSuggestionPage(
      summary: SharedSuggestionSummary.fromJson(json['summary']),
      items: items is List
          ? items
                .whereType<Map>()
                .map((e) => SharedSuggestion.fromJson(Map.from(e)))
                .toList()
          : const [],
      nextCursor: json['next_cursor']?.toString() ?? '',
    );
  }
}

/// How an accept request sorted its entries.
class SharedAcceptResult {
  const SharedAcceptResult({
    this.accepted = 0,
    this.refreshed = 0,
    this.withdrawn = 0,
    this.failed = 0,
  });

  final int accepted;

  /// Changed since shown, so not applied.
  final int refreshed;
  final int withdrawn;
  final int failed;

  factory SharedAcceptResult.fromJson(Map<String, dynamic> json) {
    int count(String key) {
      final list = json[key];
      return list is List ? list.length : 0;
    }

    return SharedAcceptResult(
      accepted: count('accepted'),
      refreshed: count('refreshed'),
      withdrawn: count('withdrawn'),
      failed: count('failed'),
    );
  }
}
