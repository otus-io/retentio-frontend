import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/services/offline_scheduler.dart';

OfflineCard _card(
  String id, {
  int last = 0,
  int due = 100,
  String? factId,
  bool hidden = false,
}) => OfflineCard(
  deckId: 'd1',
  id: id,
  factId: factId ?? 'f-$id',
  template: const [
    [0],
    [1],
  ],
  lastReview: last,
  dueDate: due,
  hidden: hidden,
);

void main() {
  group('selectNextCards', () {
    test('empty input yields empty selection', () {
      final s = selectNextCards(const [], nowSec: 10);
      expect(s.isEmpty, isTrue);
      expect(s.card, isNull);
      expect(s.nextCard, isNull);
    });

    test('picks highest urgency and second as lookahead', () {
      final s = selectNextCards([
        _card('a', due: 200),
        _card('b', due: 50),
        _card('c', due: 100),
      ], nowSec: 50);
      expect(s.isEmpty, isFalse);
      expect(s.card!.id, 'b');
      expect(s.urgency, 1.0);
      expect(s.nextCard!.id, 'c');
      expect(s.nextUrgency, 0.5);
    });

    test('urgency is rounded to float32', () {
      final s = selectNextCards([_card('a', due: 3)], nowSec: 1);
      final expected = (Float32List(1)..[0] = 1 / 3)[0];
      expect(s.urgency, expected);
      expect(s.urgency, isNot(1 / 3));
    });

    test('ties break by smaller card id for primary and lookahead', () {
      final s = selectNextCards([
        _card('c'),
        _card('b'),
        _card('a', due: 400),
      ], nowSec: 50);
      expect(s.card!.id, 'b');
      expect(s.nextCard!.id, 'c');

      final three = selectNextCards([
        _card('z'),
        _card('y'),
        _card('x'),
      ], nowSec: 50);
      expect(three.card!.id, 'x');
      expect(three.nextCard!.id, 'y');
    });

    test('skips hidden and corrupted cards', () {
      final s = selectNextCards([
        _card('a', hidden: true),
        _card('b', last: 100, due: 100),
        _card('c', last: 100, due: 90),
        _card('d', due: 1000),
      ], nowSec: 50);
      expect(s.card!.id, 'd');
      expect(s.nextCard, isNull);
      expect(s.nextUrgency, 0);
    });

    test('not-yet-due card can be picked', () {
      final s = selectNextCards([_card('a', due: 1000)], nowSec: 10);
      expect(s.card!.id, 'a');
      expect(s.urgency, closeTo(0.01, 1e-6));
    });

    test('filters by allowed fact ids', () {
      final cards = [
        _card('a', due: 50, factId: 'f1'),
        _card('b', due: 500, factId: 'f2'),
      ];
      final s = selectNextCards(cards, nowSec: 50, allowedFactIds: {'f2'});
      expect(s.card!.id, 'b');
      expect(s.nextCard, isNull);
      expect(
        selectNextCards(cards, nowSec: 50, allowedFactIds: {}).isEmpty,
        isTrue,
      );
    });
  });

  group('clampFutureLastReview', () {
    test('clamps future lastReview and preserves interval', () {
      final c = clampFutureLastReview(_card('a', last: 200, due: 201), 100);
      expect(c.lastReview, 100);
      expect(c.dueDate, 101);
    });

    test('returns same card when lastReview is not in the future', () {
      final card = _card('a', last: 100, due: 200);
      expect(identical(clampFutureLastReview(card, 100), card), isTrue);
    });
  });

  group('applyReview', () {
    test('sets due from last review and marks dirty', () {
      final c = applyReview(
        _card('a'),
        intervalSec: 60,
        lastReviewSec: 90,
        nowSec: 100,
      );
      expect(c.lastReview, 90);
      expect(c.dueDate, 150);
      expect(c.dirty, isTrue);
    });

    test('clamps future lastReview to now', () {
      final c = applyReview(
        _card('a'),
        intervalSec: 60,
        lastReviewSec: 500,
        nowSec: 100,
      );
      expect(c.lastReview, 100);
      expect(c.dueDate, 160);
    });
  });

  test('applyHide marks hidden and dirty', () {
    final c = applyHide(_card('a'));
    expect(c.hidden, isTrue);
    expect(c.dirty, isTrue);
  });

  // The cases of the backend's postpone tests: change both together.
  group('buildPostponePreview matches the backend', () {
    const day = Duration.secondsPerDay;
    const now = 1800000000;
    OfflineCard seen(String id, int ago, int interval, {bool hidden = false}) =>
        _card(id, last: now - ago, due: now - ago + interval, hidden: hidden);
    OfflineCard unseen(String id, int due, {bool hidden = false}) =>
        _card(id, last: due - 1, due: due, hidden: hidden);
    PostponePreview preview(List<OfflineCard> cards) =>
        buildPostponePreview(cards, nowSec: now);

    test('the example of the design', () {
      final result = preview([
        seen('A', 19 * day, 8 * day),
        seen('B', 10 * day, day),
        seen('C', 12 * day, 7 * day),
      ]);
      expect(result.latestReview, now - 10 * day);
      expect(result.breakSteps, 10 * 24);
      expect(result.maxSteps, 10 * 24);
      expect(
        result.options.first,
        const PostponeOption(dueReviews: 3, dueNew: 0, oldestDueDays: 11),
      );
    });

    test('never skips more than the break', () {
      final result = preview([
        seen('recent', 5 * day, day),
        seen('old', 30 * day, 10 * day),
        unseen('new', now - 20 * day),
      ]);
      expect(result.maxSteps, 5 * 24);
    });

    test('only seen cards make a break', () {
      final neverReviewed = preview([unseen('a', now - 4 * day)]);
      expect(neverReviewed.latestReview, isNull);
      expect(neverReviewed.breakSteps, 0);
      expect(neverReviewed.options, const [
        PostponeOption(dueReviews: 0, dueNew: 1),
      ]);
      expect(latestReviewOf([unseen('a', now)]), isNull);
      expect(preview([seen('a', 3599, 60)]).breakSteps, 0);
      expect(preview([seen('a', 3600, 60)]).breakSteps, 1);
      expect(preview([seen('a', -5 * day, 60)]).breakSteps, 0);
      final hidden = preview([
        seen('a', 9 * day, 60),
        seen('b', 4 * day, 60, hidden: true),
        unseen('c', now),
      ]);
      expect(hidden.breakSteps, 4 * 24);
    });

    test('counts due cards only, without hidden ones', () {
      final cards = [
        seen('due now', 60, 60),
        seen('due in a second', 60, 61),
        seen('hidden', 2 * day, 60, hidden: true),
        unseen('hidden unseen', now - 5 * day, hidden: true),
      ];
      expect(preview(cards).options, const [
        PostponeOption(dueReviews: 1, dueNew: 0, oldestDueDays: 0),
      ]);
    });

    test('every option equals the due cards after moving', () {
      final cards = [
        for (var i = 0; i < 40; i++)
          seen('s$i', (4 + i) * day + i * 5000, (1 + i % 9) * day),
        for (var i = 0; i < 20; i++) unseen('u$i', now - 6 * day + i * 40000),
      ];
      final result = preview(cards);
      expect(result.maxSteps, greaterThan(3 * 24));
      for (final (steps, option) in result.options.indexed) {
        final due = postponeCards(
          cards,
          steps: steps,
          nowSec: now,
        ).where((c) => c.dueDate <= now);
        final reviews = due.where((c) => !isUnseen(c));
        expect(option.dueReviews, reviews.length, reason: '$steps');
        expect(option.dueNew, due.length - reviews.length, reason: '$steps');
        final late = reviews.map((c) => (now - c.dueDate) ~/ day).toList()
          ..sort();
        expect(option.oldestDueDays, late.lastOrNull, reason: '$steps');
      }
    });
  });

  test('cards that fell due within a few hours give many stops', () {
    const hour = Duration.secondsPerHour;
    const now = 1800000000;
    final preview = buildPostponePreview([
      for (var i = 0; i < 156; i++)
        _card(
          '$i',
          last: now - (i < 104 ? i % 8 + 26 : 44) * hour,
          due: now - (i < 104 ? i % 8 + 2 : 20) * hour,
        ),
    ], nowSec: now);

    expect(
      [for (final steps in preview.stops) preview.options[steps].due],
      [0, 52, 65, 78, 91, 104, 117, 130, 143, 156],
    );
  });

  // Backend `TestCapNewCards` has the same cases: change both together.
  group('capNewCards matches the backend', () {
    const day = Duration.secondsPerDay;
    const now = 1800000000;
    List<OfflineCard> queue(int n, int oldest, int gap) => [
      for (var i = 0; i < n; i++)
        _card(
          'u$i',
          last: now - oldest + i * gap - 1,
          due: now - oldest + i * gap,
        ),
    ];
    for (final (name, queued, rate, steps, due) in [
      ('a pile of twenty days', queue(300, 20 * day, day ~/ 10), 10, 457, 10),
      ('exactly the rate', queue(10, day - 1, day ~/ 10), 10, 0, 10),
      ('one more than the rate', queue(11, day, day ~/ 10), 10, 1, 10),
      ('nothing due', queue(5, -100, 60), 1, 0, 0),
      (
        'hidden cards do not count',
        [
          ...queue(1, day, 1),
          _card('h', last: now - 9 * day - 1, due: now - 9 * day, hidden: true),
        ],
        1,
        0,
        1,
      ),
      ('due within one step', queue(50, 3599, 1), 10, 0, 50),
      ('rate 0', queue(5, 9 * day, day), 0, 0, 5),
    ]) {
      test(name, () {
        final cards = [
          ...queued,
          _card('late', last: now - 20 * day, due: now - 10 * day),
          _card('z', last: now + 49, due: now + 50, hidden: true),
        ];
        final capped = capNewCards(cards, rate: rate, nowSec: now);
        for (final (i, card) in cards.indexed) {
          final offset = isUnseen(card) ? steps * postponeStepSec : 0;
          expect(
            capped[i].toJson(),
            card
                .copyWith(
                  lastReview: card.lastReview + offset,
                  dueDate: card.dueDate + offset,
                )
                .toJson(),
          );
        }
        final dueNew = capped.where(
          (c) => !c.hidden && isUnseen(c) && c.dueDate <= now,
        );
        expect(dueNew, hasLength(due));
        expect(
          capNewCards(capped, rate: rate, nowSec: now),
          same(capped),
          reason: 'capping again changes nothing',
        );
      });
    }
  });

  // At normal growth far more than the rate is due each day, which is no pile.
  for (final (name, factor) in [('hard', 0.5), ('default', 2), ('easy', 4)]) {
    test('studying every day never prompts, always answering $name', () {
      const day = Duration.secondsPerDay;
      const start = 1800000000;
      const rate = 30;
      var cards = [
        for (var i = 0; i < 2300; i++)
          _card(
            '$i',
            last: start + (i - rate + 1) * (day ~/ rate) - 1,
            due: start + (i - rate + 1) * (day ~/ rate),
          ),
      ];
      var most = 0;
      for (var d = 0; d < 100; d++) {
        final now = start + d * day;
        cards = capNewCards(cards, rate: rate, nowSec: now);
        final preview = buildPostponePreview(cards, nowSec: now);
        expect(preview.isSuggested(rate: rate, nowSec: now), isFalse);
        expect(preview.options.first.dueNew, lessThanOrEqualTo(rate));
        most = math.max(most, preview.options.first.due);
        cards = [
          for (final c in cards)
            if (c.dueDate > now)
              c
            else
              applyReview(
                c,
                intervalSec: (math.max(300, c.dueDate - c.lastReview) * factor)
                    .round(),
                lastReviewSec: now,
                nowSec: now,
              ),
        ];
      }
      expect(most, greaterThan(5 * rate));
      expect(cards.where(isUnseen), isEmpty);
    });
  }

  // Backend `TestPostponeCardsSharedWithFlutter` has the same table: change
  // both together.
  group('postponeCards matches the backend', () {
    final cards = [
      _card('old', last: 9000000, due: 9100000),
      _card('recent', last: 9950000, due: 9950600),
      _card('hidden', last: 9000000, due: 9000600, hidden: true),
      _card('future', last: 10000100, due: 10000700),
      _card('new', last: 9899999, due: 9900000),
      _card('newLater', last: 10049999, due: 10050000),
      _card('newHidden', last: 8999999, due: 9000000, hidden: true),
    ];
    for (final (steps, offsets) in [
      (12, [43200, 43200, 43200, 0, 43200, 43200, 43200]),
      (24, [86400, 50000, 86400, 0, 86400, 86400, 86400]),
      (60, [216000, 50000, 216000, 0, 97200, 97200, 97200]),
    ]) {
      test('skipping $steps steps', () {
        final moved = postponeCards(cards, steps: steps, nowSec: 10000000);
        for (final (i, card) in cards.indexed) {
          expect(
            moved[i].toJson(),
            card
                .copyWith(
                  lastReview: card.lastReview + offsets[i],
                  dueDate: card.dueDate + offsets[i],
                )
                .toJson(),
          );
        }
      });
    }
  });
}
