import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/models/my_contributions.dart';
import 'package:retentio/screen/profile/my_contributions_screen.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_my_contributions_adapter.dart';
import '../../helpers/test_wrapper.dart';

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
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(const MyContributionsScreen()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows counts and a message per outcome, then marks them seen', (
    tester,
  ) async {
    adapter.mine = {
      'counts': {
        'total': 4,
        'new_clips': 2,
        'reports': 1,
        'other': 1,
        'mystery': 3,
      },
      'outcomes': [
        outcomeJson(id: 'a', preview: '[[猫|ねこ]]', at: 'T3'),
        outcomeJson(id: 'f', type: 'report', status: 'resolved', at: 'T2'),
        outcomeJson(id: 'h', status: 'resolved', preview: 'いぬ', at: 'T1'),
        outcomeJson(
          id: 'd',
          status: 'dismissed',
          preview: '',
          deckName: 'Kana',
          at: 'T1',
          seen: true,
        ),
      ],
      'unseen': 2,
    };

    await pump(tester);

    expect(find.text('Total · 4'), findsOneWidget);
    expect(find.text('New clips · 2'), findsOneWidget);
    expect(find.text('Fixed reports · 1'), findsOneWidget);
    expect(find.text('Other · 1'), findsOneWidget);
    expect(
      find.text('Other · 3'),
      findsNothing,
      reason: 'unknown kinds are not shown',
    );
    expect(
      find.text('admin accepted your contribution to “猫”. Thank you!'),
      findsOneWidget,
    );
    expect(
      find.text(
        'admin fixed the problem you reported on “りんご”. Thanks for catching it!',
      ),
      findsOneWidget,
    );
    expect(
      find.text('admin reviewed your suggestion on “Kana” and kept it as is.'),
      findsOneWidget,
    );
    expect(
      find.text('admin accepted your contribution to “いぬ”. Thank you!'),
      findsOneWidget,
      reason: 'an edit resolved by hand is thanked',
    );
    expect(adapter.seenUntil, [
      'T3',
    ], reason: 'up to the newest unseen outcome');
    expect(adapter.seenDeckIds, [null], reason: 'the profile marks every deck');
  });

  testWidgets('does not mark anything when all outcomes were seen', (
    tester,
  ) async {
    adapter.mine = {
      'counts': {'total': 1},
      'outcomes': [outcomeJson(id: 'a', seen: true)],
      'unseen': 0,
    };
    await pump(tester);
    expect(find.text('Recent feedback'), findsOneWidget);
    expect(adapter.seenUntil, isEmpty);
  });

  testWidgets('a stale unseen count with no unseen outcome marks nothing', (
    tester,
  ) async {
    adapter.mine = {
      'counts': {'total': 1},
      'outcomes': [outcomeJson(id: 'a', seen: true)],
      'unseen': 1,
    };
    await pump(tester);
    expect(find.text('Total · 1'), findsOneWidget);
    expect(adapter.seenUntil, isEmpty);
  });

  testWidgets('counts alone skip the feedback heading', (tester) async {
    adapter.mine = {
      'counts': {'total': 1},
      'outcomes': <Object>[],
      'unseen': 0,
    };
    await pump(tester);
    expect(find.text('Total · 1'), findsOneWidget);
    expect(find.text('Recent feedback'), findsNothing);
  });

  testWidgets('explains the page when there is nothing yet', (tester) async {
    adapter.mine = {'counts': {}, 'outcomes': <Object>[], 'unseen': 0};
    await pump(tester);
    expect(find.textContaining('No feedback yet'), findsOneWidget);
  });

  testWidgets('a failed load offers retry', (tester) async {
    await pump(tester);
    expect(find.text('Retry'), findsOneWidget);

    adapter.mine = {
      'counts': {'total': 1},
      'outcomes': <Object>[],
      'unseen': 0,
    };
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Total · 1'), findsOneWidget);
    expect(adapter.gets, 2);
  });

  testWidgets('a failed seen mark keeps the page', (tester) async {
    adapter
      ..seenFails = true
      ..mine = {
        'counts': {'total': 1},
        'outcomes': [outcomeJson(id: 'a')],
        'unseen': 1,
      };
    await pump(tester);
    expect(find.text('Total · 1'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  test('MyContributions.fromJson tolerates bad fields', () {
    final m = MyContributions.fromJson({
      'counts': {'total': 2, 'zero': 0, 'text': 'x'},
      'outcomes': [
        'junk',
        {'contribution_id': 'a', 'seen': true},
      ],
      'unseen': 'x',
    });
    expect(m.counts, {'total': 2});
    expect(m.outcomes.single.contributionId, 'a');
    expect(m.outcomes.single.status, '');
    expect(m.unseen, 0);
    expect(m.unseenOutcomes, isEmpty);
    expect(MyContributions.fromJson({}).outcomes, isEmpty);
  });
}
