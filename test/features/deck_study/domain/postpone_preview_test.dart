import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';

const _day = Duration.secondsPerDay;

Map<String, dynamic> _payload() => {
  'latest_review': 1000,
  'queue_start': 900,
  'step_hours': 1,
  'break_steps': 1,
  'max_steps': 2,
  'options': [
    {'due_reviews': 28, 'due_new': 2, 'oldest_due_days': 4},
    {'due_reviews': 12, 'due_new': 1, 'oldest_due_days': 3},
    {'due_reviews': 0, 'due_new': 1, 'oldest_due_days': null},
  ],
};

void main() {
  test('parses the preview payload', () {
    final preview = PostponePreview.tryFromApiData(_payload())!;

    expect(preview.latestReview, 1000);
    expect(preview.queueStart, 900);
    expect(preview.breakSteps, 1);
    expect(preview.maxSteps, 2);
    expect([for (final o in preview.options) o.due], [30, 13, 1]);
    expect([for (final o in preview.options) o.oldestDueDays], [4, 3, null]);
  });

  test('a payload that leaves nothing to skip or is malformed is null', () {
    final onlyToday = _payload()
      ..['break_steps'] = 0
      ..['options'] = (_payload()['options'] as List).sublist(0, 1);
    for (final data in [
      null,
      <String, dynamic>{},
      _payload()..remove('latest_review'),
      _payload()..['latest_review'] = 'x',
      // Steps of another length.
      _payload()..['step_hours'] = 12,
      _payload()..remove('step_hours'),
      _payload()..['break_steps'] = 3,
      _payload()..['break_steps'] = -1,
      onlyToday,
      _payload()..['options'] = List.filled(3, _payload()['options'][0]),
      for (final bad in [
        null,
        <String, dynamic>{},
        {'due_reviews': 1},
        {'due_reviews': 1, 'due_new': 0, 'oldest_due_days': 'x'},
      ])
        _payload()..['options'] = [bad, bad, bad, bad],
    ]) {
      expect(PostponePreview.tryFromApiData(data), isNull, reason: '$data');
    }
  });

  group('stops', () {
    PostponePreview preview(List<int> due, {required int breakSteps}) =>
        PostponePreview(
          latestReview: 1000,
          breakSteps: breakSteps,
          options: [
            for (final count in due)
              PostponeOption(dueReviews: count, dueNew: 0),
          ],
        );

    test('a long flat stretch is one stop, not most of the slider', () {
      // A real deck: 120 cards due for the first 313 of 323 steps.
      final due = [
        ...List.filled(313, 120),
        for (var count = 113; count >= 23; count -= 10) count,
      ];
      final result = preview(due, breakSteps: 322);

      expect(
        [for (final steps in result.stops) result.options[steps].due],
        [23, 33, 43, 53, 63, 73, 83, 93, 103, 113, 120],
      );
      expect(result.stops.first, 322);
      expect(result.stops.last, 0);
    });

    test('equal counts keep the steps closest to the whole break', () {
      final result = preview([90, 60, 60, 40, 40, 40, 20, 20], breakSteps: 4);

      expect(result.stops, [6, 4, 2, 0]);
    });

    test('leaving every card due skips nothing', () {
      expect(preview([90, 90, 90, 40], breakSteps: 2).stops, [3, 0]);
    });
  });

  test('queue_start may be null or absent, but not malformed', () {
    for (final payload in [
      _payload()..['queue_start'] = null,
      _payload()..remove('queue_start'),
    ]) {
      expect(PostponePreview.tryFromApiData(payload)!.queueStart, isNull);
    }
    final malformed = _payload()..['queue_start'] = 'x';
    expect(PostponePreview.tryFromApiData(malformed), isNull);
  });

  test('a break starts at exactly three days', () {
    expect(isPostponeBreak(null, 10 * _day), isFalse);
    expect(isPostponeBreak(1000, 1000 + 3 * _day - 1), isFalse);
    expect(isPostponeBreak(1000, 1000 + 3 * _day), isTrue);
    expect(isPostponeBreak(1000, 0), isFalse);
  });

  test('isSuggested applies the server conditions at their limits', () {
    final preview = PostponePreview.tryFromApiData(_payload())!;
    const now = 1000 + 3 * _day;

    expect(preview.isSuggested(rate: 10, nowSec: now), isTrue);
    expect(preview.isSuggested(rate: 10, nowSec: now - 1), isFalse);
    expect(preview.isSuggested(rate: 11, nowSec: now), isFalse);
    // Without a break the pile must be larger.
    expect(preview.isSuggested(rate: 6, nowSec: now - 1), isTrue);
    expect(preview.isSuggested(rate: 7, nowSec: now - 1), isFalse);
    final sameEnds = PostponePreview(
      latestReview: 1000,
      breakSteps: 1,
      options: [preview.options.first, preview.options.first],
    );
    expect(sameEnds.isSuggested(rate: 10, nowSec: now), isFalse);
  });

  test('isAfter recognizes a skip that was applied', () {
    PostponePreview at(int latestReview, int? queueStart, {int due = 9}) =>
        PostponePreview(
          latestReview: latestReview,
          queueStart: queueStart,
          breakSteps: 2,
          options: [
            PostponeOption(dueReviews: due, dueNew: 0),
            const PostponeOption(dueReviews: 8, dueNew: 0),
            const PostponeOption(dueReviews: 7, dueNew: 0),
            const PostponeOption(dueReviews: 5, dueNew: 0),
          ],
        );
    const step = postponeStepSec;
    final before = at(1000, 900);
    for (final (steps, latestReview, queueStart, expected) in [
      (2, 1000 + 2 * step, 900, true),
      (2, 1000, 900 + 2 * step, true),
      (2, 1000, 900, false),
      (2, 1000 + 2 * step + 60, 900, false),
      // Past the last review, seen cards stop at the time of the skip.
      (3, 1000 + 2 * step + 60, 900 + 2 * step, true),
      // A review elsewhere leaves the queue in place.
      (3, 1000 + 2 * step + 60, 900, false),
      (3, 1000 + 2 * step, 900 + 2 * step, false),
    ]) {
      expect(
        at(latestReview, queueStart).isAfter(before, steps),
        expected,
        reason: '$steps steps, $latestReview, $queueStart',
      );
    }
    expect(at(1000, null).isAfter(at(1000, null), 1), isFalse);
    // Such a queue could not move, so the number of due cards decides.
    for (final start in [null, 1000 + 3 * step]) {
      for (final (due, expected) in [(5, true), (6, true), (8, false)]) {
        expect(
          at(1060 + 2 * step, start, due: due).isAfter(at(1000, start), 3),
          expected,
          reason: '$due due, queue from $start',
        );
      }
    }
  });

  test('a deck never reviewed needs five days of cards and has no break', () {
    final preview = PostponePreview.tryFromApiData(
      _payload()..['latest_review'] = null,
    )!;

    expect(preview.latestReview, isNull);
    expect(preview.isSuggested(rate: 6, nowSec: 100 * _day), isTrue);
    expect(preview.isSuggested(rate: 7, nowSec: 100 * _day), isFalse);
    expect(preview.daysAway(100 * _day), isNull);
  });

  test('isAfter goes by the queue alone without a latest review', () {
    PostponePreview at(int? latestReview, int queueStart) => PostponePreview(
      latestReview: latestReview,
      queueStart: queueStart,
      breakSteps: 0,
      options: const [
        PostponeOption(dueReviews: 0, dueNew: 9),
        PostponeOption(dueReviews: 0, dueNew: 5),
      ],
    );
    final before = at(null, 900);

    expect(at(null, 900 + postponeStepSec).isAfter(before, 1), isTrue);
    expect(before.isAfter(before, 1), isFalse);
    expect(at(5000, 1000).isAfter(before, 1), isFalse);
    expect(before.isAfter(at(5000, 900), 1), isFalse);
  });

  test('daysAway counts full days of a break', () {
    final preview = PostponePreview.tryFromApiData(_payload())!;

    expect(preview.daysAway(1000 + 11 * _day - 1), 10);
    expect(preview.daysAway(1000 + 3 * _day), 3);
    expect(preview.daysAway(1000 + 3 * _day - 1), isNull);
  });
}
