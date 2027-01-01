import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/extensions/widget_extension.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/deck/bloc/deck_study_flip_card_controller_cubit.dart';
import 'package:retentio/screen/deck/card_widgets/card_flip_controller.dart';
import 'package:retentio/screen/deck/deck_widgets/interval_scale_color.dart';
import 'package:retentio/screen/deck/formatters/review_interval_label.dart';
import 'package:retentio/widgets/app_button.dart';

// Backward-compatible provider bridge for existing tests that override
// study bloc/state via Riverpod.
final deckStudyBlocProvider = Provider.autoDispose<DeckStudyBloc>(
  (ref) => throw UnimplementedError(
    'deckStudyBlocProvider is test-only compatibility bridge. '
    'Use BlocProvider<DeckStudyBloc> at runtime.',
  ),
);

final deckStudyStateProvider = StreamProvider.autoDispose<DeckStudyState>((
  ref,
) async* {
  final bloc = ref.watch(deckStudyBlocProvider);
  yield bloc.state;
  yield* bloc.stream;
});

DeckStudyBloc readDeckStudyBloc(BuildContext context) {
  try {
    return context.read<DeckStudyBloc>();
  } catch (_) {
    final container = ProviderScope.containerOf(context, listen: false);
    return container.read(deckStudyBlocProvider);
  }
}

void requestDeckStudyIntervalSelected(
  BuildContext context,
  double intervalSeconds, {
  String? cardId,
}) {
  readDeckStudyBloc(
    context,
  ).add(DeckStudyIntervalSelected(intervalSeconds, cardId: cardId));
}

void requestDeckStudyNextCard(BuildContext context, {required String cardId}) {
  readDeckStudyBloc(context).add(DeckStudyNextCardRequested(cardId: cardId));
}

void requestDeckStudyReloadCurrentCard(BuildContext context) {
  readDeckStudyBloc(context).add(const DeckStudyReloadRequested());
}

void requestDeckStudyDue(BuildContext context) {
  readDeckStudyBloc(context).add(const DeckStudyDueRequested());
}

void requestDeckStudyTagFilterChanged(BuildContext context, String? tagId) {
  readDeckStudyBloc(context).add(DeckStudyTagFilterChanged(tagId));
}

/// Preferred size for the interval thumb at [textScaleFactor].
@visibleForTesting
Size intervalLabelThumbPreferredSize(double textScaleFactor) {
  return _IntervalFaceThumbShape(
    textScaleFactor: textScaleFactor,
  ).getPreferredSize(true, true);
}

/// Hold this long before the interval label shows, so a quick tap does not
/// flash a number.
@visibleForTesting
const intervalHoldRevealDelay = Duration(milliseconds: 300);

/// Dark green eyes and mouth, same as the webapp: at least 4.5:1 on every scale
/// colour, unlike white.
@visibleForTesting
const intervalFaceInk = Color(0xFF14261E);

/// Face badge thumb: filled with the scale colour, frowning at the hard end
/// and smiling at the easy end. Paints the interval pill above it only when
/// [showLabel]; the preferred size always includes the pill so the hit target
/// does not change while held.
class _IntervalFaceThumbShape extends SliderComponentShape {
  const _IntervalFaceThumbShape({
    this.textScaleFactor = 1.0,
    this.position = 0.5,
    this.showLabel = false,
  });

  final double textScaleFactor;

  /// 0 (hard) … 1 (easy); drives the mouth curve.
  final double position;
  final bool showLabel;

  static const double faceRadius = 14;
  static const double labelHeight = 22;
  static const double labelGap = 8;
  static const double labelHorizontalPadding = 8;
  static const double maxMouthBend = 4.5;

  /// Matches paint pill height when approximating from text scale alone.
  static double pillHeightForScale(double textScaleFactor) {
    const baseTextHeight = 12.0;
    return math.max(labelHeight, baseTextHeight * textScaleFactor + 6.0);
  }

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) {
    final halfHeight =
        faceRadius + labelGap + pillHeightForScale(textScaleFactor);
    return Size(64, halfHeight * 2);
  }

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter? labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    final color = sliderTheme.thumbColor!;

    if (showLabel && labelPainter != null) {
      _paintLabelPill(
        canvas: canvas,
        center: center,
        labelPainter: labelPainter,
        color: color,
        sizeWithOverflow: sizeWithOverflow,
      );
    }

    final ink = Paint()..color = intervalFaceInk;
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(1 + 0.15 * activationAnimation.value)
      ..drawCircle(
        const Offset(0, 1),
        faceRadius - 0.5,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.2)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
      )
      ..drawCircle(Offset.zero, faceRadius - 1.5, Paint()..color = color)
      ..drawCircle(Offset.zero, faceRadius - 1.5, stroke..strokeWidth = 2)
      ..drawCircle(const Offset(-4, -2), 1.6, ink)
      ..drawCircle(const Offset(4, -2), 1.6, ink)
      ..drawPath(
        Path()
          ..moveTo(-5, 4.5)
          ..quadraticBezierTo(
            0,
            4.5 + (position - 0.5) * 2 * maxMouthBend,
            5,
            4.5,
          ),
        stroke
          ..color = intervalFaceInk
          ..strokeWidth = 1.8,
      )
      ..restore();
  }

  void _paintLabelPill({
    required Canvas canvas,
    required Offset center,
    required TextPainter labelPainter,
    required Color color,
    required Size sizeWithOverflow,
  }) {
    labelPainter.layout();
    final pillW = math.max(
      36.0,
      labelPainter.width + labelHorizontalPadding * 2,
    );
    final pillH = math.max(labelHeight, labelPainter.height + 6.0);
    var pillCenter = Offset(
      center.dx,
      center.dy - faceRadius - labelGap - pillH / 2,
    );

    // Keep the pill inside the allocated overflow bounds so large text is not
    // clipped horizontally.
    if (!sizeWithOverflow.isEmpty && pillW < sizeWithOverflow.width) {
      const edgePadding = 8.0;
      final left = pillCenter.dx - pillW / 2;
      final right = pillCenter.dx + pillW / 2;
      final shift = math.max(
        edgePadding - left,
        math.min(0.0, sizeWithOverflow.width - edgePadding - right),
      );
      pillCenter = Offset(pillCenter.dx + shift, pillCenter.dy);
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: pillCenter, width: pillW, height: pillH),
        const Radius.circular(11),
      ),
      Paint()..color = color,
    );
    labelPainter.paint(
      canvas,
      Offset(
        pillCenter.dx - labelPainter.width / 2,
        pillCenter.dy - labelPainter.height / 2,
      ),
    );
  }
}

/// Hard → easy colour gradient track with a decorative ruler under it (a long
/// tick every [_majorEvery]).
class _IntervalScaleTrackShape extends SliderTrackShape
    with BaseSliderTrackShape {
  const _IntervalScaleTrackShape({required this.tickColor});

  final Color tickColor;

  static const int _ticks = 20;
  static const int _majorEvery = 5;
  static const int _gradientStops = 20;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
  }) {
    final rect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    final canvas = context.canvas;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
      Paint()
        ..shader = LinearGradient(
          colors: [
            for (var i = 0; i <= _gradientStops; i++)
              intervalScaleColorAt(i / _gradientStops),
          ],
        ).createShader(rect),
    );
    final tickPaint = Paint()..color = tickColor;
    for (var i = 0; i <= _ticks; i++) {
      final x = rect.left + rect.width * i / _ticks;
      final height = i % _majorEvery == 0 ? 10.0 : 6.0;
      canvas.drawRect(
        Rect.fromLTWH(x - 0.5, rect.bottom + 4, 1, height),
        tickPaint,
      );
    }
  }
}

/// Show answer on the front. On the back, an [IntervalScale] that submits the
/// review and moves to the next card.
class DeckViewIntervalSliderControls extends StatefulWidget {
  const DeckViewIntervalSliderControls({super.key, this.onReview});

  /// Called with the chosen interval just before the review is submitted.
  final ValueChanged<double>? onReview;

  @override
  State<DeckViewIntervalSliderControls> createState() =>
      _DeckViewIntervalSliderControlsState();
}

class _DeckViewIntervalSliderControlsState
    extends State<DeckViewIntervalSliderControls> {
  bool _committing = false;

  /// The card the scale on screen was drawn for.
  String? _drawnCardId;

  /// While a hide is being sent, a rating would land on the next card.
  bool _isHiding(DeckStudyState state) =>
      state.isHide && state.loadingPhase == DeckStudyLoadingPhase.initial;

  /// Commits [value], or the bloc's current selection when null (Enter or a
  /// screen-reader tap may land before the widget rebuilds from an arrow step).
  void _commit([double? value]) {
    if (_committing) return;
    final state = readDeckStudyBloc(context).state;
    // The scale may not have redrawn since the hide started or the card changed.
    final cardId = _drawnCardId;
    if (_isHiding(state) ||
        cardId == null ||
        cardId != state.cardDetail?.card.id) {
      return;
    }
    final seconds = (value ?? state.selectedInterval)
        .clamp(state.minInterval, state.maxInterval)
        .toDouble();
    setState(() => _committing = true);
    widget.onReview?.call(seconds);
    // A load already running may replace the card before these are handled.
    requestDeckStudyIntervalSelected(context, seconds, cardId: cardId);
    requestDeckStudyNextCard(context, cardId: cardId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final loc = AppLocalizations.of(context)!;
    CardFlipController? flipController;
    try {
      flipController = context.read<DeckStudyFlipCardControllerCubit>().state;
    } catch (_) {
      flipController = null;
    }

    return BlocConsumer<DeckStudyBloc, DeckStudyState>(
      bloc: readDeckStudyBloc(context),
      // A new card, or a failed submit that left the card in place, makes the
      // scale usable again.
      listenWhen: (previous, current) =>
          previous.cardDetail?.card.id != current.cardDetail?.card.id ||
          (current.loadingPhase == DeckStudyLoadingPhase.error &&
              previous.loadingPhase != DeckStudyLoadingPhase.error) ||
          (previous.isLoading && !current.isLoading),
      listener: (context, state) => setState(() => _committing = false),
      builder: (context, state) {
        _drawnCardId = state.cardDetail?.card.id;
        final hidden = _committing || state.isLoading || _isHiding(state);
        Widget buildPanel(bool isFront) {
          // Fade out once a review is committed so the scale does not vanish
          // abruptly while the next card loads.
          return IgnorePointer(
            ignoring: hidden,
            child: AnimatedOpacity(
              opacity: hidden ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  border: Border(
                    top: BorderSide(
                      color: scheme.outline.withValues(alpha: 0.28),
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: isFront
                      ? AppButton(
                          label: loc.showAnswer,
                          onPressed: () => flipController?.showBack(),
                          variant: AppButtonVariant.primary,
                          size: AppButtonSize.md,
                          fullWidth: true,
                        )
                      : IntervalScale(
                          min: state.minInterval,
                          max: state.maxInterval,
                          value: state.selectedInterval,
                          isDisabled: hidden,
                          onChanged: (v) => requestDeckStudyIntervalSelected(
                            context,
                            v,
                            cardId: _drawnCardId,
                          ),
                          onCommit: _commit,
                        ),
                ),
              ),
            ),
          );
        }

        if (flipController == null) {
          // Fallback when flip controller is unavailable: keep study flow usable
          // by showing the "back" controls directly (the interval scale).
          return buildPanel(false);
        }

        final controller = flipController;
        return AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            return buildPanel(controller.isFront);
          },
        );
      },
    );
  }
}

/// A hard ↔ easy colour scale from [min] to [max] seconds: tapping anywhere
/// commits that interval on release; the number shows only while the pointer is
/// held. Keyboard users move the thumb with the arrow keys (the number shows
/// while focused) and commit with Enter.
class IntervalScale extends StatefulWidget {
  const IntervalScale({
    super.key,
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
    required this.onCommit,
    this.isDisabled = false,
  });

  final double min;
  final double max;
  final double value;
  final bool isDisabled;
  final ValueChanged<double> onChanged;

  /// Called without an interval for the last one passed to [onChanged].
  final void Function([double? value]) onCommit;

  @override
  State<IntervalScale> createState() => _IntervalScaleState();
}

class _IntervalScaleState extends State<IntervalScale> {
  // Slider also fires onChangeEnd for arrow keys; only a pointer release
  // commits, the keyboard commits with Enter.
  bool _pointerDown = false;

  /// True only while a pointer-up is being dispatched, so a keyboard step
  /// during a held press cannot commit.
  bool _releasing = false;

  /// Interval when the press started; a release that snaps back within half a
  /// division of it (a thumb tap) keeps this exact value.
  double? _startInterval;
  bool _held = false;
  bool _focused = false;
  Timer? _holdTimer;

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  void _endHold() {
    _holdTimer?.cancel();
    _held = false;
  }

  /// Clears a press the slider never finished (other button, gesture lost,
  /// scale hidden mid-press). On pointer up it runs after the dispatch, so the
  /// slider's own onChangeEnd has already seen the flag.
  void _releasePointer() {
    if (!mounted) return;
    _pointerDown = false;
    _releasing = false;
    if (_held || (_holdTimer?.isActive ?? false)) setState(_endHold);
  }

  Widget _buildSlider(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Flutter Slider asserts min < max; study state can emit equal bounds
    // (e.g. empty session → 0/0, or urgency 0). A collapsed range keeps the
    // thumb in the middle, matching its neutral face and colour.
    final minInterval = widget.min;
    final collapsed = widget.max <= minInterval;
    final maxInterval = collapsed ? minInterval + 1 : widget.max;
    final value = collapsed
        ? minInterval + 0.5
        : widget.value.clamp(minInterval, maxInterval);
    // The collapsed range is only drawn wider, never reported.
    double bounded(double v) =>
        collapsed ? minInterval : v.clamp(minInterval, maxInterval);
    final color = intervalScaleColor(widget.value, widget.min, widget.max);
    final showLabel =
        _held ||
        (_focused &&
            FocusManager.instance.highlightMode ==
                FocusHighlightMode.traditional);
    return Listener(
      onPointerDown: (_) => _pointerDown = true,
      onPointerUp: (_) {
        // Runs before the slider's own pointer-up handling (onChangeEnd).
        _releasing = true;
        scheduleMicrotask(_releasePointer);
      },
      // A cancelled press never commits: clear the flag before onChangeEnd.
      onPointerCancel: (_) => _releasePointer(),
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 10,
          trackShape: _IntervalScaleTrackShape(
            tickColor: scheme.onSurface.withValues(alpha: 0.3),
          ),
          thumbShape: _IntervalFaceThumbShape(
            textScaleFactor: MediaQuery.textScalerOf(context).scale(1),
            position: intervalScalePosition(
              widget.value,
              widget.min,
              widget.max,
            ),
            showLabel: showLabel,
          ),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 24),
          tickMarkShape: SliderTickMarkShape.noTickMark,
          showValueIndicator: ShowValueIndicator.never,
          thumbColor: color,
          disabledThumbColor: color,
          overlayColor: color.withValues(alpha: 0.12),
          valueIndicatorTextStyle: theme.textTheme.labelSmall?.copyWith(
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
        // Screen readers adjust with increase/decrease (which never commit)
        // and submit the chosen interval with a double-tap.
        child: MergeSemantics(
          child: Semantics(
            onTap: widget.isDisabled ? null : widget.onCommit,
            child: Slider(
              value: value,
              min: minInterval,
              max: maxInterval,
              divisions: 100,
              label: formatReviewIntervalLabel(widget.value),
              onChangeStart: widget.isDisabled
                  ? null
                  : (_) {
                      if (!_pointerDown) return;
                      _startInterval = widget.value;
                      _holdTimer?.cancel();
                      _holdTimer = Timer(intervalHoldRevealDelay, () {
                        if (mounted) setState(() => _held = true);
                      });
                    },
              onChanged: widget.isDisabled
                  ? null
                  : (v) => widget.onChanged(bounded(v)),
              onChangeEnd: widget.isDisabled
                  ? null
                  : (double v) {
                      _endHold();
                      if (!_pointerDown || !_releasing) return;
                      _pointerDown = false;
                      final start = _startInterval;
                      final halfDivision = (maxInterval - minInterval) / 200;
                      widget.onCommit(
                        bounded(
                          start != null && (v - start).abs() <= halfDivision
                              ? start
                              : v,
                        ),
                      );
                    },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = AppLocalizations.of(context)!;
    final captionStyle = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      spacing: 4,
      children: [
        Row(
          children: [
            Text(loc.hard, style: captionStyle),
            Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: (focused) {
                setState(() => _focused = focused);
              },
              onKeyEvent: (node, event) {
                final isEnter =
                    event.logicalKey == LogicalKeyboardKey.enter ||
                    event.logicalKey == LogicalKeyboardKey.numpadEnter;
                if (event is! KeyDownEvent || !isEnter || widget.isDisabled) {
                  return KeyEventResult.ignored;
                }
                widget.onCommit();
                return KeyEventResult.handled;
              },
              child: _buildSlider(context),
            ).expanded(),
            Text(loc.easy, style: captionStyle),
          ],
        ),
        Text(loc.scaleHint, textAlign: TextAlign.center, style: captionStyle),
      ],
    );
  }
}
