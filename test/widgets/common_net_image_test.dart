import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/widgets/common_net_image.dart';

import '../helpers/test_wrapper.dart';

void main() {
  setUp(setupTestEnvironment);
  tearDown(tearDownTestEnvironment);

  testWidgets('shows a muted message when a tall image fails to load', (
    tester,
  ) async {
    // Widget tests answer every HTTP request with status 400.
    await tester.pumpWidget(
      buildTestableWidget(
        const Scaffold(
          body: CommonNetImage(url: 'https://host/broken', height: 120),
        ),
      ),
    );
    final context = tester.element(find.byType(CommonNetImage));
    final message = find.text(AppLocalizations.of(context)!.imageLoadFailed);
    for (var i = 0; i < 40 && message.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }

    expect(
      tester.widget<Text>(message).style?.color,
      Theme.of(context).colorScheme.onSurfaceVariant,
    );
  });
}
