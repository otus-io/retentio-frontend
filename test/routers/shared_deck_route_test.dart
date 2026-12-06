import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:retentio/routers/app_pages.dart';
import 'package:retentio/routers/routers.dart';

void main() {
  testWidgets('shared deck web link opens the discovery deck page', (
    tester,
  ) async {
    final sharedRoute = AppPages.routes.configuration.routes
        .whereType<GoRoute>()
        .firstWhere((route) => route.path == AppRoutes.sharedDeck.path);
    final router = GoRouter(
      initialLocation: '/decks/shared/src-1',
      routes: [
        sharedRoute,
        GoRoute(
          path: AppRoutes.discoveryDetail.path,
          builder: (context, state) =>
              Text('deck ${state.pathParameters['id']}'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(find.text('deck src-1'), findsOneWidget);
  });

  testWidgets('retentio://open deep links route by path', (tester) async {
    final sharedRoute = AppPages.routes.configuration.routes
        .whereType<GoRoute>()
        .firstWhere((route) => route.path == AppRoutes.sharedDeck.path);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const Text('home')),
        sharedRoute,
        GoRoute(
          path: AppRoutes.discoveryDetail.path,
          builder: (context, state) =>
              Text('deck ${state.pathParameters['id']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    await tester.binding.handlePushRoute('retentio://open/decks/shared/src-1');
    await tester.pumpAndSettle();

    expect(find.text('deck src-1'), findsOneWidget);
  });
}
