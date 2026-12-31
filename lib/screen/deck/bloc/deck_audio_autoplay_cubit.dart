import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/screen/deck/providers/deck_audio_prefs.dart';

/// Names of the columns whose audio plays by itself on one deck's study card.
class DeckAudioAutoplayCubit extends Cubit<Set<String>> {
  DeckAudioAutoplayCubit(this.deckId) : super(const {}) {
    _loaded = _load();
  }

  final String deckId;
  late final Future<void> _loaded;

  Future<void> _load() async {
    final columns = await DeckAudioPrefs.loadColumns(deckId);
    if (!isClosed) emit(columns);
  }

  Future<void> setColumn(String column, bool autoplay) async {
    // A tick made while loading must not drop the saved columns.
    await _loaded;
    final columns = {...state};
    autoplay ? columns.add(column) : columns.remove(column);
    emit(columns);
    await DeckAudioPrefs.saveColumns(deckId, columns);
  }
}
