import 'package:shared_preferences/shared_preferences.dart';

/// Per-deck columns whose audio autoplays (`SharedPreferences`), none by default.
class DeckAudioPrefs {
  DeckAudioPrefs._();

  static String _key(String deckId) => 'audio_autoplay_columns_$deckId';

  static Future<Set<String>> loadColumns(String deckId) async => {
    ...?(await SharedPreferences.getInstance()).getStringList(_key(deckId)),
  };

  static Future<void> saveColumns(String deckId, Set<String> columns) async {
    await (await SharedPreferences.getInstance()).setStringList(
      _key(deckId),
      columns.toList(),
    );
  }
}
