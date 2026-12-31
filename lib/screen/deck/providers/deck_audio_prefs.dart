import 'package:shared_preferences/shared_preferences.dart';

/// Per-deck audio autoplay setting (`SharedPreferences`), off by default.
class DeckAudioPrefs {
  DeckAudioPrefs._();

  static String _key(String deckId) => 'audio_autoplay_$deckId';

  static Future<bool> loadAutoplay(String deckId) async =>
      (await SharedPreferences.getInstance()).getBool(_key(deckId)) ?? false;

  static Future<void> saveAutoplay(String deckId, bool enabled) async {
    await (await SharedPreferences.getInstance()).setBool(
      _key(deckId),
      enabled,
    );
  }
}
