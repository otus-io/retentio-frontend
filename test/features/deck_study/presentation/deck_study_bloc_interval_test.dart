import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_event.dart';

import '../../../helpers/card_test_samples.dart';
import '../../../helpers/fake_deck_study_bloc.dart';

void main() {
  group('DeckStudyBloc interval selection', () {
    test('clamps the selected interval to the state range', () async {
      final harness = FakeDeckStudyBlocHarness(
        deckId: 'deck-1',
        loadResults: [
          DeckStudyLoadResult(cardDetail: sampleCardDetail(id: 'card-a')),
        ],
      );
      addTearDown(harness.dispose);
      await pumpEventQueue();

      final state = harness.bloc.state;
      final min = state.minInterval;
      final max = state.maxInterval;

      harness.bloc.add(DeckStudyIntervalSelected(max + 1));
      await pumpEventQueue();
      expect(harness.bloc.state.selectedInterval, max);

      harness.bloc.add(DeckStudyIntervalSelected(min - 1));
      await pumpEventQueue();
      expect(harness.bloc.state.selectedInterval, min);

      final mid = (min + max) / 2;
      harness.bloc.add(DeckStudyIntervalSelected(mid));
      await pumpEventQueue();
      expect(harness.bloc.state.selectedInterval, mid);
    });

    test('keeps the default interval as midInterval', () async {
      final harness = FakeDeckStudyBlocHarness(
        deckId: 'deck-1',
        loadResults: [
          DeckStudyLoadResult(cardDetail: sampleCardDetail(id: 'card-a')),
          const DeckStudyLoadResult(cardDetail: null),
        ],
      );
      addTearDown(harness.dispose);
      await pumpEventQueue();

      final state = harness.bloc.state;
      expect(state.midInterval, greaterThan(state.minInterval));
      expect(state.midInterval, lessThan(state.maxInterval));
      expect(state.midInterval, state.selectedInterval);

      harness.bloc.add(const DeckStudyNextCardRequested());
      await pumpEventQueue();
      expect(harness.bloc.state.cardDetail, isNull);
      expect(harness.bloc.state.midInterval, 0);
    });
  });
}
