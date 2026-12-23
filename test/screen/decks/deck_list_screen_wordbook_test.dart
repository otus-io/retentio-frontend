import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/screen/decks/deck_list_screen.dart';
import 'package:retentio/screen/decks/widgets/deck_create.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:retentio/services/storage/hydrated_storage.dart';

import '../../helpers/fake_deck_api_interceptor.dart';
import '../../helpers/in_memory_hydrated_storage.dart';
import '../../helpers/test_wrapper.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    HydratedStorage.instance = InMemoryHydratedStorage();
  });

  tearDownAll(() {
    HydratedStorage.instance = null;
  });

  group('DeckListScreen wordbook list & create flow', () {
    testWidgets('renders page title and subtitle', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const DeckListScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Decks'), findsOneWidget);
      expect(find.text('Your study collections'), findsOneWidget);
    });

    testWidgets('create action opens bottom sheet with DeckCreate', (
      tester,
    ) async {
      await tester.pumpWidget(buildTestableWidget(const DeckListScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(DeckCreate), findsOneWidget);
      expect(find.text('Create Deck'), findsOneWidget);

      final scrollAncestor = find.ancestor(
        of: find.byType(DeckCreate),
        matching: find.byType(SingleChildScrollView),
      );
      expect(scrollAncestor, findsOneWidget);

      final scaffoldAncestor = find.ancestor(
        of: find.byType(DeckCreate),
        matching: find.byType(Scaffold),
      );
      expect(scaffoldAncestor, findsNothing);
    });

    testWidgets('closing Create Deck asks once something is typed', (
      tester,
    ) async {
      await setupTestEnvironment();
      final interceptor = attachFakeDeckApiInterceptor();
      addTearDown(() {
        detachFakeDeckApiInterceptor(interceptor);
        tearDownTestEnvironment();
      });
      await tester.pumpWidget(buildTestableWidget(const DeckListScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'My new deck');
      await tester.drag(
        find.byKey(const Key('sheet_drag_handle')),
        const Offset(0, 300),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.byType(DeckCreate), findsNothing);
    });

    testWidgets('create save succeeds when DeckListCubit is in sheet tree', (
      tester,
    ) async {
      await setupTestEnvironment();
      final interceptor = attachFakeDeckApiInterceptor();
      addTearDown(() {
        detachFakeDeckApiInterceptor(interceptor);
        tearDownTestEnvironment();
      });

      await tester.pumpWidget(buildTestableWidget(const DeckListScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();

      expect(find.byType(DeckCreate), findsOneWidget);

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(0), 'My new deck');
      await tester.enterText(textFields.at(2), 'Front');
      await tester.enterText(textFields.at(3), 'Back');
      await tester.enterText(textFields.at(4), 'A study collection');
      await tester.pump();

      final saveButton = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();

      await tester.tap(saveButton);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(DeckCreate), findsNothing);
      expect(find.text('My new deck'), findsOneWidget);
    });
  });
}
