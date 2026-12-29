import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/screen/decks/deck_text_styles.dart';
import 'package:retentio/theme/app_theme.dart';

void main() {
  test('secondary deck text uses the muted color', () {
    final theme = AppTheme.sepia();
    final styles = [
      DeckTextStyles.pageSubtitle(theme),
      DeckTextStyles.metricLabel(theme),
      DeckTextStyles.progressLabel(theme),
      DeckTextStyles.rateHint(theme),
    ];
    for (final style in styles) {
      expect(style?.color, theme.colorScheme.onSurfaceVariant);
    }
  });
}
