import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';

const _day = Duration.secondsPerDay;

Map<String, dynamic> _payload() => {
  'latest_review': 1000,
  'step_hours': 12,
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
      _payload()..['latest_review'] = null,
      _payload()..['break_steps'] = 3,
      _payload()..['break_steps'] = -1,
      onlyToday,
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
    final sameEnds = PostponePreview(
      latestReview: 1000,
      breakSteps: 1,
      options: [preview.options.first, preview.options.first],
    );
    expect(sameEnds.isSuggested(rate: 10, nowSec: now), isFalse);
  });

  test('daysAway counts full days, at least three', () {
    final preview = PostponePreview.tryFromApiData(_payload())!;

    expect(preview.daysAway(1000 + 11 * _day - 1), 10);
    expect(preview.daysAway(1000 + 2 * _day), 3);
  });
}
