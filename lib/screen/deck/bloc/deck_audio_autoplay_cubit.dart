import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/screen/deck/providers/deck_audio_prefs.dart';

/// Names of the columns whose audio plays by itself on one deck's study card.
class DeckAudioAutoplayCubit extends Cubit<Set<String>> {
  DeckAudioAutoplayCubit(this.deckId) : super(const {}) {
    _loaded = _load();
  }

  final String deckId;
  late final Future<void> _loaded;

  /// Kept apart from [state], which stops following once the screen closes.
  Set<String> _columns = const {};

  Future<void> _load() async {
    _columns = await DeckAudioPrefs.loadColumns(deckId);
    if (!isClosed) emit(_columns);
  }

  Future<void> setColumn(String column, bool autoplay) async {
    // A tick made while loading must not drop the saved columns.
    await _loaded;
    _columns = {..._columns};
    autoplay ? _columns.add(column) : _columns.remove(column);
    if (!isClosed) emit(_columns);
    await DeckAudioPrefs.saveColumns(deckId, _columns);
  }
}
