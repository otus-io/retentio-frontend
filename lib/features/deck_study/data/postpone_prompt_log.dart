import 'package:retentio/features/deck_study/data/daily_log.dart';

/// Remembers which decks' postpone prompts were answered today, so each deck
/// asks at most once per local day.
class PostponePromptLog {
  const PostponePromptLog();

  static const storageKey = 'postpone_prompt_answered';
  static const _log = DailyLog(storageKey);

  Future<bool> isAnswered(String deckId, DateTime now) =>
      _log.contains(deckId, now);

  Future<void> recordAnswer(String deckId, DateTime now) =>
      _log.add(deckId, now);

  static String localDay(DateTime now) => DailyLog.localDay(now);
}
