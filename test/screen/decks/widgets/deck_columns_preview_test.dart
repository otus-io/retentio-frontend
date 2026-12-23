import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/screen/decks/widgets/deck_columns_preview.dart';

import '../../../helpers/test_wrapper.dart';

void main() {
  testWidgets('shows typed names and numbers the empty ones', (tester) async {
    final controllers = [
      TextEditingController(text: 'English'),
      TextEditingController(text: '  '),
    ];
    addTearDown(() {
      for (final c in controllers) {
        c.dispose();
      }
    });
    await tester.pumpWidget(
      buildTestableWidget(
        Material(child: DeckColumnsPreview(nameControllers: controllers)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Preview'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Column 2'), findsOneWidget);

    controllers[1].text = 'Japanese';
    await tester.pump();

    expect(find.text('Japanese'), findsOneWidget);
    expect(find.text('Column 2'), findsNothing);
  });

  testWidgets('a deck without columns shows no preview', (tester) async {
    await tester.pumpWidget(
      buildTestableWidget(
        const Material(child: DeckColumnsPreview(nameControllers: [])),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Preview'), findsNothing);
  });

  testWidgets('puts the names in one row above blank rows', (tester) async {
    final controllers = [for (var i = 0; i < 3; i++) TextEditingController()];
    addTearDown(() {
      for (final c in controllers) {
        c.dispose();
      }
    });
    await tester.pumpWidget(
      buildTestableWidget(
        Material(child: DeckColumnsPreview(nameControllers: controllers)),
      ),
    );
    await tester.pumpAndSettle();

    final first = tester.getCenter(find.text('Column 1'));
    final second = tester.getCenter(find.text('Column 2'));
    final third = tester.getCenter(find.text('Column 3'));
    expect(second.dy, first.dy);
    expect(third.dy, first.dy);
    expect(first.dx, lessThan(second.dx));
    expect(second.dx, lessThan(third.dx));

    final blanks = find.text('- - -');
    expect(blanks, findsNWidgets(6));
    expect(tester.getCenter(blanks.first).dy, greaterThan(first.dy));
    expect(tester.getCenter(blanks.first).dx, first.dx);
  });

  testWidgets('shows the facts, and blanks where there is nothing', (
    tester,
  ) async {
    final controllers = [for (var i = 0; i < 3; i++) TextEditingController()];
    addTearDown(() {
      for (final c in controllers) {
        c.dispose();
      }
    });
    await tester.pumpWidget(
      buildTestableWidget(
        Material(
          child: DeckColumnsPreview(
            nameControllers: controllers,
            facts: const [
              Fact(
                id: 'f1',
                entries: [
                  FactEntry(text: '[[漢字|かんじ]]です'),
                  FactEntry(audio: 'a1'),
                ],
                fields: [],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('漢字です'), findsOneWidget);
    expect(find.byIcon(LucideIcons.paperclip), findsOneWidget);
    // The first fact has no third entry, and there is no second fact.
    expect(find.text('- - -'), findsNWidgets(4));
  });

  testWidgets('scrolls sideways when the columns do not fit', (tester) async {
    final controllers = [
      TextEditingController(text: 'Example sentence ' * 8),
      for (var i = 0; i < 4; i++) TextEditingController(),
    ];
    addTearDown(() {
      for (final c in controllers) {
        c.dispose();
      }
    });
    await tester.pumpWidget(
      buildTestableWidget(
        Material(
          child: Center(
            child: SizedBox(
              width: 240,
              child: DeckColumnsPreview(nameControllers: controllers),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final right = tester.getTopRight(find.byType(DeckColumnsPreview)).dx;
    expect(tester.getCenter(find.text('Column 5')).dx, greaterThan(right));
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Column 5')).dx, lessThan(right));
  });
}
