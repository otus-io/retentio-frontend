import 'package:retentio/models/tag.dart';

/// Local deck metadata. A deck is study-ready only when [downloadedAt] > 0.
class OfflineDeck {
  const OfflineDeck({
    required this.id,
    required this.name,
    required this.fields,
    this.rate = 0,
    this.sourceDeckId = '',
    this.sourceVersion = 0,
    this.totalReviews = 0,
    this.totalReviewsToday = 0,
    this.downloadedAt = 0,
    this.lastSyncedAt = 0,
    this.tags = const [],
    this.remoteUpdatedAt = '',
    this.cardsOutdated = false,
    this.cardsRefreshDue = 0,
  });

  final String id;
  final String name;
  final List<String> fields;
  final int rate;
  final String sourceDeckId;
  final int sourceVersion;

  /// Server counters, refreshed from `GET /api/decks/{id}` after each flush.
  final int totalReviews;
  final int totalReviewsToday;
  final int downloadedAt;
  final int lastSyncedAt;

  /// Fact tags of this deck, cached for the offline tag filter.
  final List<Tag> tags;

  /// Server `updated_at` of the deck the stored facts and media match; empty
  /// when unknown or the media is incomplete.
  final String remoteUpdatedAt;

  /// A postpone was sent to the server and the cards were not downloaded again
  /// since, so their schedule may be the old one and must not be served.
  final bool cardsOutdated;

  /// Sequence of the last queued postpone that the server answered and whose
  /// schedule was not taken over yet, 0 when there is none. Asked for again by
  /// each sync; does not keep the cards from study.
  final int cardsRefreshDue;

  bool get isReady => downloadedAt > 0;

  OfflineDeck copyWith({
    int? rate,
    int? totalReviews,
    int? totalReviewsToday,
    int? downloadedAt,
    int? lastSyncedAt,
    List<Tag>? tags,
    bool? cardsOutdated,
    int? cardsRefreshDue,
  }) => OfflineDeck(
    id: id,
    name: name,
    fields: fields,
    rate: rate ?? this.rate,
    sourceDeckId: sourceDeckId,
    sourceVersion: sourceVersion,
    totalReviews: totalReviews ?? this.totalReviews,
    totalReviewsToday: totalReviewsToday ?? this.totalReviewsToday,
    downloadedAt: downloadedAt ?? this.downloadedAt,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    tags: tags ?? this.tags,
    remoteUpdatedAt: remoteUpdatedAt,
    cardsOutdated: cardsOutdated ?? this.cardsOutdated,
    cardsRefreshDue: cardsRefreshDue ?? this.cardsRefreshDue,
  );

  factory OfflineDeck.fromJson(Map<String, dynamic> json) => OfflineDeck(
    id: '${json['id'] ?? ''}',
    name: '${json['name'] ?? ''}',
    fields: [for (final f in (json['fields'] as List? ?? const [])) '$f'],
    rate: (json['rate'] as num?)?.toInt() ?? 0,
    sourceDeckId: '${json['source_deck_id'] ?? ''}',
    sourceVersion: (json['source_version'] as num?)?.toInt() ?? 0,
    totalReviews: (json['total_reviews'] as num?)?.toInt() ?? 0,
    totalReviewsToday: (json['total_reviews_today'] as num?)?.toInt() ?? 0,
    downloadedAt: (json['downloaded_at'] as num?)?.toInt() ?? 0,
    lastSyncedAt: (json['last_synced_at'] as num?)?.toInt() ?? 0,
    tags: [
      for (final t in (json['tags'] as List? ?? const []))
        Tag.fromJson(Map<String, dynamic>.from(t as Map)),
    ],
    remoteUpdatedAt: '${json['remote_updated_at'] ?? ''}',
    cardsOutdated: json['cards_outdated'] == true,
    cardsRefreshDue: (json['cards_refresh_due'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'fields': fields,
    'rate': rate,
    'source_deck_id': sourceDeckId,
    'source_version': sourceVersion,
    'total_reviews': totalReviews,
    'total_reviews_today': totalReviewsToday,
    'downloaded_at': downloadedAt,
    'last_synced_at': lastSyncedAt,
    'tags': [for (final t in tags) t.toJson()],
    'remote_updated_at': remoteUpdatedAt,
    'cards_outdated': cardsOutdated,
    'cards_refresh_due': cardsRefreshDue,
  };
}
