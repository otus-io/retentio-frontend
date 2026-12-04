import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/profile/my_contributions_screen.dart';
import 'package:retentio/screen/profile/profile_screen.dart';

import '../../helpers/fake_profile_api_interceptor.dart';
import '../../helpers/fake_statistics_api_interceptor.dart';
import '../../helpers/test_wrapper.dart';

void main() {
  late FakeProfileApiInterceptor interceptor;

  setUpAll(() async {
    await setupTestEnvironment();
    interceptor = attachFakeProfileApiInterceptor();
    PackageInfo.setMockInitialValues(
      appName: 'Rete',
      packageName: 'com.example.retentio',
      version: '2.3.4',
      buildNumber: '8',
      buildSignature: '',
    );
  });

  tearDownAll(() {
    detachFakeProfileApiInterceptor(interceptor);
    tearDownTestEnvironment();
  });

  group('ProfileScreen Widget', () {
    testWidgets('renders without errors', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const ProfileScreen()));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);
    });

    testWidgets('displays Profile in AppBar', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const ProfileScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Profile'), findsOneWidget);
    });

    testWidgets('displays change language option', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const ProfileScreen()));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(ProfileScreen));
      final loc = AppLocalizations.of(context)!;
      expect(find.text(loc.changeLanguage), findsOneWidget);
      expect(find.byIcon(LucideIcons.globe), findsOneWidget);
    });

    testWidgets('delete account row opens the confirmation dialog', (
      tester,
    ) async {
      await tester.pumpWidget(buildTestableWidget(const ProfileScreen()));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(ProfileScreen));
      final loc = AppLocalizations.of(context)!;
      final row = find.widgetWithText(ListTile, loc.deleteAccount);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(find.text(loc.deleteAccountMessage), findsOneWidget);
    });

    testWidgets('opens review statistics from the profile list', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestableWidget(
          ProfileScreen(
            statisticsBuilder: (_) => const Scaffold(
              body: Center(child: Text('Statistics destination')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(ProfileScreen));
      final loc = AppLocalizations.of(context)!;
      expect(find.text(loc.statistics), findsOneWidget);

      await tester.tap(find.text(loc.statistics));
      await tester.pumpAndSettle();
      expect(find.text('Statistics destination'), findsOneWidget);
    });

    testWidgets('opens the statistics screen when no builder is injected', (
      tester,
    ) async {
      final interceptor = attachFakeStatisticsApiInterceptor();
      addTearDown(() => detachFakeStatisticsApiInterceptor(interceptor));

      await tester.pumpWidget(buildTestableWidget(const ProfileScreen()));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(ProfileScreen));
      final loc = AppLocalizations.of(context)!;
      await tester.tap(find.text(loc.statistics));
      await tester.pumpAndSettle();

      expect(find.text(loc.statistics), findsWidgets);
      expect(find.text(loc.statisticsAllDecks), findsOneWidget);
    });

    testWidgets('tapping logout shows confirmation dialog', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const ProfileScreen()));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(ProfileScreen));
      final loc = AppLocalizations.of(context)!;

      await tester.ensureVisible(find.text(loc.logout));
      await tester.pumpAndSettle();
      await tester.tap(find.text(loc.logout));
      await tester.pumpAndSettle();

      expect(find.text(loc.logoutConfirmMessage), findsOneWidget);
      expect(find.text(loc.cancel), findsOneWidget);
    });

    testWidgets('tapping change email opens the change email dialog', (
      tester,
    ) async {
      await tester.pumpWidget(buildTestableWidget(const ProfileScreen()));
      await tester.pumpAndSettle();

      final loc = AppLocalizations.of(
        tester.element(find.byType(ProfileScreen)),
      )!;
      final tile = find.widgetWithText(ListTile, loc.changeEmail);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text(loc.newEmail), findsOneWidget);
    });

    testWidgets('tapping display name opens the display name dialog', (
      tester,
    ) async {
      await tester.pumpWidget(buildTestableWidget(const ProfileScreen()));
      await tester.pumpAndSettle();

      final loc = AppLocalizations.of(
        tester.element(find.byType(ProfileScreen)),
      )!;
      final tile = find.widgetWithText(ListTile, loc.displayName);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text(loc.save), findsOneWidget);
    });

    testWidgets('shows the running app version, not a hardcoded one', (
      tester,
    ) async {
      await tester.pumpWidget(buildTestableWidget(const ProfileScreen()));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Rete v2.3.4'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Rete v2.3.4'), findsOneWidget);
    });

    testWidgets('My contributions opens its screen', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const ProfileScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('My contributions'));
      await tester.pumpAndSettle();
      expect(find.byType(MyContributionsScreen), findsOneWidget);
    });

    testWidgets('has forward arrow icons on settings items', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const ProfileScreen()));
      await tester.pumpAndSettle();

      final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
      expect(tiles, hasLength(9));
      for (final tile in tiles) {
        expect(
          tile.trailing,
          isA<Icon>().having(
            (icon) => icon.icon,
            'icon',
            LucideIcons.chevronRight,
          ),
        );
      }
    });
  });
}
