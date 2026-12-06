import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/utils/deck_share_link.dart';

import '../helpers/share_channel_mock.dart';

void main() {
  test('sharedDeckUri points at the public web deck page', () {
    expect(
      sharedDeckUri('src-1').toString(),
      'https://www.retentio.app/decks/shared/src-1',
    );
    expect(
      sharedDeckUri('a/b').toString(),
      'https://www.retentio.app/decks/shared/a%2Fb',
    );
  });

  testWidgets('shareDeckLink shares the link anchored to the widget', (
    tester,
  ) async {
    final calls = mockShareChannel();
    late BuildContext buttonContext;
    await tester.pumpWidget(
      Center(
        child: SizedBox(
          width: 40,
          height: 30,
          child: Builder(
            builder: (context) {
              buttonContext = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );

    await shareDeckLink(buttonContext, 'src-1');

    expect(calls, hasLength(1));
    expect(calls.single['uri'], 'https://www.retentio.app/decks/shared/src-1');
    expect(calls.single['originWidth'], 40);
    expect(calls.single['originHeight'], 30);
  });

  testWidgets('copies the link when the share sheet fails', (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    messenger.setMockMethodCallHandler(
      share,
      (_) async => throw PlatformException(code: 'unavailable'),
    );
    addTearDown(() => messenger.setMockMethodCallHandler(share, null));
    String? copied;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    late BuildContext buttonContext;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Builder(
          builder: (context) {
            buttonContext = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );

    await shareDeckLink(buttonContext, 'src-1');
    await tester.pump();

    expect(copied, 'https://www.retentio.app/decks/shared/src-1');
    expect(find.text('Link copied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });
}
