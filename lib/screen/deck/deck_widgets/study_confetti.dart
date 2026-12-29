import 'dart:math';

import 'package:flutter/material.dart';

/// Paper falling once over the done screen. Decoration only: it takes no taps,
/// and screen readers skip it.
class StudyConfetti extends StatefulWidget {
  const StudyConfetti({super.key});

  static const duration = Duration(seconds: 2);

  @override
  State<StudyConfetti> createState() => _StudyConfettiState();
}

class _StudyConfettiState extends State<StudyConfetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fall = AnimationController(
    vsync: this,
    duration: StudyConfetti.duration,
  )..forward();

  @override
  void dispose() {
    _fall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _ConfettiPainter(_fall, [
              scheme.primary,
              scheme.secondary,
              scheme.tertiary,
            ]),
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.fall, this.colors) : super(repaint: fall);

  final Animation<double> fall;
  final List<Color> colors;

  static const _pieces = 70;

  @override
  void paint(Canvas canvas, Size size) {
    final t = fall.value;
    if (t == 1) return;
    // The same seed gives every frame the same pieces.
    final random = Random(7);
    final paint = Paint();
    final opacity = min(1.0, (1 - t) * 3);
    for (var i = 0; i < _pieces; i++) {
      final x = random.nextDouble() * size.width;
      final start = -0.5 * random.nextDouble();
      final speed = 1.1 + 0.6 * random.nextDouble();
      final phase = random.nextDouble() * 2 * pi;
      paint.color = colors[i % colors.length].withValues(alpha: opacity);
      canvas
        ..save()
        ..translate(
          x + 14 * sin(phase + 5 * t),
          (start + speed * t) * size.height,
        )
        ..rotate(phase + 8 * t)
        ..drawRect(const Rect.fromLTWH(-4, -2.5, 8, 5), paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) =>
      colors != oldDelegate.colors;
}
