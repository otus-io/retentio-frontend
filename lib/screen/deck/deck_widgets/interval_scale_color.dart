import 'dart:math' as math;
import 'dart:ui' show Color;

// Hard (red) → Easy (blue) in one continuous hue sweep through amber, green
// and teal. Interpolated in OKLCH at constant lightness so the gradient looks
// even; same colours as the webapp.
const _hard = (l: 0.66, c: 0.18, h: 28.0);
const _easy = (l: 0.66, c: 0.16, h: 255.0);

/// Colour at [t] along the scale: 0 = hard (red) … 1 = easy (blue).
Color intervalScaleColorAt(double t) {
  final p = t.clamp(0.0, 1.0);
  return _oklchToColor(
    _hard.l + (_easy.l - _hard.l) * p,
    _hard.c + (_easy.c - _hard.c) * p,
    _hard.h + (_easy.h - _hard.h) * p,
  );
}

/// Position of [seconds] on a [min]…[max] scale (0…1); 0.5 when collapsed.
double intervalScalePosition(double seconds, double min, double max) {
  if (max <= min) return 0.5;
  return ((seconds.clamp(min, max) - min) / (max - min)).toDouble();
}

/// Colour of [seconds] on a [min]…[max] scale; the middle colour when collapsed.
Color intervalScaleColor(double seconds, double min, double max) {
  return intervalScaleColorAt(intervalScalePosition(seconds, min, max));
}

Color _oklchToColor(double l, double c, double hueDeg) {
  final h = hueDeg * math.pi / 180;
  final a = c * math.cos(h);
  final b = c * math.sin(h);
  final lp = math.pow(l + 0.3963377774 * a + 0.2158037573 * b, 3);
  final mp = math.pow(l - 0.1055613458 * a - 0.0638541728 * b, 3);
  final sp = math.pow(l - 0.0894841775 * a - 1.2914855480 * b, 3);
  final r = 4.0767416621 * lp - 3.3077115913 * mp + 0.2309699292 * sp;
  final g = -1.2684380046 * lp + 2.6097574011 * mp - 0.3413193965 * sp;
  final bl = -0.0041960863 * lp - 0.7034186147 * mp + 1.7076147010 * sp;
  return Color.from(
    alpha: 1,
    red: _gamma(r),
    green: _gamma(g),
    blue: _gamma(bl),
  );
}

double _gamma(double x) {
  final v = x <= 0.0031308 ? 12.92 * x : 1.055 * math.pow(x, 1 / 2.4) - 0.055;
  return v.clamp(0.0, 1.0).toDouble();
}
