import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/models/card.dart' show CardDetail;
import 'package:retentio/screen/deck/bloc/deck_audio_autoplay_cubit.dart';
import 'package:retentio/screen/deck/card_widgets/card_audio.dart';
import 'package:retentio/screen/deck/card_widgets/card_audio_autoplay.dart';
import 'package:retentio/screen/deck/card_widgets/card_flip.dart';
import 'package:retentio/screen/deck/card_widgets/card_flip_controller.dart';
import 'package:retentio/screen/deck/card_widgets/card_side_content.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';

@visibleForTesting
const studyCardExitDuration = Duration(milliseconds: 500);
@visibleForTesting
const studyCardHideDuration = Duration(milliseconds: 700);
const _kCardEnterDuration = Duration(milliseconds: 220);
const _kExitRotation = 14 * math.pi / 180;
const _kHideShrink = 0.7;

/// Share of the hide spent shrinking a solid card, before it fades and the next
/// one comes in.
const _kHideSolid = 0.6;
const _kHideRise = 24.0;

/// The study card plus the interval controls. After a review the reviewed
/// card flies off like a swipe: left when the interval was below the default
/// (harder), right otherwise. The snapshot animates on its own, so a fast
/// network never cuts it short, and the reviewed card stays hidden until the
/// next one has loaded. A hidden card shrinks and fades instead, on the side it
/// was showing, since left and right stand for the rating.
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
            setState(() {
              _leaving = null;
              _hiding = null;
            });
          }
        });

  /// Reviewed card and its direction (-1 left, 1 right) while it flies off.
  ({CardDetail detail, double direction})? _leaving;

  /// The card on its way out after a hide. Its key moves the live card into
  /// the exit animation, keeping its field tab; its own controller keeps the
  /// side while the shared one resets for the next card.
  ({CardDetail detail, GlobalKey key, CardFlipController flip})? _hiding;

  /// Key of the live card, renewed for every card shown.
  GlobalKey _liveKey = GlobalKey();
  String? _liveId;

  /// Card just reviewed or hidden; not shown until the next card loads or the submit fails.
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
      _hiding = null;
      _reviewedId = detail.card.id;
    });
    _exit.duration = studyCardExitDuration;
    _exit.forward(from: 0);
  }

  void _onHide(CardDetail detail) {
    setState(() {
      _leaving = null;
      _hiding = (
        detail: detail,
        key: _liveKey,
        flip: CardFlipController()..isFront = widget.flipController.isFront,
      );
      _liveId = null;
      _reviewedId = detail.card.id;
    });
    _exit.duration = studyCardHideDuration;
    _exit.forward(from: 0);
  }

  /// [live] is false for a card on its way out, which never autoplays.
  Widget _flipCard(
    CardDetail detail,
    GlobalKey key,
    CardFlipController flip, {
    bool live = true,
  }) {
    final autoplay =
        live &&
        (context.watch<DeckAudioAutoplayCubit?>()?.state.isNotEmpty ?? false);
    Widget face({required bool isFront}) => ListenableBuilder(
      listenable: flip,
      child: CardSideContent(isFront: isFront, detail: detail),
      builder: (context, child) => CardAudioAutoplayGate(
        allow: autoplay && flip.isFront == isFront,
        child: child!,
      ),
    );
    return CardFlip(
      key: key,
      height: widget.cardHeight,
      width: double.infinity,
      flipCardController: flip,
      frontWidget: face(isFront: true),
      backWidget: face(isFront: false),
    );
  }

  Widget _liveCard(CardDetail detail) {
    if (detail.card.id != _liveId) {
      _liveId = detail.card.id;
      _liveKey = GlobalKey();
    }
    return _flipCard(detail, _liveKey, widget.flipController);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return BlocConsumer<DeckStudyBloc, DeckStudyState>(
      listenWhen: (previous, current) =>
          previous.loadingPhase != current.loadingPhase &&
          (current.loadingPhase == DeckStudyLoadingPhase.loaded ||
              current.loadingPhase == DeckStudyLoadingPhase.error ||
              current.isHide),
      listener: (context, state) {
        final detail = state.cardDetail;
        if (state.loadingPhase == DeckStudyLoadingPhase.initial) {
          if (detail != null) _onHide(detail);
          return;
        }
        if (state.loadingPhase == DeckStudyLoadingPhase.loading) return;
        if (_reviewedId == null) return;
        setState(() {
          _reviewedId = null;
          if (state.loadingPhase == DeckStudyLoadingPhase.error) {
            _exit.stop();
            _leaving = null;
            _hiding = null;
          }
        });
      },
      builder: (context, state) {
        final detail = state.cardDetail;
        final leaving = _leaving;
        final hiding = _hiding;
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
                          // A spinner behind a fading card would flash.
                          hiding != null
                              ? const SizedBox.shrink()
                              : const Center(child: CircularProgressIndicator())
                        else if (detail != null)
                          _CardEnter(
                            key: ValueKey(detail.card.id),
                            // Same size and color as the hidden card: coming in
                            // together would mask the shrinking.
                            delay: hiding == null
                                ? Duration.zero
                                : studyCardHideDuration * _kHideSolid,
                            child: _liveCard(detail),
                          ),
                        if (hiding != null)
                          AnimatedBuilder(
                            key: const Key('study_card_hiding'),
                            animation: _exit,
                            builder: (context, child) {
                              final t = Curves.easeInOut.transform(_exit.value);
                              final fade = const Interval(
                                _kHideSolid,
                                1,
                              ).transform(_exit.value);
                              return Opacity(
                                opacity: 1 - fade,
                                child: Transform.translate(
                                  offset: Offset(0, -_kHideRise * t),
                                  child: Transform.scale(
                                    scale: 1 - _kHideShrink * t,
                                    child: child,
                                  ),
                                ),
                              );
                            },
                            child: IgnorePointer(
                              child: _flipCard(
                                hiding.detail,
                                hiding.key,
                                hiding.flip,
                                live: false,
                              ),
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
class _CardEnter extends StatefulWidget {
  const _CardEnter({super.key, required this.delay, required this.child});

  final Duration delay;
  final Widget child;

  @override
  State<_CardEnter> createState() => _CardEnterState();
}

class _CardEnterState extends State<_CardEnter> {
  /// Fixed when the card appears, so a finished hide does not restart it.
  late final Duration _duration = widget.delay + _kCardEnterDuration;
  late final Curve _curve = Interval(
    widget.delay.inMicroseconds / _duration.inMicroseconds,
    1,
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: _duration,
      curve: _curve,
      builder: (context, t, child) => Opacity(
        opacity: t,
        // A double tap on Hide must not reach a card nobody has seen yet.
        child: IgnorePointer(
          ignoring: t == 0,
          child: Transform.scale(
            scale: 0.94 + 0.06 * t,
            // Silent until the card shows.
            child: CardAudioAutoplayGate(allow: t > 0, child: child!),
          ),
        ),
      ),
      child: widget.child,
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
