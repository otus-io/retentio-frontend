import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/widgets/qa_verified_badge.dart';
import 'package:go_router/go_router.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/features/discovery/presentation/discovery_detail_screen.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/providers/main_tab_provider.dart';

import '../../helpers/share_channel_mock.dart';
import '../../helpers/test_wrapper.dart';

class _CatalogApi extends Interceptor {
  final paths = <String>[];
  bool qaVerified = false;
  List<String> contributors = const [];
  int contributorCount = 0;
  Map<String, dynamic>? contributorCounts;
  int? importCount;
  bool offline = false;

  /// More fields for the catalog row.
  Map<String, dynamic> extra = const {};

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    paths.add(options.uri.path);
    if (offline) {
      handler.reject(
        DioException.connectionError(requestOptions: options, reason: 'lookup'),
      );
      return;
    }
    if (options.uri.path != '/api/decks/catalog/src-1') {
      handler.reject(DioException(requestOptions: options));
      return;
    }
    handler.resolve(
      Response(
        requestOptions: options,
        statusCode: 200,
        data: {
          'code': 0,
          'msg': 'ok',
          'data': {
            'id': 'src-1',
            'name': 'N5',
            'owner': 'o',
            'published_version': 1,
            'fact_count': 1,
            'qa_verified': qaVerified,
            if (contributors.isNotEmpty) 'contributors': contributors,
            if (contributorCount > 0) 'contributor_count': contributorCount,
            'contributor_counts': ?contributorCounts,
            'import_count': ?importCount,
            ...extra,
          },
        },
      ),
    );
  }
}

void main() {
  late _CatalogApi api;

  setUp(() async {
    await setupTestEnvironment();
    api = _CatalogApi();
    networkDioClient.dio.interceptors.add(api);
  });

  tearDown(() {
    networkDioClient.dio.interceptors.clear();
    tearDownTestEnvironment();
  });

  Future<GoRouter> pumpRouter(
    WidgetTester tester, {
    String initialLocation = '/discovery/src-1',
  }) async {
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(path: '/', builder: (context, state) => const Text('main')),
        GoRoute(
          path: '/discovery/:id',
          builder: (context, state) =>
              DiscoveryDetailScreen(sourceDeckId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) =>
              Text('login from=${state.uri.queryParameters['from']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  Future<void> pumpGuestImportDialog(WidgetTester tester) async {
    await pumpRouter(tester);
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
  }

  int selectedTab(WidgetTester tester, Finder finder) =>
      ProviderScope.containerOf(
        tester.element(finder),
      ).read(selectedTabIndexProvider);

  testWidgets('share button shares the public deck link', (tester) async {
    final calls = mockShareChannel();
    await pumpRouter(tester);

    await tester.tap(find.byTooltip('Share link'));
    await tester.pumpAndSettle();

    expect(calls.single['uri'], 'https://web.retentio.app/decks/shared/src-1');
  });

  testWidgets('shows the QA badge only for verified decks', (tester) async {
    await pumpRouter(tester);
    expect(find.byType(QaVerifiedBadge), findsNothing);

    api.qaVerified = true;
    await tester.pumpWidget(const SizedBox());
    await pumpRouter(tester);
    expect(find.byType(QaVerifiedBadge), findsOneWidget);
  });

  testWidgets('shows the total import count', (tester) async {
    await pumpRouter(tester);
    expect(find.text('0 imports'), findsOneWidget);

    api.importCount = 1;
    await tester.pumpWidget(const SizedBox());
    await pumpRouter(tester);
    expect(find.text('1 import'), findsOneWidget);

    api.importCount = 42;
    await tester.pumpWidget(const SizedBox());
    await pumpRouter(tester);
    expect(find.text('42 imports'), findsOneWidget);
  });

  group('contributors', () {
    Future<void> reload(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await pumpRouter(tester);
    }

    testWidgets('are not shown when nobody is credited', (tester) async {
      await pumpRouter(tester);
      expect(find.text('Contributors'), findsNothing);
      expect(find.textContaining('contributor'), findsNothing);
    });

    testWidgets('list each name with what they contributed', (tester) async {
      api
        ..contributors = ['carol', 'bob']
        ..contributorCount = 2
        ..contributorCounts = {
          'carol': {'total': 3, 'new_clips': 2, 'text_edits': 1},
          'bob': {'total': 1},
        };
      await reload(tester);

      expect(find.text('2 contributors'), findsOneWidget);
      expect(find.text('Contributors'), findsOneWidget);
      expect(
        find.text('@carol  New clips 2 · Text edits 1', findRichText: true),
        findsOneWidget,
      );
      // Only a total: the name alone.
      expect(find.text('@bob', findRichText: true), findsOneWidget);
      expect(find.text('Show all'), findsNothing);
    });

    testWidgets('use display names where people chose one', (tester) async {
      api
        ..contributors = ['carol', 'bob']
        ..contributorCount = 2
        ..extra = {
          'owner_display_name': 'Olive',
          'contributor_display_names': {'carol': 'Carol M.'},
        };
      await reload(tester);

      expect(find.text('Olive'), findsOneWidget);
      expect(find.text('@o'), findsNothing);
      expect(find.text('Carol M.', findRichText: true), findsOneWidget);
      expect(find.text('@bob', findRichText: true), findsOneWidget);
    });

    testWidgets('a long author name wraps at a large text size', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const name = 'Professor Alexandra Montgomery-Wellington';
      api.extra = {'owner_display_name': name};
      await reload(tester);

      expect(find.text(name), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('show QA entry sign-offs after QA reviews', (tester) async {
      api
        ..contributors = ['dave']
        ..contributorCount = 1
        ..contributorCounts = {
          'dave': {'total': 1, 'qa_reviews': 1, 'qa_facts': 400},
        };
      await reload(tester);

      expect(
        find.text(
          '@dave  QA reviews 1 · QA entry sign-offs 400',
          findRichText: true,
        ),
        findsOneWidget,
      );
    });

    testWidgets('count people beyond a short list', (tester) async {
      api
        ..contributors = ['bob', 'carol']
        ..contributorCount = 5;
      await reload(tester);

      expect(find.text('+3 more'), findsOneWidget);
      expect(find.text('Show all'), findsNothing);
    });

    testWidgets('a name without counts is shown alone', (tester) async {
      api
        ..contributors = ['dave']
        ..contributorCount = 1;
      await reload(tester);

      expect(find.text('1 contributor'), findsOneWidget);
      expect(find.text('@dave', findRichText: true), findsOneWidget);
    });

    testWidgets('show the top three until expanded', (tester) async {
      api
        ..contributors = ['a1', 'a2', 'a3', 'a4', 'a5']
        ..contributorCount = 12;
      await reload(tester);

      expect(find.text('@a3', findRichText: true), findsOneWidget);
      expect(find.text('@a4', findRichText: true), findsNothing);
      expect(find.text('+7 more'), findsNothing);

      await tester.ensureVisible(find.text('Show all'));
      await tester.tap(find.text('Show all'));
      await tester.pumpAndSettle();

      expect(find.text('@a5', findRichText: true), findsOneWidget);
      expect(find.text('+7 more'), findsOneWidget);
      expect(find.text('Show all'), findsNothing);
    });
  });

  testWidgets('offline load says downloaded decks still work', (tester) async {
    api.offline = true;
    await pumpRouter(tester);

    final loc = lookupAppLocalizations(const Locale('en'));
    expect(find.text(loc.discoveryOffline), findsOneWidget);
    expect(find.text(loc.discoveryNotFound), findsNothing);
  });

  testWidgets('guest import shows a not-logged-in dialog', (tester) async {
    await pumpGuestImportDialog(tester);

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text("You're not logged in"), findsOneWidget);
    expect(find.text('Sign in to import'), findsOneWidget);
  });

  testWidgets('cancel keeps the guest on the deck page', (tester) async {
    await pumpGuestImportDialog(tester);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('login from='), findsNothing);
    expect(find.byType(DiscoveryDetailScreen), findsOneWidget);
    expect(api.paths, isNot(contains('/api/decks/import')));
  });

  testWidgets('login opens the login page with the deck as return path', (
    tester,
  ) async {
    await pumpGuestImportDialog(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Login'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('login from=/discovery/src-1'), findsOneWidget);
    expect(api.paths, isNot(contains('/api/decks/import')));
  });

  testWidgets('back from a root deck page opens the discovery tab', (
    tester,
  ) async {
    await pumpRouter(tester);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('main'), findsOneWidget);
    expect(selectedTab(tester, find.text('main')), 1);
  });

  testWidgets('back from a pushed deck page pops normally', (tester) async {
    final router = await pumpRouter(tester, initialLocation: '/');
    router.push('/discovery/src-1');
    await tester.pumpAndSettle();

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('main'), findsOneWidget);
    expect(selectedTab(tester, find.text('main')), 0);
  });
}
