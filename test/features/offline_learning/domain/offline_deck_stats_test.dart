import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/features/offline_learning/domain/services/offline_deck_stats.dart';

const _day = Duration.secondsPerDay;
const _now = 10 * _day + 500;

OfflineCard _card(
  String id, {
  required int last,
  required int due,
  bool hidden = false,
  int createdAt = 0,
}) => OfflineCard(
  deckId: 'd1',
  id: id,
  factId: 'f',
  template: const [
    [0],
  ],
  lastReview: last,
  dueDate: due,
  hidden: hidden,
  createdAt: createdAt,
);

StudySyncOperation _op(String id, StudySyncType type, int createdAt) =>
    StudySyncOperation(
      operationId: id,
      sequence: 1,
      deckId: 'd1',
      cardId: 'c',
      type: type,
      createdAt: createdAt,
    );

void main() {
  test('matches backend ComputeStats rules', () {
    final stats = computeOfflineDeckStats(
      deck: const OfflineDeck(
        id: 'd1',
        name: 'N5',
        fields: [],
        totalReviews: 40,
        totalReviewsToday: 3,
        lastSyncedAt: _now - 10,
      ),
      cards: [
        _card('new', last: _now, due: _now + 1, createdAt: _now),
        _card('due', last: 100, due: _now - 1),
        _card('later', last: _now - 50, due: _now + 999),
        _card('hidden', last: 200, due: 300, hidden: true),
        _card('hiddenNew', last: 5, due: 6, hidden: true),
      ],
      factsCount: 4,
      queued: [
        _op('today', StudySyncType.review, _now),
        _op('yesterday', StudySyncType.review, _now - _day),
        _op('hide', StudySyncType.hide, _now),
        const StudySyncOperation(
          operationId: 'correction',
          sequence: 2,
          deckId: 'd1',
          cardId: 'c',
          type: StudySyncType.review,
          createdAt: _now,
          isCorrection: true,
        ),
      ],
      nowSec: _now,
    );

    expect(stats.cardsCount, 5);
    expect(stats.factsCount, 4);
    expect(stats.unseenCards, 1);
    expect(stats.reviewedCards, 3);
    expect(stats.dueCards, 1);
    expect(stats.hiddenCards, 2);
    expect(stats.newCardsToday, 1);
    expect(stats.totalReviews, 42);
    expect(stats.totalReviewsToday, 4);
    expect(stats.lastReviewedAt, _now - 50);
  });

  test('server today counter resets on a new UTC day', () {
    final stats = computeOfflineDeckStats(
      deck: const OfflineDeck(
        id: 'd1',
        name: 'N5',
        fields: [],
        totalReviewsToday: 3,
        downloadedAt: _now - _day,
      ),
      cards: const [],
      factsCount: 0,
      queued: const [],
      nowSec: _now,
    );

    expect(stats.totalReviewsToday, 0);
    expect(stats.lastReviewedAt, 0);
  });

  test('remembers hidden cards and intervals of at least 28 days', () {
    const interval = 28 * _day;
    final stats = computeOfflineDeckStats(
      deck: const OfflineDeck(id: 'd1', name: 'N5', fields: []),
      cards: [
        _card('new', last: _now, due: _now + 1),
        _card('short', last: _now, due: _now + interval - 1),
        _card('exact', last: _now, due: _now + interval),
        _card('overdue', last: _now - 2 * interval, due: _now - interval),
        _card('hiddenNew', last: 5, due: 6, hidden: true),
        _card('hiddenLong', last: 0, due: interval, hidden: true),
      ],
      factsCount: 1,
      queued: const [],
      nowSec: _now,
    );

    expect(stats.rememberedCards, 4);
  });

  test('counts today in the local calendar day', () {
    // 500 s after UTC midnight: still yesterday at UTC-5, 08:08 at UTC+8.
    int today(int offsetHours, {required int syncedAt}) =>
        computeOfflineDeckStats(
          deck: OfflineDeck(
            id: 'd1',
            name: 'N5',
            fields: const [],
            totalReviewsToday: 3,
            lastSyncedAt: syncedAt,
          ),
          cards: const [],
          factsCount: 0,
          queued: [_op('beforeUtcMidnight', StudySyncType.review, _now - 1000)],
          nowSec: _now,
          utcOffsetSec: offsetHours * 3600,
        ).totalReviewsToday;

    expect(today(0, syncedAt: _now - 1000), 0);
    expect(today(-5, syncedAt: _now - 1000), 4);
    expect(today(8, syncedAt: _now - 1000), 4);
    expect(today(8, syncedAt: _now - 9 * 3600), 1);
  });
}
