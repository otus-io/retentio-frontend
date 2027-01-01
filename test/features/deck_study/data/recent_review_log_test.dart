import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/card_test_samples.dart';

RecentReview _review(String cardId, {int at = 10000, int interval = 1200}) =>
    RecentReview(
      cardId: cardId,
      reviewedAt: at,
      interval: interval,
      lastReviewBefore: 8000,
      dueDateBefore: 9000,
    );

void main() {
  const log = RecentReviewLog();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<List<String>> ids(String deckId) async => [
    for (final r in await log.load(deckId)) r.cardId,
  ];

  test('lists each card once, newest first, per deck', () async {
    expect(await log.load('d1'), isEmpty);
    await log.add('d1', _review('a'));
    await log.add('d1', _review('b'));
    await log.add('d1', _review('a', at: 10500));
    await log.add('d2', _review('c'));

    expect(await ids('d1'), ['a', 'b']);
    expect((await log.load('d1')).first.reviewedAt, 10500);
    expect(await ids('d2'), ['c']);
  });

  test('keeps the newest entries only', () async {
    for (var i = 0; i <= RecentReviewLog.maxEntries; i++) {
      await log.add('d1', _review('c$i'));
    }
    final kept = await ids('d1');
    expect(kept, hasLength(RecentReviewLog.maxEntries));
    expect(kept.first, 'c${RecentReviewLog.maxEntries}');
    expect(kept, isNot(contains('c0')));
  });

  test('a correction keeps its place and a newer review', () async {
    await log.add('d1', _review('a'));
    await log.add('d1', _review('b'));
    await log.update('d1', _review('a').withInterval(3000));
    await log.update('d1', _review('b', at: 1).withInterval(3000));

    final reviews = await log.load('d1');
    expect(reviews.map((r) => (r.cardId, r.interval)), [
      ('b', 1200),
      ('a', 3000),
    ]);
    expect(reviews.last.dueDateBefore, 9000);
  });

  test('the scale is the one from before the review', () {
    final range = _review('a').range;
    expect((range.minInterval, range.maxInterval), (500, 4000));
  });

  test('a review is the latest until the schedule changes', () {
    final card = sampleCardDetail().card;
    bool isLatest(int last, int due) =>
        _review('a').isLatestOf(card.copyWith(lastReview: last, dueDate: due));

    expect(isLatest(10000, 11200), isTrue);
    expect(isLatest(9990, 11190), isTrue, reason: 'server clock is behind');
    expect(isLatest(13600, 14800), isFalse, reason: 'postponed');
    expect(isLatest(10000, 12000), isFalse, reason: 'another interval');
  });
}
