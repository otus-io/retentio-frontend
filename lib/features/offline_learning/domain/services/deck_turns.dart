import 'dart:async';

/// Runs the actions of one deck one after the other. An action must not start
/// another one of the same deck and wait for it.
class DeckTurns {
  final Map<String, Future<void>> _last = {};

  /// Runs [action] once the deck's earlier ones are done, also failed ones.
  Future<T> run<T>(String deckId, Future<T> Function() action) async {
    final before = _last[deckId];
    final done = Completer<void>();
    final turn = _last[deckId] = done.future;
    try {
      await before;
      return await action();
    } finally {
      if (identical(_last[deckId], turn)) _last.remove(deckId);
      done.complete();
    }
  }
}
