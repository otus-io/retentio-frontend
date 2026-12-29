import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/deck/formatters/countdown_label.dart';

void main() {
  const hour = 3600;
  const day = 24 * hour;

  for (final (code, labels) in [
    ('en', ['59 sec', '1 min', '8 min', '59 min', '1 hr', '2 hr', '23 hr']),
    ('zh', ['59 秒', '1 分钟', '8 分钟', '59 分钟', '1 小时', '2 小时', '23 小时']),
    ('ja', ['59 秒', '1 分', '8 分', '59 分', '1 時間', '2 時間', '23 時間']),
  ]) {
    test('uses the units of $code', () {
      final loc = lookupAppLocalizations(Locale(code));
      expect([
        for (final s in [59, 60, 480, 3540, 3541, 2 * hour, 23 * hour])
          formatCountdownLabel(loc, s),
      ], labels);
      expect(formatCountdownLabel(loc, 120 * day), startsWith('120 '));
    });
  }

  test('days have a singular in English', () {
    final loc = lookupAppLocalizations(const Locale('en'));
    expect(formatCountdownLabel(loc, day - 60), '1 day');
    expect(formatCountdownLabel(loc, 2 * day), '2 days');
  });
}
