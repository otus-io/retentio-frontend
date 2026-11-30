import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/models/my_contributions.dart';
import 'package:retentio/screen/decks/widgets/contribution_feedback_sheet.dart';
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
  });

  Future<void> pump(WidgetTester tester, {Completer<void>? seen}) async {
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        Scaffold(
          body: SingleChildScrollView(
            child: ContributionFeedbackSheet(sourceDeckId: 'src-1', seen: seen),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lists this deck only and marks it seen for this deck', (
    tester,
  ) async {
    adapter.mine = {
      'outcomes': [
        outcomeJson(id: 'a', preview: '猫', at: 'T3'),
        outcomeJson(id: 'x', preview: '犬', sourceDeckId: 'src-2', at: 'T2'),
        outcomeJson(id: 'b', preview: 'りんご', at: 'T1', seen: true),
      ],
      'unseen': 2,
    };
    await pump(tester);

    expect(find.textContaining('猫'), findsOneWidget);
    expect(find.textContaining('りんご'), findsOneWidget);
    expect(find.textContaining('犬'), findsNothing);
    expect(adapter.seenUntil, ['T3']);
    expect(adapter.seenDeckIds, ['src-1']);
  });

  testWidgets('marks up to the newest time, whatever the list order', (
    tester,
  ) async {
    adapter.mine = {
      'outcomes': [
        outcomeJson(id: 'a', at: 'not a time'),
        outcomeJson(id: 'b', at: '2026-11-29T20:00:00.12Z'),
        outcomeJson(id: 'c', at: '2026-11-29T20:00:00.123Z'),
        outcomeJson(id: 'd', at: '2026-11-29T19:59:59Z'),
        outcomeJson(id: 'e', at: 'also not a time'),
      ],
      'unseen': 5,
    };
    await pump(tester);

    expect(adapter.seenUntil, ['2026-11-29T20:00:00.123Z']);
  });

  testWidgets('reports when marking is done', (tester) async {
    adapter.mine = {
      'outcomes': [outcomeJson(id: 'a')],
      'unseen': 1,
    };
    final marked = Completer<void>();
    await pump(tester, seen: marked);
    expect(marked.isCompleted, isTrue);
    expect(adapter.seenUntil, hasLength(1));
  });

  testWidgets('a failed load waits for Retry to mark seen', (tester) async {
    final seen = Completer<void>();
    await pump(tester, seen: seen);
    expect(seen.isCompleted, isFalse);

    adapter.mine = {
      'outcomes': [outcomeJson(id: 'a')],
      'unseen': 1,
    };
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(adapter.seenUntil, hasLength(1));
    expect(seen.isCompleted, isTrue);
  });

  testWidgets('closing after a failed load never blocks the opener', (
    tester,
  ) async {
    final seen = Completer<void>();
    await pump(tester, seen: seen);
    expect(seen.isCompleted, isFalse);

    await tester.pumpWidget(const SizedBox());
    expect(seen.isCompleted, isTrue);
  });

  testWidgets('closing while it loads never blocks the opener', (tester) async {
    adapter.mine = {'outcomes': <Object>[], 'unseen': 0};
    final seen = Completer<void>();
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        Scaffold(
          body: ContributionFeedbackSheet(sourceDeckId: 'src-1', seen: seen),
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox());
    expect(seen.isCompleted, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('nothing unseen, nothing marked', (tester) async {
    adapter.mine = {
      'outcomes': [outcomeJson(id: 'b', seen: true)],
      'unseen': 0,
    };
    await pump(tester);
    expect(adapter.seenUntil, isEmpty);
  });

  testWidgets('explains an empty box', (tester) async {
    adapter.mine = {'outcomes': <Object>[], 'unseen': 0};
    await pump(tester);
    expect(find.textContaining('No feedback yet'), findsOneWidget);
  });

  testWidgets('a failed load offers retry', (tester) async {
    await pump(tester);
    expect(find.text('Retry'), findsOneWidget);
    adapter.mine = {
      'outcomes': [outcomeJson(id: 'a')],
      'unseen': 1,
    };
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.textContaining('accepted your contribution'), findsOneWidget);
  });

  testWidgets('a failed seen mark keeps the list', (tester) async {
    adapter
      ..seenFails = true
      ..mine = {
        'outcomes': [outcomeJson(id: 'a')],
        'unseen': 1,
      };
    final seen = Completer<void>();
    await pump(tester, seen: seen);
    // Nothing would retry the mark, so the opener is not kept waiting.
    expect(seen.isCompleted, isTrue);
    expect(find.textContaining('accepted your contribution'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  test('MyContributions reads unseen_by_deck, skipping bad values', () {
    final m = MyContributions.fromJson({
      'unseen_by_deck': {'a': 2, 'b': 0, 'c': 'x'},
    });
    expect(m.unseenByDeck, {'a': 2});
  });
}
