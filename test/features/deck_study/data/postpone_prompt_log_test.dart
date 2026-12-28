import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/data/postpone_prompt_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const log = PostponePromptLog();
  final evening = DateTime(2026, 12, 27, 23, 59);
  final nextDay = DateTime(2026, 12, 28, 0, 1);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('an answer counts per deck until the local day ends', () async {
    expect(await log.isAnswered('d1', evening), isFalse);

    await log.recordAnswer('d1', evening);

    expect(await log.isAnswered('d1', evening), isTrue);
    expect(await log.isAnswered('d2', evening), isFalse);
    expect(await log.isAnswered('d1', nextDay), isFalse);
  });

  test('keeps the other decks of the day and drops earlier days', () async {
    await log.recordAnswer('d1', evening);
    await log.recordAnswer('d2', evening);
    await log.recordAnswer('d2', evening);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(PostponePromptLog.storageKey), [
      '2026-12-27',
      'd1',
      'd2',
    ]);

    await log.recordAnswer('d3', nextDay);
    expect(prefs.getStringList(PostponePromptLog.storageKey), [
      '2026-12-28',
      'd3',
    ]);
  });
}
