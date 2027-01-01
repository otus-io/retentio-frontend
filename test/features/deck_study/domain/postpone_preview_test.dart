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
    // Without a break no pile is large enough.
    expect(preview.isSuggested(rate: 1, nowSec: now - 1), isFalse);
    final sameEnds = PostponePreview(
      latestReview: 1000,
      breakSteps: 1,
      options: [preview.options.first, preview.options.first],
    );
    expect(sameEnds.isSuggested(rate: 10, nowSec: now), isFalse);
  });

  test('isAfter recognizes a skip that was applied', () {
    PostponePreview at(int? latestReview, int? queueStart) => PostponePreview(
      latestReview: latestReview,
      queueStart: queueStart,
      breakSteps: 0,
      options: const [],
    );
    const moved = 2 * postponeStepSec;
    for (final (before, after, expected) in [
      (at(1000, 900), at(1000 + moved, 900 + moved), true),
      (at(1000, 900), at(1000 + moved, 900), true),
      // Reviewed after the skip, so only the queue tells.
      (at(1000, 900), at(1060 + moved, 900 + moved), true),
      (at(1000, 900), at(1000, 900), false),
      // New cards that piled up moved the queue, not this skip.
      (at(1000, 900), at(1000, 900 + moved), false),
      (at(1000, 900), at(1060, 900 + moved), false),
      // A review elsewhere leaves the queue in place.
      (at(1000, 900), at(1060 + moved, 900), false),
      (at(1000, null), at(1000 + moved, null), true),
      (at(1000, null), at(1000, null), false),
      (at(1000, null), at(1060 + moved, null), false),
      (at(null, 900), at(1000, 900 + moved), false),
      (at(1000, 900), at(null, 900 + moved), false),
    ]) {
      expect(after.isAfter(before, 2), expected, reason: '$before, $after');
    }
  });

  test('a deck never reviewed has no break, so nothing is suggested', () {
    final preview = PostponePreview.tryFromApiData(
      _payload()..['latest_review'] = null,
    )!;

    expect(preview.latestReview, isNull);
    expect(preview.isSuggested(rate: 1, nowSec: 100 * _day), isFalse);
  });

  test('daysAway counts full days of the break', () {
    for (final (steps, days) in [(72, 3), (95, 3), (96, 4)]) {
      final preview = PostponePreview(
        latestReview: 1000,
        breakSteps: steps,
        options: const [],
      );
      expect(preview.daysAway, days, reason: '$steps');
    }
  });
}
