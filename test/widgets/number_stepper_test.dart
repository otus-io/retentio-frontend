import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/widgets/number_stepper.dart';

import '../helpers/test_wrapper.dart';

void main() {
  Future<int Function()> pump(WidgetTester tester, int start) async {
    var value = start;
    await tester.pumpWidget(
      buildTestableWidget(
        Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                NumberStepper(
                  value: value,
                  min: 1,
                  max: 1000,
                  onChanged: (v) => setState(() => value = v),
                ),
                TextButton(
                  onPressed: () => setState(() => value = 77),
                  child: const Text('load'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return () => value;
  }

  String shown(WidgetTester tester) =>
      tester.widget<EditableText>(find.byType(EditableText)).controller.text;

  Future<void> leaveBox(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  testWidgets('the buttons change the number by one', (tester) async {
    final value = await pump(tester, 20);
    await tester.tap(find.byIcon(LucideIcons.plus));
    await tester.pump();
    expect((value(), shown(tester)), (21, '21'));
    await tester.tap(find.byIcon(LucideIcons.minus));
    await tester.pump();
    expect((value(), shown(tester)), (20, '20'));
  });

  testWidgets('a button stops at the end of the range', (tester) async {
    final value = await pump(tester, 1);
    await tester.tap(find.byIcon(LucideIcons.minus));
    await tester.pump();
    expect(value(), 1);
  });

  testWidgets('holding a button speeds up until it is released', (
    tester,
  ) async {
    final value = await pump(tester, 20);
    final hold = await tester.startGesture(
      tester.getCenter(find.byIcon(LucideIcons.plus)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final afterOneSecond = value();
    expect(afterOneSecond, inInclusiveRange(28, 31));
    for (var i = 0; i < 7; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(value(), greaterThanOrEqualTo(afterOneSecond + 40));

    await hold.up();
    await tester.pump();
    final released = value();
    await tester.pump(const Duration(seconds: 1));
    expect((value(), shown(tester)), (released, '$released'));
  });

  testWidgets('a hold the system cancels stops too', (tester) async {
    final value = await pump(tester, 900);
    final hold = await tester.startGesture(
      tester.getCenter(find.byIcon(LucideIcons.minus)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await hold.cancel();
    final cancelled = value();
    expect(cancelled, lessThan(900));
    await tester.pump(const Duration(seconds: 1));
    expect(value(), cancelled);
  });

  testWidgets('holding both buttons leaves nothing running', (tester) async {
    final value = await pump(tester, 500);
    final plus = await tester.startGesture(
      tester.getCenter(find.byIcon(LucideIcons.plus)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final minus = await tester.startGesture(
      tester.getCenter(find.byIcon(LucideIcons.minus)),
      pointer: 9,
    );
    await tester.pump(const Duration(milliseconds: 600));
    await plus.up();
    await minus.up();
    await tester.pump();
    final released = value();
    await tester.pump(const Duration(seconds: 1));
    expect(value(), released);
  });

  testWidgets('a screen reader long press moves one step', (tester) async {
    final value = await pump(tester, 30);
    tester
        .widget<IconButton>(find.widgetWithIcon(IconButton, LucideIcons.plus))
        .onLongPress!();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(value(), 31);
  });

  testWidgets('a typed number counts at once and is kept in range', (
    tester,
  ) async {
    final value = await pump(tester, 20);
    await tester.enterText(find.byType(TextField), '250');
    expect(value(), 250);
    await tester.enterText(find.byType(TextField), '\uFF12\uFF10');
    expect(value(), 20);
    await tester.enterText(find.byType(TextField), '\u0663\u0660');
    expect(value(), 30);
    await tester.enterText(find.byType(TextField), '5000');
    expect(value(), 1000);
    await leaveBox(tester);
    expect(shown(tester), '1000');
  });

  testWidgets('an emptied box goes back to the number before the edit', (
    tester,
  ) async {
    final value = await pump(tester, 20);
    await tester.enterText(find.byType(TextField), '2');
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect((value(), shown(tester)), (20, ''));
    await leaveBox(tester);
    expect(shown(tester), '20');
  });

  testWidgets('a value loaded later is shown', (tester) async {
    await pump(tester, 20);
    await tester.tap(find.text('load'));
    await tester.pump();
    expect(shown(tester), '77');
  });
}
