import 'package:json_annotation/json_annotation.dart';

part 'deck.g.dart';

const DeckStats _emptyDeckStats = DeckStats(
  cardsCount: 0,
  factsCount: 0,
  unseenCards: 0,
  reviewedCards: 0,
  dueCards: 0,
  hiddenCards: 0,
  newCardsToday: 0,
  totalReviews: 0,
  totalReviewsToday: 0,
  lastReviewedAt: 0,
);

@JsonSerializable()
class DeckOwner {
  const DeckOwner({
    @JsonKey(defaultValue: '') required this.username,
    @JsonKey(defaultValue: '') required this.email,
  });

  final String username;
  final String email;

  factory DeckOwner.fromJson(Map<String, dynamic> json) =>
      _$DeckOwnerFromJson(json);

  Map<String, dynamic> toJson() => _$DeckOwnerToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class DeckStats {
  const DeckStats({
    @JsonKey(defaultValue: 0) required this.cardsCount,
    @JsonKey(defaultValue: 0) required this.factsCount,
    @JsonKey(defaultValue: 0) required this.unseenCards,
    @JsonKey(defaultValue: 0) required this.reviewedCards,
    @JsonKey(defaultValue: 0) required this.dueCards,
    @JsonKey(defaultValue: 0) required this.hiddenCards,
    @JsonKey(defaultValue: 0) required this.newCardsToday,
    @JsonKey(defaultValue: 0) required this.totalReviews,
    @JsonKey(defaultValue: 0) required this.totalReviewsToday,
    @JsonKey(defaultValue: 0, fromJson: _intFromJson)
    required this.lastReviewedAt,
    @JsonKey(defaultValue: 0) this.rememberedCards = 0,
  });

  final int cardsCount;
  final int factsCount;
  final int unseenCards;
  final int reviewedCards;
  final int dueCards;
  final int hiddenCards;
  final int newCardsToday;
  final int totalReviews;
  final int totalReviewsToday;
  final int lastReviewedAt;

  /// Hidden cards and cards with an interval of at least 28 days.
  final int rememberedCards;

  factory DeckStats.fromJson(Map<String, dynamic> json) =>
      _$DeckStatsFromJson(json);

  Map<String, dynamic> toJson() => _$DeckStatsToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class Deck {
  const Deck({
    @JsonKey(defaultValue: '') required this.id,
    @JsonKey(defaultValue: '') required this.name,
    @JsonKey(defaultValue: '') this.description = '',
    this.stats = _emptyDeckStats,
    @JsonKey(defaultValue: 0) required this.rate,
    this.owner = const DeckOwner(username: 'unknown', email: ''),
    @JsonKey(defaultValue: <String>[]) required this.fields,
    @JsonKey(defaultValue: 0) required this.minInterval,
    @JsonKey(defaultValue: 0) required this.defInterval,
    @JsonKey(defaultValue: 0) required this.maxInterval,
    this.fieldTags = const [],
    this.sourceDeckId = '',
    this.sourceVersion = 0,
    this.publishedVersion = 0,
    this.visibility = '',
    this.qaVerified = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String description;
  final DeckStats stats;
  final int rate;
  @JsonKey(fromJson: _ownerFromJson, toJson: _ownerToJson)
  final DeckOwner owner;
  final List<String> fields;

  /// Optional match tag per column (`''` = untagged), parallel to [fields].
  final List<String> fieldTags;
  final int minInterval;
  final int defInterval;
  final int maxInterval;

  /// Set when this deck is an import copy of a published source deck.
  final String sourceDeckId;

  /// Import decks: pinned snapshot version. Source decks: unused (0).
  @JsonKey(defaultValue: 0)
  final int sourceVersion;

  /// Source decks: latest published snapshot version (`0` = never published).
  @JsonKey(defaultValue: 0)
  final int publishedVersion;

  /// Source decks: `private` or `public`.
  @JsonKey(defaultValue: '')
  final String visibility;

  /// Every text/audio field is human-verified (owner; imports: owner or the
  /// source author).
  @JsonKey(defaultValue: false)
  final bool qaVerified;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isImported => sourceDeckId.isNotEmpty;

  /// Source deck that has at least one published snapshot.
  bool get isPublishedSource => !isImported && publishedVersion > 0;

  Deck copyWith({
    int? rate,
    String? name,
    String? description,
    int? publishedVersion,
    String? visibility,
    List<String>? fieldTags,
    List<String>? fields,
  }) => Deck(
    id: id,
    name: name ?? this.name,
    description: description ?? this.description,
    stats: stats,
    rate: rate ?? this.rate,
    owner: owner,
    fields: fields ?? this.fields,
    fieldTags: fieldTags ?? this.fieldTags,
    minInterval: minInterval,
    defInterval: defInterval,
    maxInterval: maxInterval,
    sourceDeckId: sourceDeckId,
    sourceVersion: sourceVersion,
    publishedVersion: publishedVersion ?? this.publishedVersion,
    visibility: visibility ?? this.visibility,
    qaVerified: qaVerified,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  factory Deck.fromJson(Map<String, dynamic> json) =>
      _$DeckFromJson(_normalizeDeckJson(json));

  Map<String, dynamic> toJson() => _$DeckToJson(this);

  double get progress {
    if (stats.cardsCount == 0) return 0.0;
    final learned = stats.cardsCount - stats.unseenCards;
    return (learned / stats.cardsCount * 100).clamp(0.0, 100.0);
  }

  int get totalCards => stats.cardsCount;

  int get learnedCards => stats.cardsCount - stats.unseenCards;

  /// Started cards that are not remembered yet.
  int get learningCards => learnedCards - stats.rememberedCards;

  int get reviewCards => stats.dueCards;
}

int _intFromJson(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

DeckOwner _ownerFromJson(dynamic owner) {
  if (owner is DeckOwner) {
    return owner;
  }
  if (owner is String) {
    return DeckOwner(username: owner, email: '');
  }
  if (owner is Map<String, dynamic>) {
    return DeckOwner.fromJson(owner);
  }
  if (owner is Map) {
    return DeckOwner.fromJson(Map<String, dynamic>.from(owner));
  }
  return const DeckOwner(username: 'unknown', email: '');
}

Map<String, dynamic> _ownerToJson(DeckOwner owner) => owner.toJson();

Map<String, dynamic> _normalizeDeckJson(Map<String, dynamic> raw) {
  final json = Map<String, dynamic>.from(raw);

  final fieldsData = json['fields'] ?? json['field'];
  if (fieldsData is List) {
    json['fields'] = fieldsData.map((e) => e?.toString() ?? '').toList();
  } else {
    json['fields'] = <String>[];
  }

  final stats = json['stats'];
  if (stats is Map<String, dynamic>) {
    json['stats'] = stats;
  } else if (stats is Map) {
    json['stats'] = Map<String, dynamic>.from(stats);
  } else {
    json['stats'] = <String, dynamic>{};
  }

  final description = json['description'];
  json['description'] = description is String ? description : '';
  json['qa_verified'] = json['qa_verified'] == true;

  return json;
}
