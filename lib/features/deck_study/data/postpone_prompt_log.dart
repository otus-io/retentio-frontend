import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which decks' postpone prompts were answered today, so each deck
/// asks at most once per local day. Only the latest day is kept.
class PostponePromptLog {
  const PostponePromptLog();

  /// `[local date, deck id, deck id, …]`
  static const storageKey = 'postpone_prompt_answered';

  Future<bool> isAnswered(String deckId, DateTime now) async {
    final prefs = await SharedPreferences.getInstance();
    return _decksOf(prefs, now).contains(deckId);
  }

  Future<void> recordAnswer(String deckId, DateTime now) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(storageKey, [
      localDay(now),
      ...{..._decksOf(prefs, now), deckId},
    ]);
  }

  static List<String> _decksOf(SharedPreferences prefs, DateTime now) {
    final stored = prefs.getStringList(storageKey) ?? const [];
    return stored.firstOrNull == localDay(now) ? stored.sublist(1) : const [];
  }

  /// Local calendar date, `2026-12-27`.
  static String localDay(DateTime now) =>
      now.toLocal().toIso8601String().substring(0, 10);
}
