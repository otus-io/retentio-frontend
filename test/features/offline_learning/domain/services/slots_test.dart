import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/offline_learning/domain/services/slots.dart';

void main() {
  test('runs at most the given number at once, the rest in order', () async {
    final slots = Slots(2);
    final gates = [for (var i = 0; i < 4; i++) Completer<int>()];
    final started = <int>[];
    final results = [
      for (var i = 0; i < 4; i++)
        slots.run(() {
          started.add(i);
          return gates[i].future;
        }),
    ];
    await pumpEventQueue();
    expect(started, [0, 1]);

    gates[1].complete(1);
    await pumpEventQueue();
    expect(started, [0, 1, 2]);

    for (final i in [0, 2, 3]) {
      gates[i].complete(i);
    }
    expect(await Future.wait(results), [0, 1, 2, 3]);
    expect(started, [0, 1, 2, 3]);
  });

  test('a cancelled wait never runs and takes no slot', () async {
    final slots = Slots(1);
    final gate = Completer<void>();
    final cancel = Completer<void>();
    var ran = false;
    final holding = slots.run(() => gate.future, cancel: cancel.future);
    final cancelled = expectLater(
      slots.run(() async => ran = true, cancel: cancel.future),
      throwsA(isA<SlotCancelled>()),
    );
    final waiting = slots.run(() async => 'waited');

    // The action holding the slot goes on.
    cancel.complete();
    await cancelled;
    gate.complete();
    await holding;

    expect(ran, isFalse);
    expect(await waiting, 'waited');
    expect(await slots.run(() async => 'later'), 'later');
  });

  test('a failed action frees its slot, also for later ones', () async {
    final slots = Slots(1);
    final failed = slots.run<void>(() async => throw StateError('boom'));
    final waiting = slots.run(() async => 'waited');

    await expectLater(failed, throwsStateError);
    expect(await waiting, 'waited');
    expect(await slots.run(() async => 'later'), 'later');
  });
}
