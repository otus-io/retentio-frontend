import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/models/card.dart' show CardDetail;
import 'package:retentio/screen/deck/card_widgets/card_audio.dart';
import 'package:retentio/screen/deck/card_widgets/card_flip.dart';
import 'package:retentio/screen/deck/card_widgets/card_flip_controller.dart';
import 'package:retentio/screen/deck/card_widgets/card_side_content.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';

@visibleForTesting
const studyCardExitDuration = Duration(milliseconds: 500);
const _kCardEnterDuration = Duration(milliseconds: 220);
const _kExitRotation = 14 * math.pi / 180;

/// The study card plus the interval controls. After a review the reviewed
/// card flies off like a swipe: left when the interval was below the default
/// (harder), right otherwise. The snapshot animates on its own, so a fast
/// network never cuts it short, and the reviewed card stays hidden until the
/// next one has loaded.
class DeckStudyCardStage extends StatefulWidget {
  const DeckStudyCardStage({
    super.key,
    required this.cardHeight,
    required this.bottomSpacing,
    required this.flipController,
  });

  final double cardHeight;
  final double bottomSpacing;
  final CardFlipController flipController;

  @override
  State<DeckStudyCardStage> createState() => _DeckStudyCardStageState();
}

class _DeckStudyCardStageState extends State<DeckStudyCardStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _exit =
      AnimationController(vsync: this, duration: studyCardExitDuration)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            setState(() => _leaving = null);
          }
        });

  /// Reviewed card and its direction (-1 left, 1 right) while it flies off.
  ({CardDetail detail, double direction})? _leaving;

  /// Card just reviewed; hidden until the next card loads or the submit fails.
  String? _reviewedId;

  @override
  void dispose() {
    _exit.dispose();
    super.dispose();
  }

  void _onReview(double seconds) {
    final state = context.read<DeckStudyBloc>().state;
    final detail = state.cardDetail;
    if (detail == null) return;
    final divisionHalf = (state.maxInterval - state.minInterval) / 200;
    setState(() {
      _leaving = (
        detail: detail,
        // The slider snaps to 100 divisions; tapping the thumb at the default
        // can land up to half a division below it and still counts as "easy".
        direction: seconds < state.midInterval - divisionHalf ? -1.0 : 1.0,
      );
      _reviewedId = detail.card.id;
    });
    _exit.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return BlocConsumer<DeckStudyBloc, DeckStudyState>(
      listenWhen: (previous, current) =>
          previous.loadingPhase != current.loadingPhase &&
          (current.loadingPhase == DeckStudyLoadingPhase.loaded ||
              current.loadingPhase == DeckStudyLoadingPhase.error),
      listener: (context, state) {
        if (_reviewedId == null) return;
        setState(() {
          _reviewedId = null;
          if (state.loadingPhase == DeckStudyLoadingPhase.error) {
            _exit.stop();
            _leaving = null;
          }
        });
      },
      builder: (context, state) {
        final detail = state.cardDetail;
        final leaving = _leaving;
        return Stack(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: widget.cardHeight,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Loading, or the reviewed card is gone while its
                        // review is still being sent.
                        if (state.isLoading ||
                            (detail != null && detail.card.id == _reviewedId))
                          const Center(child: CircularProgressIndicator())
                        else if (detail != null)
                          _CardEnter(
                            key: ValueKey(detail.card.id),
                            child: CardFlip(
                              height: widget.cardHeight,
                              width: double.infinity,
                              flipCardController: widget.flipController,
                              frontWidget: const CardSideContent(isFront: true),
                              backWidget: const CardSideContent(isFront: false),
                            ),
                          ),
                        if (leaving != null)
                          AnimatedBuilder(
                            key: const Key('study_card_leaving'),
                            animation: _exit,
                            builder: (context, child) {
                              final t = Curves.easeIn.transform(_exit.value);
                              final dx = leaving.direction * t;
                              return Opacity(
                                opacity: 1 - t,
                                child: Transform.translate(
                                  offset: Offset(dx * 1.2 * screenWidth, 0),
                                  child: Transform.rotate(
                                    angle: dx * _kExitRotation,
                                    child: child,
                                  ),
                                ),
                              );
                            },
                            child: IgnorePointer(
                              child: _LeavingCard(
                                detail: leaving.detail,
                                height: widget.cardHeight,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: widget.bottomSpacing),
                ],
              ),
            ),
            Positioned(
              bottom: 0,
              width: screenWidth,
              child: DeckViewIntervalSliderControls(onReview: _onReview),
            ),
          ],
        );
      },
    );
  }
}

/// Fades and scales a newly shown card in.
class _CardEnter extends StatelessWidget {
  const _CardEnter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: _kCardEnterDuration,
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
      ),
      child: child,
    );
  }
}

/// Back side of the reviewed card, styled like the flip card face.
class _LeavingCard extends StatelessWidget {
  const _LeavingCard({required this.detail, required this.height});

  final CardDetail detail;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Card(
        elevation: 3,
        shadowColor: Colors.black.withValues(alpha: 0.18),
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        // A fresh player here would flash from loading to ready mid-flight.
        child: StaticCardAudioScope(
          child: CardSideContent(isFront: false, detail: detail),
        ),
      ),
    );
  }
}
