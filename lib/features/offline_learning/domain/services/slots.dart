import 'dart:async';
import 'dart:collection';

/// Thrown by [Slots.run] when its wait was cancelled; the action never ran.
class SlotCancelled implements Exception {}

/// Lets at most a fixed number of actions run at once; the others wait and
/// start in the order they came.
class Slots {
  Slots(this._free);

  int _free;
  final Queue<Completer<void>> _waiting = Queue();

  /// Runs [action] once a slot is free. An action must not wait for another
  /// slot of the same [Slots]. [cancel] completing ends a wait for a slot.
  Future<T> run<T>(Future<T> Function() action, {Future<void>? cancel}) async {
    if (_free > 0) {
      _free--;
    } else {
      final turn = Completer<void>();
      _waiting.add(turn);
      unawaited(
        cancel?.then((_) {
          // Not waiting any more once the slot is handed over.
          if (_waiting.remove(turn)) turn.completeError(SlotCancelled());
        }),
      );
      await turn.future;
    }
    try {
      return await action();
    } finally {
      // Hands the slot to the next action, if any waits.
      if (_waiting.isNotEmpty) {
        _waiting.removeFirst().complete();
      } else {
        _free++;
      }
    }
  }
}
