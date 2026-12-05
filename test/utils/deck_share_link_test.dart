import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/utils/deck_share_link.dart';

import '../helpers/share_channel_mock.dart';

void main() {
  test('sharedDeckUri points at the public web deck page', () {
    expect(
      sharedDeckUri('src-1').toString(),
      'https://web.retentio.app/decks/shared/src-1',
    );
    expect(
      sharedDeckUri('a/b').toString(),
      'https://web.retentio.app/decks/shared/a%2Fb',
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
    expect(calls.single['uri'], 'https://web.retentio.app/decks/shared/src-1');
    expect(calls.single['originWidth'], 40);
    expect(calls.single['originHeight'], 30);
  });
}
