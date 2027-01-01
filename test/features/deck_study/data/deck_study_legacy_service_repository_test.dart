import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/data/repositories/deck_study_legacy_service_repository.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/services/apis/card_service.dart';

import '../../../helpers/card_test_samples.dart';

void main() {
  group('loadCards', () {
    final card = sampleCardDetail().card.copyWith(front: [], back: []);

    test('adds the text of the cards that pass', () async {
      final asked = <String>[];
      final repository = DeckStudyLegacyServiceRepository(
        listCardsFn: (_) async => [
          for (var i = 0; i < 12; i++)
            card.copyWith(id: 'c$i', factId: 'f$i', hidden: i > 0),
          card.copyWith(
            id: 'bare',
            factId: 'f1',
            hidden: true,
            template: [
              [5],
            ],
          ),
        ],
        getFactFn: (_, id) async {
          asked.add(id);
          return Fact(
            id: id,
            fields: const [],
            entries: [
              FactEntry(text: '$id front'),
              const FactEntry(text: 'b'),
            ],
          );
        },
      );

      final cards = await repository.loadCards('d1', (c) => c.hidden);

      expect(cards, hasLength(12));
      expect(cards.first.front.single.items.single.value, 'f1 front');
      expect(cards.first.back.single.items.single.value, 'b');
      expect(cards.last.front, isEmpty);
      expect(cards.last.back, isEmpty);
      expect(asked, [for (var i = 1; i < 12; i++) 'f$i']);
    });

    test('lists a card whose fact is missing without its text', () async {
      final repository = DeckStudyLegacyServiceRepository(
        listCardsFn: (_) async => [
          card.copyWith(id: 'c1', factId: 'gone'),
          card.copyWith(id: 'c2', factId: 'f2'),
        ],
        getFactFn: (_, id) async => id == 'gone'
            ? null
            : Fact(
                id: id,
                fields: const [],
                entries: const [
                  FactEntry(audio: 'a1', image: 'i1', video: 'v1'),
                  FactEntry(text: 'y'),
                ],
              ),
      );
      final cards = await repository.loadCards('d1', (_) => true);
      expect(cards.first.front, isEmpty);
      expect(
        [for (final item in cards.last.front.single.items) item.type],
        ['audio', 'image', 'video'],
      );
    });

    test('lists the only card although its fact is missing', () async {
      final repository = DeckStudyLegacyServiceRepository(
        listCardsFn: (_) async => [card],
        getFactFn: (_, _) async => null,
      );
      expect(await repository.loadCards('d1', (_) => true), hasLength(1));
    });

    test('fails when a fact cannot be read', () {
      final repository = DeckStudyLegacyServiceRepository(
        listCardsFn: (_) async => [card],
        getFactFn: (_, _) async => throw StateError('offline'),
      );
      expect(repository.loadCards('d1', (_) => true), throwsStateError);
    });

    test('a correction is refused unless the card is unchanged', () async {
      for (final list in <ListCardsFn>[
        (_) async => [card.copyWith(dueDate: 5)],
        (_) async => throw StateError('offline'),
      ]) {
        final repository = DeckStudyLegacyServiceRepository(listCardsFn: list);
        final saved = await repository.submitCard(
          DeckStudySubmitRequest.correction(
            deckId: 'd1',
            card: card,
            intervalSeconds: 600,
          ),
        );
        expect(saved, isFalse);
      }
    });
  });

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
