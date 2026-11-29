import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/screen/decks/widgets/contribution_thanks.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_my_contributions_adapter.dart';
import '../../../helpers/test_wrapper.dart';

void main() {
  late FakeMyContributionsAdapter adapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ApiService.clearToken();
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
    adapter = FakeMyContributionsAdapter();
    networkDioClient.dio.httpClientAdapter = adapter;
    resetContributionThanksForTest();
  });

  Future<void> pumpAndShow(WidgetTester tester) async {
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showContributionThanksIfAny(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('thanks for new outcomes once, then marks them seen', (
    tester,
  ) async {
    adapter.mine = {
      'outcomes': [
        outcomeJson(id: 'newer', preview: 'いぬ', at: 'T3'),
        outcomeJson(id: 'new', at: 'T2'),
        outcomeJson(id: 'old', preview: 'ねこ', at: 'T1', seen: true),
      ],
      'unseen': 2,
    };

    await pumpAndShow(tester);

    expect(find.text('Thanks for contributing!'), findsOneWidget);
    expect(
      find.text('admin accepted your contribution to “りんご”. Thank you!'),
      findsOneWidget,
    );
    expect(
      find.text('admin accepted your contribution to “いぬ”. Thank you!'),
      findsOneWidget,
    );
    expect(
      find.textContaining('ねこ'),
      findsNothing,
      reason: 'seen outcomes stay out',
    );
    expect(
      adapter.seenUntil,
      isEmpty,
      reason: 'marked only after it was shown',
    );

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text('Thanks for contributing!'), findsNothing);
    expect(adapter.seenUntil, ['T3'], reason: 'up to the newest one shown');
  });

  testWidgets('a second call while the first is running does nothing', (
    tester,
  ) async {
    adapter.mine = {
      'outcomes': [outcomeJson(id: 'a')],
      'unseen': 1,
    };
    late BuildContext context;
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        Scaffold(
          body: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    showContributionThanksIfAny(context);
    showContributionThanksIfAny(context);
    await tester.pumpAndSettle();

    expect(adapter.gets, 1);
    expect(find.text('Thanks for contributing!'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(adapter.seenUntil, hasLength(1));
  });

  testWidgets('shows nothing when every outcome was seen', (tester) async {
    adapter.mine = {
      'outcomes': [outcomeJson(id: 'a', seen: true)],
      'unseen': 0,
    };
    await pumpAndShow(tester);
    expect(find.text('Thanks for contributing!'), findsNothing);
    expect(adapter.seenUntil, isEmpty);
  });

  testWidgets('a failed load shows nothing and lets a later call retry', (
    tester,
  ) async {
    await pumpAndShow(tester);
    expect(adapter.gets, 1);
    expect(find.text('Thanks for contributing!'), findsNothing);

    adapter.mine = {'outcomes': <Object>[], 'unseen': 0};
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(adapter.gets, 2);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(adapter.gets, 2, reason: 'checked once per launch after a success');
  });

  testWidgets('only dismissals get a neutral title', (tester) async {
    adapter.mine = {
      'outcomes': [outcomeJson(id: 'r', type: 'report', status: 'dismissed')],
      'unseen': 1,
    };
    await pumpAndShow(tester);
    expect(find.text('Feedback on your contributions'), findsOneWidget);
    expect(
      find.text(
        'admin checked the problem you reported on “りんご” and found no change was needed.',
      ),
      findsOneWidget,
    );
  });
}
