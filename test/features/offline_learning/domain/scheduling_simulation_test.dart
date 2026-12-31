import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/domain/value_objects/review_interval_range.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/services/offline_scheduler.dart';

const _start = 1700000000;
const _day = 86400;

OfflineCard _card(String id, {required int last, required int interval}) =>
    OfflineCard(
      deckId: 'd1',
      id: id,
      factId: 'f-$id',
      template: const [
        [0],
        [1],
      ],
      lastReview: last,
      dueDate: last + interval,
    );

int _interval(OfflineCard c) => c.dueDate - c.lastReview;

ReviewIntervalRange _range(OfflineCard c, int now) =>
    ReviewIntervalRange.fromTimestamps(
      nowSec: now,
      lastReview: c.lastReview,
      dueDate: c.dueDate,
    );

typedef _Choice = double Function(ReviewIntervalRange);
double _hard(ReviewIntervalRange r) => r.minInterval;
double _normal(ReviewIntervalRange r) => r.midInterval;
double _easy(ReviewIntervalRange r) => r.maxInterval;

OfflineCard _review(OfflineCard c, int now, _Choice choose) => applyReview(
  c,
  intervalSec: choose(_range(c, now)).round(),
  lastReviewSec: now,
  nowSec: now,
);

/// A tap at [position] on the scale: 0 is the left (hard) end, 1 the right
/// (easy) end. The slider is linear between them.
_Choice _tapAt(double position) =>
    (r) => r.minInterval + position * (r.maxInterval - r.minInterval);

/// Reviews an unseen card once per tap, each exactly when due.
List<int> _tapIntervals(List<double> positions) {
  var card = _card('a', last: _start - _day, interval: 1);
  var now = _start;
  return [
    for (final position in positions)
      () {
        card = _review(card, now, _tapAt(position));
        now = card.dueDate;
        return _interval(card);
      }(),
  ];
}

/// Reviews an unseen card [count] times, each exactly when due.
List<int> _onTimeIntervals(_Choice choose, int count) {
  var card = _card('a', last: _start - _day, interval: 1);
  var now = _start;
  final intervals = <int>[];
  for (var i = 0; i < count; i++) {
    card = _review(card, now, choose);
    intervals.add(_interval(card));
    now = card.dueDate;
  }
  return intervals;
}

void main() {
  group('on-time growth from an unseen card', () {
    test('default doubles and passes one day at the 9th review', () {
      expect(_onTimeIntervals(_normal, 9), [
        600,
        1200,
        2400,
        4800,
        9600,
        19200,
        38400,
        76800,
        153600,
      ]);
    });

    test('easy quadruples and passes one day at the 5th review', () {
      expect(_onTimeIntervals(_easy, 5), [1200, 4800, 19200, 76800, 307200]);
    });

    test('always hard settles at 200s and never reaches zero', () {
      // Urgency is measured against the 300s floor, so a 150s card reviewed
      // when due still counts as early and its interval recovers a little.
      final intervals = _onTimeIntervals(_hard, 20);
      expect(intervals.first, 150);
      expect(intervals, everyElement(inInclusiveRange(150, 225)));
      expect(intervals.last, 200);
    });

    test('a hard answer halves a mature interval', () {
      final card = _card('a', last: _start, interval: 60 * _day);
      expect(_interval(_review(card, card.dueDate, _hard)), 30 * _day);
    });
  });

  group('nine on-time taps on the scale', () {
    const cases = <(String, List<double>, List<int>)>[
      (
        'left end (hard)',
        [0, 0, 0, 0, 0, 0, 0, 0, 0],
        [150, 225, 188, 206, 197, 202, 199, 201, 200],
      ),
      (
        '25%',
        [0.25, 0.25, 0.25, 0.25, 0.25, 0.25, 0.25, 0.25, 0.25],
        [413, 568, 781, 1074, 1477, 2031, 2793, 3841, 5282],
      ),
      (
        '50%',
        [0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5],
        [675, 1519, 3418, 7691, 17305, 38937, 87609, 197121, 443523],
      ),
      (
        '75%',
        [0.75, 0.75, 0.75, 0.75, 0.75, 0.75, 0.75, 0.75, 0.75],
        [938, 2931, 9160, 28625, 89453, 279541, 873566, 2729894, 8530919],
      ),
      (
        'right end (easy)',
        [1, 1, 1, 1, 1, 1, 1, 1, 1],
        [
          1200,
          4800,
          19200,
          76800,
          307200,
          1228800,
          4915200,
          19660800,
          78643200,
        ],
      ),
      (
        'mixed positions',
        [0.5, 0.5, 0.5, 0, 0.25, 0.5, 0.75, 1, 1],
        [675, 1519, 3418, 1709, 2350, 5288, 16525, 66100, 264400],
      ),
      (
        'easy, then two lapses, then recovery',
        [1, 1, 1, 1, 0, 0, 0.5, 0.5, 0.5],
        [1200, 4800, 19200, 76800, 38400, 19200, 43200, 97200, 218700],
      ),
    ];
    for (final (name, positions, expected) in cases) {
      test(name, () => expect(_tapIntervals(positions), expected));
    }
  });

  test('range is ordered, monotonic and stops widening once due', () {
    for (final interval in [2, 299, 300, 301, 1162, _day, 365 * _day]) {
      final basis = max(300, interval);
      final card = _card('a', last: _start, interval: interval);
      var prev = _range(card, _start);
      expect(prev.minInterval, basis);
      expect(prev.maxInterval, basis);
      for (var step = 1; step <= 300; step++) {
        final r = _range(card, _start + basis * step ~/ 100);
        final reason = 'interval $interval at $step% of the basis';
        expect(r.minInterval, lessThanOrEqualTo(r.midInterval), reason: reason);
        expect(r.midInterval, lessThanOrEqualTo(r.maxInterval), reason: reason);
        expect(
          r.minInterval,
          lessThanOrEqualTo(prev.minInterval),
          reason: reason,
        );
        expect(
          r.maxInterval,
          greaterThanOrEqualTo(prev.maxInterval),
          reason: reason,
        );
        if (step >= 100) {
          expect(r.minInterval, (basis * 0.5).round(), reason: reason);
          expect(r.midInterval, basis * 2, reason: reason);
          expect(r.maxInterval, basis * 4, reason: reason);
        }
        prev = r;
      }
    }
  });

  test('cramming cannot inflate the interval', () {
    // An early review adds at most 3x the time since the last one.
    var card = _card('a', last: _start, interval: 1200);
    var now = _start;
    for (var i = 0; i < 100; i++) {
      now += 10;
      card = _review(card, now, _easy);
    }
    expect(_interval(card), 1200 + 3 * 100 * 10);
  });

  test('a long absence does not count as retention', () {
    final card = _card('a', last: _start, interval: _day);
    final r = _range(card, _start + 14 * _day);
    expect(r.minInterval, _day / 2);
    expect(r.midInterval, 2 * _day);
    expect(r.maxInterval, 4 * _day);
  });

  test('young card one day late precedes mature card one week late', () {
    final selection = selectNextCards([
      _card('mature', last: _start - 67 * _day, interval: 60 * _day),
      _card('young', last: _start - 3 * _day, interval: 2 * _day),
    ], nowSec: _start);
    expect(selection.card!.id, 'young');
    expect(selection.nextCard!.id, 'mature');
  });

  test('small deck rotates through every card before repeating', () {
    var cards = [
      for (var i = 0; i < 5; i++)
        _card('c$i', last: _start - _day + i * 2979, interval: 1),
    ];
    var now = _start;
    final shown = <String>[];
    for (var i = 0; i < 40; i++) {
      final picked = selectNextCards(cards, nowSec: now).card!;
      shown.add(picked.id);
      final updated = _review(picked, now, _normal);
      cards = [for (final c in cards) c.id == picked.id ? updated : c];
      now += 2;
    }
    for (var i = 0; i < 40; i += 5) {
      expect(shown.sublist(i, i + 5).toSet(), hasLength(5), reason: '$shown');
    }
  });

  test('random sessions keep every scheduling invariant', () {
    for (var seed = 0; seed < 20; seed++) {
      final rng = Random(seed);
      var cards = [
        for (var i = 0; i < 30; i++)
          _card('c$i', last: _start - _day + i * 2880, interval: 1),
      ];
      final seen = <String>{};
      var now = _start;
      for (var i = 0; i < 500; i++) {
        final reason = 'seed $seed, review $i';
        final picked = selectNextCards(cards, nowSec: now).card!;
        double urgency(OfflineCard c) => (now - c.lastReview) / _interval(c);
        final highest = cards.map(urgency).reduce(max);
        expect(
          urgency(picked),
          closeTo(highest, highest * 1e-6),
          reason: reason,
        );

        final basis = max(300, _interval(picked));
        final updated = _review(
          picked,
          now,
          [_hard, _normal, _easy][rng.nextInt(3)],
        );
        expect(updated.lastReview, now, reason: reason);
        expect(
          _interval(updated),
          inInclusiveRange(basis ~/ 2, basis * 4),
          reason: reason,
        );

        seen.add(picked.id);
        cards = [for (final c in cards) c.id == picked.id ? updated : c];
        // Mostly seconds apart, sometimes a break of up to three days.
        now += rng.nextInt(20) == 0 ? rng.nextInt(3 * _day) : rng.nextInt(20);
      }
      expect(seen, hasLength(30), reason: 'seed $seed starved a card');
    }
  });
}
