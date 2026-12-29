import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/statistics/bloc/statistics_cubit.dart';
import 'package:retentio/features/statistics/presentation/statistics_screen.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/review_stats.dart';
import 'package:retentio/theme/theme_tokens.dart';

import '../../../helpers/fake_statistics_api_interceptor.dart';
import '../../../helpers/test_wrapper.dart';

void main() {
  setUpAll(setupTestEnvironment);
  tearDownAll(tearDownTestEnvironment);

  testWidgets('shows the default all-decks 30-day dashboard', (tester) async {
    final cubit = StatisticsCubit(
      loadDecks: () async => [_deck('a'), _deck('b')],
      loadReviewStats: (deckId, days) async => _series(days, 1),
    );
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Statistics'), findsOneWidget);
    expect(find.text('All decks'), findsOneWidget);
    expect(find.byKey(const Key('statistics_deck_filter')), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    expect(cubit.state.rangeDays, 30);
    expect(find.text('Days active'), findsOneWidget);
    expect(find.text('By date'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('shows weekdays first and one chart at a time', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final cubit = StatisticsCubit(
      loadDecks: () async => [_deck('a')],
      loadReviewStats: (deckId, days) async => _series(days, 1),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();
    int bars() =>
        tester.widget<BarChart>(find.byType(BarChart)).data.barGroups.length;

    expect(bars(), 7);
    expect(tester.getRect(find.byType(BarChart)).bottom, lessThan(844));

    await tester.tap(find.text('By date'));
    await tester.pumpAndSettle();
    expect(bars(), 30);
    expect(find.text('9/15'), findsNothing, reason: 'too close to 9/19');
    expect(find.text('9/19'), findsOneWidget);
    expect({
      for (final days in [7, 30, 90, 365])
        tester.getCenter(find.text('$days days')).dy.round(),
    }, hasLength(1));

    await tester.tap(find.text('90 days'));
    await tester.pumpAndSettle();
    expect(bars(), 90, reason: 'a new range keeps the chosen chart');

    await tester.tap(find.text('By weekday'));
    await tester.pumpAndSettle();
    expect(bars(), 7);
  });

  testWidgets('shows two metrics per row with large system text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      return tester.binding.setSurfaceSize(null);
    });
    final cubit = StatisticsCubit(
      loadDecks: () async => [_deck('a')],
      loadReviewStats: (deckId, days) async => _series(days, 2),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();

    double top(String label) => tester.getRect(find.text(label)).top;
    expect(tester.takeException(), isNull);
    expect(top('Today'), closeTo(top('Reviews'), 1));
    expect(top('Days active'), greaterThan(top('Reviews') + 20));
    expect(top('Per day'), closeTo(top('Days active'), 1));
  });

  testWidgets('shows the review metrics side by side', (tester) async {
    final cubit = StatisticsCubit(
      loadDecks: () async => [_deck('a')],
      loadReviewStats: (deckId, days) async => _series(days, 2),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();

    final tops = <double>{};
    for (final (label, value) in [
      ('Reviews', '60'),
      ('Today', '2'),
      ('Days active', '30'),
      ('Per day', '2.0'),
    ]) {
      final metric = find.ancestor(
        of: find.text(label),
        matching: find.byType(MergeSemantics),
      );
      tops.add(
        tester
            .getTopLeft(
              find.descendant(of: metric.first, matching: find.text(value)),
            )
            .dy,
      );
    }
    expect(tops, hasLength(1));
  });

  testWidgets('switches to a single deck and a different range', (
    tester,
  ) async {
    final calls = <(String, int)>[];
    final cubit = StatisticsCubit(
      loadDecks: () async => [_deck('a'), _deck('b')],
      loadReviewStats: (deckId, days) async {
        calls.add((deckId, days));
        return _series(days, 1);
      },
    );
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('All decks'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoPicker), findsOneWidget);
    await tester.drag(
      find.byKey(const Key('statistics_deck_picker')),
      const Offset(0, -44),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('statistics_deck_picker_done')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('7 days'));
    await tester.pumpAndSettle();

    expect(cubit.state.selectedDeckId, 'a');
    expect(cubit.state.rangeDays, 7);
    expect(calls, contains(('a', 7)));
    await cubit.close();
  });

  testWidgets('keeps filters visible and replaces only content while loading', (
    tester,
  ) async {
    final pendingRange = Completer<ReviewStatsSeries>();
    final cubit = StatisticsCubit(
      loadDecks: () async => [_deck('a')],
      loadReviewStats: (deckId, days) =>
          days == 7 ? pendingRange.future : Future.value(_series(days, 1)),
    );
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('7 days'));
    await tester.pump();

    expect(find.byKey(const Key('statistics_deck_filter')), findsOneWidget);
    expect(find.text('7 days'), findsOneWidget);
    expect(find.byKey(const Key('statistics_content_loading')), findsOneWidget);
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('Days active'), findsNothing);

    pendingRange.complete(_series(7, 1));
    await tester.pumpAndSettle();
    await cubit.close();
  });

  testWidgets('shows a localized empty state when there are no decks', (
    tester,
  ) async {
    final cubit = StatisticsCubit(
      loadDecks: () async => [],
      loadReviewStats: (deckId, days) async => _series(days, 0),
    );
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
        locale: const Locale('zh'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('创建卡组后即可查看统计。'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('shows a zero-activity state without charts', (tester) async {
    final cubit = StatisticsCubit(
      loadDecks: () async => [_deck('a')],
      loadReviewStats: (deckId, days) async => _series(days, 0),
    );
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No reviews in this time range.'), findsOneWidget);
    expect(find.text('By date'), findsNothing);
    await cubit.close();
  });

  testWidgets('fits a narrow dark screen without layout exceptions', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final cubit = StatisticsCubit(
      loadDecks: () async => [_deck('a')],
      loadReviewStats: (deckId, days) async => _series(days, 1),
    );
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
        locale: const Locale('ja'),
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('統計'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('loads statistics through the app services', (tester) async {
    final interceptor = attachFakeStatisticsApiInterceptor();
    addTearDown(() => detachFakeStatisticsApiInterceptor(interceptor));

    await tester.pumpWidget(buildTestableWidget(StatisticsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Statistics'), findsOneWidget);
    expect(find.text('All decks'), findsOneWidget);
    expect(find.text('Days active'), findsOneWidget);

    final chart = tester.widget<BarChart>(find.byType(BarChart));
    expect(
      chart.data.barGroups.first.barRods.single.color,
      AppThemeTokens.verifiedLight,
    );
  });

  testWidgets('shows one deck with card counts and no deck filter', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final cubit = StatisticsCubit(
      deckId: 'a',
      loadDecks: () async => [
        _deck(
          'a',
          stats: {
            'cards_count': 120,
            'unseen_cards': 40,
            'remembered_cards': 30,
            'due_cards': 8,
          },
        ),
      ],
      loadReviewStats: (deckId, days) async =>
          _series(days, 0, timezone: 'UTC+08:00'),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Cards in Deck a'), findsOneWidget);
    for (final (label, count) in [
      ('Total', '120'),
      ('New', '40'),
      ('Learning', '50'),
      ('Mastered', '30'),
      ('Due', '8'),
    ]) {
      final column = find.ancestor(
        of: find.text(label),
        matching: find.byType(MergeSemantics),
      );
      expect(
        find.descendant(of: column.first, matching: find.text(count)),
        findsOneWidget,
        reason: label,
      );
    }
    expect(find.byKey(const Key('statistics_deck_filter')), findsNothing);
    expect(find.text('7 days'), findsOneWidget);
    expect(find.text('Days active'), findsOneWidget);
    final note = find.text('Time zone: UTC+08:00');
    await tester.scrollUntilVisible(
      note,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(note, findsOneWidget);
  });

  test('uses the singular for one review', () {
    final loc = lookupAppLocalizations(const Locale('en'));
    expect(loc.statisticsReviewsCount(1), '1 review');
    expect(loc.statisticsReviewsCount(2), '2 reviews');
  });

  test('localizes the deck card title', () {
    String title(String code) =>
        lookupAppLocalizations(Locale(code)).statisticsDeckCards('N5');
    expect(title('zh'), '“N5”的卡片');
    expect(title('ja'), '「N5」のカード');
  });

  for (final (ids, counts) in [
    (['b', 'a'], findsOneWidget),
    (['b'], findsNothing),
  ]) {
    testWidgets('one-deck card counts with decks $ids loaded', (tester) async {
      final cubit = StatisticsCubit(
        deckId: 'a',
        loadDecks: () async => [for (final id in ids) _deck(id)],
        loadReviewStats: (deckId, days) async => _series(days, 1),
      );
      addTearDown(cubit.close);
      await tester.pumpWidget(
        buildTestableWidget(
          BlocProvider.value(value: cubit, child: const StatisticsView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Cards in Deck a'), counts);
      expect(find.text('Cards in Deck b'), findsNothing);
    });
  }

  testWidgets('shows a load error and retries it', (tester) async {
    var fail = true;
    final cubit = StatisticsCubit(
      loadDecks: () async {
        if (fail) throw Exception('offline');
        return [_deck('a')];
      },
      loadReviewStats: (deckId, days) async => _series(days, 1),
    );
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('offline'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('offline'), findsNothing);
    expect(find.text('Days active'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('shows the generic load failure when the error text is empty', (
    tester,
  ) async {
    final cubit = _PresetStatisticsCubit(
      const StatisticsState(status: StatisticsStatus.error),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider<StatisticsCubit>.value(
          value: cubit,
          child: const StatisticsView(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not load statistics.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(find.text('Could not load statistics.'), findsOneWidget);
  });

  testWidgets('shows a refresh failure and retries the current selection', (
    tester,
  ) async {
    var fail = false;
    final cubit = StatisticsCubit(
      loadDecks: () async => [_deck('a')],
      loadReviewStats: (deckId, days) async {
        if (fail) throw Exception('offline');
        return _series(days, 1);
      },
    );
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();

    fail = true;
    await cubit.refresh();
    await tester.pumpAndSettle();

    expect(
      find.text('Could not update. Showing earlier data.'),
      findsOneWidget,
    );
    expect(find.text('Days active'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Could not update. Showing earlier data.'), findsNothing);
    await cubit.close();
  });

  testWidgets('cancels the deck picker and keeps the selected deck', (
    tester,
  ) async {
    final cubit = StatisticsCubit(
      loadDecks: () async => [_deck('a'), _deck('b')],
      loadReviewStats: (deckId, days) async => _series(days, 1),
    );
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('All decks'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('statistics_deck_picker')),
      const Offset(0, -44),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('statistics_deck_picker_done')));
    await tester.pumpAndSettle();
    expect(cubit.state.selectedDeckId, 'a');

    await tester.tap(find.text('Deck a'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(CupertinoPicker), findsNothing);
    expect(cubit.state.selectedDeckId, 'a');
    await cubit.close();
  });

  testWidgets('falls back to all decks when the selection is missing', (
    tester,
  ) async {
    final cubit = StatisticsCubit(
      loadDecks: () async => [_deck('a')],
      loadReviewStats: (deckId, days) async => _series(days, 1),
    );
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();

    await cubit.selectDeck('missing');
    await tester.pumpAndSettle();

    expect(cubit.state.selectedDeckId, 'missing');
    expect(find.text('All decks'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('draws longer ranges and chart tooltips', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final cubit = StatisticsCubit(
      loadDecks: () async => [_deck('a')],
      loadReviewStats: (deckId, days) async => _series(days, 1),
    );
    await tester.pumpWidget(
      buildTestableWidget(
        BlocProvider.value(value: cubit, child: const StatisticsView()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('By date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('90 days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('90 days'));
    await tester.pumpAndSettle();
    expect(cubit.state.rangeDays, 90);

    await tester.tap(find.text('365 days'));
    await tester.pumpAndSettle();
    expect(cubit.state.rangeDays, 365);

    await tester.tap(find.text('7 days'));
    await tester.pumpAndSettle();
    await _pressChart(tester);
    await tester.tap(find.text('By weekday'));
    await tester.pumpAndSettle();
    await _pressChart(tester);
    expect(find.text('By date'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('localizes statistics copy in every supported locale', (
    tester,
  ) async {
    for (final locale in const [Locale('en'), Locale('ja'), Locale('zh')]) {
      late AppLocalizations loc;
      await tester.pumpWidget(
        buildTestableWidget(
          Builder(
            builder: (context) {
              loc = AppLocalizations.of(context)!;
              return const SizedBox.shrink();
            },
          ),
          locale: locale,
        ),
      );

      expect(loc.statistics, isNotEmpty);
      expect(loc.statisticsAllDecks, isNotEmpty);
      expect(loc.statisticsDeckFilter, isNotEmpty);
      expect(loc.statisticsRangeDays(7), contains('7'));
      expect(loc.statisticsPeriodReviews, isNotEmpty);
      expect(loc.statisticsTodayReviews, isNotEmpty);
      expect(loc.statisticsActiveDays, isNotEmpty);
      expect(loc.statisticsDailyAverage, isNotEmpty);
      expect(loc.statisticsDailyActivity, isNotEmpty);
      expect(loc.statisticsWeekdayDistribution, isNotEmpty);
      expect(loc.statisticsTimezoneNote('UTC+08:00'), contains('UTC+08:00'));
      expect(loc.statisticsLearning, isNotEmpty);
      expect(loc.statisticsRemembered, isNotEmpty);
      expect(loc.statisticsNoDecks, isNotEmpty);
      expect(loc.statisticsNoActivity, isNotEmpty);
      expect(loc.statisticsLoadFailed, isNotEmpty);
      expect(loc.statisticsRefreshFailed, isNotEmpty);
      expect(loc.statisticsReviewsCount(1), contains('1'));
      expect(loc.statisticsReviewsCount(3), contains('3'));
      expect(loc.statisticsDailyChartSemantics('monday'), contains('monday'));
      expect(loc.statisticsWeekdayChartSemantics('monday'), contains('monday'));
    }
  });
}

Future<void> _pressChart(WidgetTester tester) async {
  final chart = find.byType(BarChart);
  await tester.ensureVisible(chart);
  await tester.pumpAndSettle();
  final rect = tester.getRect(chart);
  final y = rect.top + rect.height * 0.4;
  for (var step = 0; step < 24; step++) {
    final x = rect.left + 16 + (rect.width - 32) * step / 23;
    final gesture = await tester.startGesture(Offset(x, y));
    await tester.pump();
    await gesture.up();
    await tester.pump();
  }
}

class _PresetStatisticsCubit extends StatisticsCubit {
  _PresetStatisticsCubit(StatisticsState preset)
    : super(
        loadDecks: () async => <Deck>[],
        loadReviewStats: (deckId, days) async => _series(days, 0),
      ) {
    emit(preset);
  }

  @override
  Future<void> loadInitial() async {}
}

Deck _deck(String id, {Map<String, dynamic>? stats}) => Deck.fromJson({
  'stats': ?stats,
  'id': id,
  'name': 'Deck $id',
  'rate': 10,
  'fields': ['Front', 'Back'],
});

ReviewStatsSeries _series(int days, int count, {String timezone = 'UTC'}) {
  final end = DateTime.utc(2026, 9, 19);
  return ReviewStatsSeries(
    timezone: timezone,
    days: List.generate(
      days,
      (index) => ReviewDay(
        day: end.subtract(Duration(days: days - index - 1)),
        count: count,
      ),
    ),
  );
}
