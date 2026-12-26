import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/screen/deck/deck_widgets/interval_scale_color.dart';

void main() {
  group('intervalScalePosition', () {
    test('maps the range to 0…1 and clamps outside values', () {
      expect(intervalScalePosition(100, 100, 300), 0);
      expect(intervalScalePosition(200, 100, 300), 0.5);
      expect(intervalScalePosition(300, 100, 300), 1);
      expect(intervalScalePosition(50, 100, 300), 0);
      expect(intervalScalePosition(900, 100, 300), 1);
    });

    test('sits in the middle when the range is collapsed', () {
      expect(intervalScalePosition(100, 100, 100), 0.5);
      expect(intervalScalePosition(0, 0, 0), 0.5);
    });
  });

  group('intervalScaleColor', () {
    test('runs red at hard, amber in the middle, green at easy', () {
      final hard = intervalScaleColorAt(0);
      final middle = intervalScaleColorAt(0.5);
      final easy = intervalScaleColorAt(1);

      expect(hard.r, greaterThan(hard.g));
      expect(hard.r, greaterThan(hard.b));
      expect(middle.r, greaterThan(middle.b));
      expect(middle.g, greaterThan(middle.b));
      expect(easy.g, greaterThan(easy.r));
      expect(easy.g, greaterThan(easy.b));
      expect(hard.a, 1);
    });

    test('clamps the position and follows the value on the scale', () {
      expect(intervalScaleColorAt(-1), intervalScaleColorAt(0));
      expect(intervalScaleColorAt(2), intervalScaleColorAt(1));
      expect(intervalScaleColor(100, 100, 300), intervalScaleColorAt(0));
      expect(intervalScaleColor(300, 100, 300), intervalScaleColorAt(1));
      expect(intervalScaleColor(5, 5, 5), intervalScaleColorAt(0.5));
    });
  });
}
