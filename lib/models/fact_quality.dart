import 'dart:math';

import 'package:retentio/models/fact.dart';

/// One editorial score on a fact entry aspect (`text` / `audio`).
class FactQualityAspect {
  const FactQualityAspect({required this.score, required this.model, this.by});

  final int score;
  final String model;

  /// Who signed off a human aspect. Echoed on PUT for scores kept as stored
  /// (inactive columns, others' sign-offs on unchecked columns). Checked
  /// columns re-sign without it; the server stamps the caller and keeps
  /// another reviewer's sign-off that still counts.
  final String? by;

  bool get isHuman => model == FactQuality.humanModel;

  /// A human sign-off that counts as verified (`human` / 10).
  bool get countsAsSignOff => isHuman && score == FactQuality.humanScore;

  Map<String, dynamic> toJson() => {
    'score': score,
    'model': model,
    if (by != null && by!.isNotEmpty) 'by': by,
  };
}

/// Quality record of one fact (`/api/decks/{id}/facts/{factId}/quality`).
class FactQuality {
  const FactQuality({required this.entries});

  static const String humanModel = 'human';
  static const int humanScore = 10;
  static const String aspectText = 'text';
  static const String aspectAudio = 'audio';

  /// Entry index → aspect name → score.
  final Map<int, Map<String, FactQualityAspect>> entries;

  factory FactQuality.fromJson(Map<String, dynamic> json) {
    final parsed = <int, Map<String, FactQualityAspect>>{};
    final raw = json['entries'];
    if (raw is Map) {
      raw.forEach((key, value) {
        final index = int.tryParse(key.toString());
        if (index == null || index < 0 || value is! Map) return;
        final aspects = <String, FactQualityAspect>{};
        for (final aspect in const [aspectText, aspectAudio]) {
          final scoreRaw = value[aspect];
          if (scoreRaw is! Map) continue;
          final score = _toInt(scoreRaw['score']);
          final model = scoreRaw['model']?.toString() ?? '';
          if (score == null || model.isEmpty) continue;
          final by = scoreRaw['by']?.toString();
          aspects[aspect] = FactQualityAspect(
            score: score,
            model: model,
            by: by == null || by.isEmpty ? null : by,
          );
        }
        if (aspects.isNotEmpty) parsed[index] = aspects;
      });
    }
    return FactQuality(entries: parsed);
  }

  Map<String, FactQualityAspect> aspectsAt(int index) =>
      entries[index] ?? const {};
}

/// Human-verification counters from `/api/decks/{id}/quality/stats`.
class FactQualityStats {
  const FactQualityStats({
    required this.verifiedAspects,
    required this.totalAspects,
    this.totalFacts = 0,
    this.editedCount = 0,
    this.columns = const {},
  });

  final int verifiedAspects;
  final int totalAspects;

  /// Facts with at least one text/audio aspect to verify (0 when not sent).
  final int totalFacts;

  /// Distinct facts with a new `fact_edit` contribution on this deck.
  final int editedCount;

  /// Entry index → human-verification progress for that column.
  final Map<int, FactQualityColumnStats> columns;

  FactQualityColumnStats? columnAt(int index) => columns[index];

  factory FactQualityStats.fromJson(Map<String, dynamic> json) {
    final columns = <int, FactQualityColumnStats>{};
    final rawColumns = json['columns'];
    if (rawColumns is Map) {
      rawColumns.forEach((key, value) {
        final index = int.tryParse(key.toString());
        if (index == null || index < 0 || value is! Map) return;
        columns[index] = FactQualityColumnStats.fromJson(
          Map<String, dynamic>.from(value),
        );
      });
    }
    return FactQualityStats(
      verifiedAspects: _toInt(json['verified_aspects']) ?? 0,
      totalAspects: _toInt(json['total_aspects']) ?? 0,
      totalFacts: _toInt(json['total_facts']) ?? 0,
      editedCount: _toInt(json['edited_count']) ?? 0,
      columns: columns,
    );
  }
}

/// Per-column human-verification counters from quality stats.
class FactQualityColumnStats {
  const FactQualityColumnStats({
    required this.verifiedAspects,
    required this.totalAspects,
  });

  final int verifiedAspects;
  final int totalAspects;

  /// Every text/audio aspect in the column is human-verified.
  bool get isComplete => totalAspects > 0 && verifiedAspects >= totalAspects;

  /// Rounded progress; never shows 100 before [isComplete] (199/200 → 99).
  int get completionPercent {
    if (totalAspects == 0) return 0;
    if (isComplete) return 100;
    return min(99, ((verifiedAspects * 100) / totalAspects).round());
  }

  factory FactQualityColumnStats.fromJson(Map<String, dynamic> json) =>
      FactQualityColumnStats(
        verifiedAspects: _toInt(json['verified_aspects']) ?? 0,
        totalAspects: _toInt(json['total_aspects']) ?? 0,
      );
}

/// Aspects a reviewer can sign off on for one column; empty when nothing to score.
List<String> qaScoreableAspects(FactEntry entry) => [
  if (entry.text.trim().isNotEmpty) FactQuality.aspectText,
  if (entry.audio.trim().isNotEmpty) FactQuality.aspectAudio,
];

/// Active columns whose every scoreable aspect already has a human sign-off
/// (`human` / [FactQuality.humanScore], the only score that counts).
Set<int> qaHumanVerifiedIndexes({
  FactQuality? quality,
  required List<FactEntry> entries,
  required Set<int> activeColumnIndexes,
}) => {
  for (var i = 0; i < entries.length; i++)
    if (activeColumnIndexes.contains(i) &&
        qaScoreableAspects(entries[i]).isNotEmpty &&
        qaScoreableAspects(entries[i]).every(
          (aspect) => quality?.aspectsAt(i)[aspect]?.countsAsSignOff ?? false,
        ))
      i,
};

/// `entries` body for the quality PUT (whole record is replaced).
///
/// Checked columns get a fresh `human` / [FactQuality.humanScore] on every
/// scoreable aspect; the server keeps another reviewer's sign-off that still
/// counts. Other prior scores are kept, except that unchecking a column
/// withdraws [signer]'s own (or unsigned) sign-offs; others' stay.
Map<String, dynamic> qaMergedQualityEntries({
  FactQuality? quality,
  required List<FactEntry> entries,
  required Set<int> checkedIndexes,
  Set<int>? activeColumnIndexes,
  String? signer,
}) {
  final merged = <String, dynamic>{};
  for (var i = 0; i < entries.length; i++) {
    if (activeColumnIndexes != null && !activeColumnIndexes.contains(i)) {
      final preserved = quality?.aspectsAt(i) ?? const {};
      if (preserved.isNotEmpty) {
        merged['$i'] = {
          for (final entry in preserved.entries)
            entry.key: entry.value.toJson(),
        };
      }
      continue;
    }
    final stored = quality?.aspectsAt(i) ?? const {};
    final aspects = <String, FactQualityAspect>{};
    if (checkedIndexes.contains(i)) {
      for (final aspect in qaScoreableAspects(entries[i])) {
        aspects[aspect] = const FactQualityAspect(
          score: FactQuality.humanScore,
          model: FactQuality.humanModel,
        );
      }
    }
    stored.forEach((aspect, score) {
      if (aspects.containsKey(aspect)) return;
      if (score.countsAsSignOff && (score.by == null || score.by == signer)) {
        return;
      }
      aspects[aspect] = score;
    });
    if (aspects.isNotEmpty) {
      merged['$i'] = {
        for (final entry in aspects.entries) entry.key: entry.value.toJson(),
      };
    }
  }
  return merged;
}

int? _toInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}
