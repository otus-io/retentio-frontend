import 'dart:convert';

import 'package:retentio/features/deck_study/domain/entities/recent_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The cards reviewed last in each deck on this device, newest first, one entry
/// per card. Holds ids and times only, no card text.
class RecentReviewLog {
  const RecentReviewLog();

  static const maxEntries = 20;

  static String storageKey(String deckId) => 'recent_reviews_$deckId';

  Future<List<RecentReview>> load(String deckId) async =>
      _read(await SharedPreferences.getInstance(), deckId);

  Future<void> add(String deckId, RecentReview review) async {
    final prefs = await SharedPreferences.getInstance();
    await _write(prefs, deckId, [
      review,
      for (final r in _read(prefs, deckId))
        if (r.cardId != review.cardId) r,
    ]);
  }

  /// Replaces the entry of the same review, which keeps its place.
  Future<void> update(String deckId, RecentReview review) async {
    final prefs = await SharedPreferences.getInstance();
    await _write(prefs, deckId, [
      for (final r in _read(prefs, deckId))
        r.cardId == review.cardId && r.reviewedAt == review.reviewedAt
            ? review
            : r,
    ]);
  }

  static Future<void> _write(
    SharedPreferences prefs,
    String deckId,
    List<RecentReview> reviews,
  ) => prefs.setString(
    storageKey(deckId),
    jsonEncode([for (final r in reviews.take(maxEntries)) r.toJson()]),
  );

  static List<RecentReview> _read(SharedPreferences prefs, String deckId) {
    final stored = prefs.getString(storageKey(deckId));
    if (stored == null) return const [];
    return [
      for (final r in jsonDecode(stored) as List)
        RecentReview.fromJson(r as Map<String, dynamic>),
    ];
  }
}
