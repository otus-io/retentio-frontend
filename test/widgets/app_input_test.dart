import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/constants.dart';
import 'package:retentio/widgets/app_input.dart';

const _longError = 'You can change your display name once every 7 days';

Future<void> _pumpInDialog(WidgetTester tester, AppInput input) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: AlertDialog(
          title: const Text('Display name'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [const Text('Shown instead of your username.'), input],
          ),
        ),
      ),
    ),
  );
}

double _textHeight(WidgetTester tester) =>
    tester.renderObject<RenderBox>(find.byType(EditableText)).size.height;

double _textCenter(WidgetTester tester) {
  final decoratorTop = tester.getTopLeft(find.byType(InputDecorator)).dy;
  return tester.getCenter(find.byType(EditableText)).dy - decoratorTop;
}

void main() {
  testWidgets('focused borders are thicker than resting ones', (tester) async {
    await _pumpInDialog(
      tester,
      AppInput(controller: TextEditingController(), label: 'Name'),
    );

    final decoration = tester
        .widget<TextField>(find.byType(TextField))
        .decoration!;
    final resting = decoration.enabledBorder!.borderSide.width;
    expect(decoration.focusedBorder!.borderSide.width, greaterThan(resting));
    expect(
      decoration.focusedErrorBorder!.borderSide.width,
      greaterThan(resting),
    );
  });

  group('AppInput below-field lines', () {
    testWidgets('a field without them keeps the fixed height', (tester) async {
      await _pumpInDialog(
        tester,
        AppInput(
          controller: TextEditingController(text: 'abc'),
          label: 'Display name',
        ),
      );

      expect(
        tester.getSize(find.byType(InputDecorator)).height,
        kTextFieldHeight,
      );
      expect(_textHeight(tester), greaterThan(0));
    });

    testWidgets(
      'a long error wraps under an unchanged box without widening the dialog',
      (tester) async {
        await _pumpInDialog(
          tester,
          AppInput(
            controller: TextEditingController(text: 'abc'),
            label: 'Display name',
          ),
        );
        final dialogWidth = tester.getSize(find.byType(AlertDialog)).width;
        final textCenter = _textCenter(tester);

        await _pumpInDialog(
          tester,
          AppInput(
            controller: TextEditingController(text: 'abc'),
            label: 'Display name',
            errorText: _longError,
          ),
        );
        // A new error fades and slides in; measure it where it ends up.
        await tester.pumpAndSettle();

        expect(_textHeight(tester), greaterThan(0));
        expect(_textCenter(tester), textCenter);
        expect(tester.getSize(find.byType(AlertDialog)).width, dialogWidth);

        final message = find.text(_longError);
        final decoratorTop = tester.getTopLeft(find.byType(InputDecorator)).dy;
        expect(
          tester.getTopLeft(message).dy - decoratorTop,
          greaterThanOrEqualTo(kTextFieldHeight),
        );
        final paragraph =
            tester.renderObject(
                  find.descendant(of: message, matching: find.byType(RichText)),
                )
                as RenderParagraph;
        expect(paragraph.didExceedMaxLines, isFalse);

        final decoration = tester
            .widget<TextField>(find.byType(TextField))
            .decoration!;
        expect(decoration.errorText, _longError);
        expect(decoration.errorMaxLines, 5);
      },
    );

    testWidgets('helper text and a length counter leave room for the text', (
      tester,
    ) async {
      await _pumpInDialog(
        tester,
        AppInput(
          controller: TextEditingController(text: 'abc'),
          label: 'Name',
          helperText: 'Shown to others',
        ),
      );
      expect(_textHeight(tester), greaterThan(0));

      await _pumpInDialog(
        tester,
        AppInput(
          controller: TextEditingController(text: 'abc'),
          label: 'Name',
          maxLength: 32,
        ),
      );
      expect(_textHeight(tester), greaterThan(0));
    });

    testWidgets('a caller padding and density are kept', (tester) async {
      const padding = EdgeInsets.all(4);
      await _pumpInDialog(
        tester,
        AppInput(
          controller: TextEditingController(),
          errorText: 'Required',
          contentPadding: padding,
          isDense: false,
        ),
      );

      final decoration = tester
          .widget<TextField>(find.byType(TextField))
          .decoration!;
      expect(decoration.contentPadding, padding);
      expect(decoration.isDense, isFalse);
      expect(decoration.constraints?.maxHeight, kTextFieldHeight);
    });

    testWidgets('a password error sits as far down as a plain field error', (
      tester,
    ) async {
      double errorTop() =>
          tester.getTopLeft(find.text('Required')).dy -
          tester.getTopLeft(find.byType(InputDecorator)).dy;

      await _pumpInDialog(
        tester,
        AppInput(
          controller: TextEditingController(text: 'abc'),
          label: 'Password',
          errorText: 'Required',
        ),
      );
      final plain = errorTop();

      await _pumpInDialog(
        tester,
        AppInput(
          controller: TextEditingController(text: 'abc'),
          label: 'Password',
          obscureText: true,
          errorText: 'Required',
        ),
      );
      expect(errorTop(), plain);
      expect(tester.getSize(find.byType(IconButton)).height, 44);
    });
  });
}
