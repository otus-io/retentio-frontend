import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/data/repositories/deck_study_legacy_service_repository.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/services/apis/card_service.dart';

import '../../../helpers/card_test_samples.dart';

void main() {
  group('DeckStudyLegacyServiceRepository', () {
    test(
      'loadNextDueCard loads tag-scoped card and due counts when tag filter is active',
      () async {
        var cardsStatsCalls = 0;
        final repository = DeckStudyLegacyServiceRepository(
          loadNextDueCardFn: (_, {tagId, mode}) async =>
              const NextDueCardResult(),
          getCardsStatsFn: (deckId, {tagId}) async {
            cardsStatsCalls += 1;
            expect(deckId, 'deck-1');
            expect(tagId, 'tag-1');
            return const DeckCardsStats(totalCards: 12, dueCards: 4);
          },
        );

        final result = await repository.loadNextDueCard(
          deckId: 'deck-1',
          tagId: 'tag-1',
        );

        expect(result.cardDetail, isNull);
        expect(result.refreshedCardsCount, 12);
        expect(result.refreshedDueCardsCount, 4);
        expect(cardsStatsCalls, 1);
      },
    );

    test(
      'loadNextDueCard skips deck refresh when tag filter has no cards',
      () async {
        var deckDetailCalls = 0;
        final repository = DeckStudyLegacyServiceRepository(
          getDeckDetailFn: (_) async {
            deckDetailCalls += 1;
            throw StateError('getDeckDetail should not be called');
          },
          loadNextDueCardFn: (_, {tagId, mode}) async =>
              const NextDueCardResult(),
          getCardsStatsFn: (_, {tagId}) async => null,
        );

        final result = await repository.loadNextDueCard(
          deckId: 'deck-1',
          tagId: 'tag-1',
        );

        expect(result.cardDetail, isNull);
        expect(result.refreshedCardsCount, isNull);
        expect(result.refreshedDueCardsCount, isNull);
        expect(deckDetailCalls, 0);
      },
    );

    test(
      'loadNextDueCard refreshes deck count when no tag filter is active',
      () async {
        var deckDetailCalls = 0;
        final repository = DeckStudyLegacyServiceRepository(
          getDeckDetailFn: (_) async {
            deckDetailCalls += 1;
            return Deck.fromJson({
              'id': 'deck-1',
              'name': 'Deck',
              'stats': {'cards_count': 42, 'due_cards': 7},
              'rate': 30,
              'owner': {'username': 'u', 'email': 'u@t.com'},
              'fields': ['a'],
            });
          },
          loadNextDueCardFn: (_, {tagId, mode}) async =>
              const NextDueCardResult(),
          getCardsStatsFn: (_, {tagId}) async => null,
        );

        final result = await repository.loadNextDueCard(deckId: 'deck-1');

        expect(result.cardDetail, isNull);
        expect(result.refreshedCardsCount, 42);
        expect(result.refreshedDueCardsCount, 7);
        expect(deckDetailCalls, 1);
      },
    );

    test(
      'loadNextDueCard loads deck-wide due from card stats when studying',
      () async {
        var cardsStatsCalls = 0;
        final repository = DeckStudyLegacyServiceRepository(
          loadNextDueCardFn: (_, {tagId, mode}) async =>
              const NextDueCardResult(),
          getCardsStatsFn: (deckId, {tagId}) async {
            cardsStatsCalls += 1;
            expect(deckId, 'deck-1');
            expect(tagId, isNull);
            return const DeckCardsStats(totalCards: 42, dueCards: 9);
          },
          getDeckDetailFn: (_) async {
            throw StateError('deck detail should not be needed');
          },
        );

        final result = await repository.loadNextDueCard(deckId: 'deck-1');

        expect(result.refreshedCardsCount, 42);
        expect(result.refreshedDueCardsCount, 9);
        expect(cardsStatsCalls, 1);
      },
    );

    test('measures the time since the card response', () async {
      const wait = Duration(milliseconds: 30);
      final repository = DeckStudyLegacyServiceRepository(
        loadNextDueCardFn: (_, {tagId, mode}) async =>
            const NextDueCardResult(),
        getCardsStatsFn: (_, {tagId}) async {
          await Future<void>.delayed(wait);
          return const DeckCardsStats(totalCards: 1, dueCards: 0);
        },
      );

      for (final tagId in [null, 't1']) {
        final result = await repository.loadNextDueCard(
          deckId: 'deck-1',
          tagId: tagId,
        );
        // Timers may fire a little early.
        expect(result.sinceResponse!.elapsedMilliseconds, greaterThan(20));
      }
    });

    test('loadNextDueCard passes the lookahead card through', () async {
      final repository = DeckStudyLegacyServiceRepository(
        loadNextDueCardFn: (_, {tagId, mode}) async => NextDueCardResult(
          cardDetail: sampleCardDetail(id: 'card-a'),
          nextCardDetail: sampleCardDetail(id: 'card-b'),
        ),
        getCardsStatsFn: (_, {tagId}) async => null,
      );

      final result = await repository.loadNextDueCard(deckId: 'deck-1');

      expect(result.cardDetail?.card.id, 'card-a');
      expect(result.nextCardDetail?.card.id, 'card-b');
    });

    test('loadNextDueCard drops a hidden lookahead card', () async {
      final repository = DeckStudyLegacyServiceRepository(
        loadNextDueCardFn: (_, {tagId, mode}) async => NextDueCardResult(
          cardDetail: sampleCardDetail(id: 'card-a'),
          nextCardDetail: sampleCardDetail(id: 'card-b', hidden: true),
        ),
        getCardsStatsFn: (_, {tagId}) async => null,
      );

      final result = await repository.loadNextDueCard(deckId: 'deck-1');

      expect(result.cardDetail?.card.id, 'card-a');
      expect(result.nextCardDetail, isNull);
    });

    test(
      'loadNextDueCard drops the lookahead when no card is served',
      () async {
        final repository = DeckStudyLegacyServiceRepository(
          loadNextDueCardFn: (_, {tagId, mode}) async => NextDueCardResult(
            cardDetail: sampleCardDetail(id: 'card-a', hidden: true),
            nextCardDetail: sampleCardDetail(id: 'card-b'),
          ),
          getCardsStatsFn: (_, {tagId}) async => null,
          getDeckDetailFn: (_) async =>
              throw StateError('deck detail should not be needed'),
        );

        final result = await repository.loadNextDueCard(deckId: 'deck-1');

        expect(result.cardDetail, isNull);
        expect(result.nextCardDetail, isNull);
      },
    );

    test('loadNextDueCard marks a failed load', () async {
      final repository = DeckStudyLegacyServiceRepository(
        loadNextDueCardFn: (_, {tagId, mode}) async =>
            throw StateError('request failed'),
      );

      final result = await repository.loadNextDueCard(deckId: 'deck-1');

      expect(result.loadFailed, isTrue);
      expect(result.cardDetail, isNull);
    });

    test('loadDeckTags uses injected loader', () async {
      const tags = [Tag(id: 'tag-1', name: 'Grammar', description: '')];
      final repository = DeckStudyLegacyServiceRepository(
        loadDeckTagsFn: ({required deckId}) async {
          expect(deckId, 'deck-1');
          return tags;
        },
      );

      final result = await repository.loadDeckTags(deckId: 'deck-1');

      expect(result, tags);
    });

    test('a loaded card is always current', () async {
      expect(
        await DeckStudyLegacyServiceRepository().isCardCurrent(
          'deck-1',
          sampleCardDetail().card,
        ),
        isTrue,
      );
    });

    test('resyncLocalCopy is a no-op', () async {
      expect(
        await DeckStudyLegacyServiceRepository().resyncLocalCopy('deck-1'),
        isFalse,
      );
    });
  });
}
