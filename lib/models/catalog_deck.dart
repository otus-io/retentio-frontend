import 'package:json_annotation/json_annotation.dart';

part 'catalog_deck.g.dart';

@JsonSerializable(fieldRename: FieldRename.snake)
class CatalogDeck {
  const CatalogDeck({
    required this.id,
    required this.name,
    this.description,
    required this.owner,
    required this.fields,
    required this.publishedVersion,
    required this.factCount,
    this.cardCount,
    required this.deckTagNames,
    this.publishedAt,
    this.qaVerified = false,
    this.contributors = const [],
    this.contributorCount = 0,
    this.contributorCounts = const {},
    this.importCount = 0,
    this.ownerDisplayName,
    this.contributorDisplayNames = const {},
  });

  final String id;
  final String name;
  final String? description;
  final String owner;
  @JsonKey(defaultValue: <String>[])
  final List<String> fields;
  final int publishedVersion;
  final int factCount;

  /// Cards in the snapshot (one per stored template); null from servers that predate it.
  final int? cardCount;

  /// Cards to show users, falling back to [factCount] when [cardCount] is missing.
  int get cardTotal => cardCount ?? factCount;
  @JsonKey(name: 'deck_tag_names', defaultValue: <String>[])
  final List<String> deckTagNames;
  final DateTime? publishedAt;

  /// The author human-verified every text/audio field of the source deck's
  /// current facts.
  @JsonKey(fromJson: _isTrue)
  final bool qaVerified;

  /// Up to 10 importers whose contributions the author accepted (detail only).
  @JsonKey(defaultValue: <String>[])
  final List<String> contributors;

  /// Everyone credited, which can exceed [contributors].
  @JsonKey(defaultValue: 0)
  final int contributorCount;

  /// Accepted contributions by kind (`total`, `new_clips`, …) for listed
  /// [contributors]; names credited before counts existed have no entry.
  @JsonKey(fromJson: _countsByName)
  final Map<String, Map<String, int>> contributorCounts;

  /// Total imports ever; deleting an import does not lower it.
  @JsonKey(defaultValue: 0)
  final int importCount;

  /// The display name the author chose; null when unset.
  final String? ownerDisplayName;

  /// Display names of listed [contributors] who chose one.
  @JsonKey(defaultValue: <String, String>{})
  final Map<String, String> contributorDisplayNames;

  /// The author's display name, or their username.
  String get ownerName => switch (ownerDisplayName) {
    final name? when name.isNotEmpty => name,
    _ => owner,
  };

  /// The author as shown: their display name, or `@username`.
  String get ownerLabel => _userLabel(ownerDisplayName, owner);

  /// A listed contributor as shown: their display name, or `@username`.
  String contributorLabel(String username) =>
      _userLabel(contributorDisplayNames[username], username);

  factory CatalogDeck.fromJson(Map<String, dynamic> json) =>
      _$CatalogDeckFromJson(json);

  Map<String, dynamic> toJson() => _$CatalogDeckToJson(this);
}

String _userLabel(String? displayName, String username) =>
    displayName == null || displayName.isEmpty ? '@$username' : displayName;

/// Only a JSON `true` counts; strings, numbers and `null` read as false.
bool _isTrue(Object? value) => value == true;

/// Keeps positive numeric counts; anything malformed reads as no count.
Map<String, Map<String, int>> _countsByName(Object? value) => {
  if (value is Map)
    for (final MapEntry(:key, value: kinds) in value.entries)
      if (kinds is Map)
        key.toString(): {
          for (final MapEntry(key: kind, value: n) in kinds.entries)
            if (n is num && n > 0) kind.toString(): n.toInt(),
        },
};
