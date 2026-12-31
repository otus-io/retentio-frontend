import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/screen/deck/providers/deck_audio_prefs.dart';

/// Whether the study card of one deck plays its audio by itself.
class DeckAudioAutoplayCubit extends Cubit<bool> {
  DeckAudioAutoplayCubit(this.deckId) : super(false) {
    _load();
  }

  final String deckId;
  bool _toggled = false;

  Future<void> _load() async {
    final enabled = await DeckAudioPrefs.loadAutoplay(deckId);
    // A tap made while loading wins over the saved value.
    if (!isClosed && !_toggled) emit(enabled);
  }

  Future<void> toggle() async {
    _toggled = true;
    emit(!state);
    await DeckAudioPrefs.saveAutoplay(deckId, state);
  }
}
