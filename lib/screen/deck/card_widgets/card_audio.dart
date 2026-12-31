import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/extensions/context_extension.dart';
import 'package:retentio/screen/deck/card_widgets/card_audio_autoplay.dart';
import 'package:retentio/screen/deck/providers/audio_player.dart';
import 'package:retentio/widgets/app_icon_button.dart';

/// Makes every [CardAudio] below it a still, ready-looking control with no
/// player, e.g. on a card that is animating away.
class StaticCardAudioScope extends InheritedWidget {
  const StaticCardAudioScope({super.key, required super.child});

  @override
  bool updateShouldNotify(StaticCardAudioScope oldWidget) => false;
}

class CardAudio extends StatefulWidget {
  const CardAudio({
    super.key,
    required this.audioUrl,
    this.color,
    this.compact = false,
    this.alignment = Alignment.center,
    this.useExternalScope = false,
    this.autoplayItem,
  });

  final Color? color;
  final String audioUrl;

  /// Icon-only control for the field tab bar (next to the note icon); no waveform.
  final bool compact;

  /// Where the compact icon sits inside its tap area.
  final Alignment alignment;

  /// When true, [audioUrlProvider] is already overridden above (e.g. by [FactContent]).
  final bool useExternalScope;

  /// Autoplays when its turn comes in the [CardAudioAutoplayQueue].
  final Object? autoplayItem;

  @override
  State<CardAudio> createState() => _CardAudioState();
}

class _CardAudioState extends State<CardAudio>
    with AutomaticKeepAliveClientMixin {
  static const _kCompactSize = 44.0;
  static const _kCompactIconSize = 22.0;
  static const _kFullHeight = 50.0;
  static const _kFullIconSize = 28.0;
  static const _kLoadingOpacity = 0.7;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (context.dependOnInheritedWidgetOfExactType<StaticCardAudioScope>() !=
        null) {
      return _staticControl();
    }
    final core = Consumer(
      builder: (context, ref, child) => _player(context, ref),
    );
    if (widget.useExternalScope) {
      return core;
    }
    return ProviderScope(
      overrides: [audioUrlProvider.overrideWithValue(widget.audioUrl)],
      child: core,
    );
  }

  Widget _player(BuildContext context, WidgetRef ref) {
    final audioState = ref.watch(audioPlayerProvider);
    final accent = widget.color ?? Colors.blue;

    if (audioState.loadFailed) {
      // Passes its turn on.
      return _autoplay(context, failed: true, child: _loadFailure(context));
    }

    final isReady = audioState.isReady;
    final isPlaying = ref.watch(
      audioPlayerProvider.select((value) => value.isPlaying),
    );
    final notifier = ref.read(audioPlayerProvider.notifier);
    // Keep play control geometry stable while the player prepares so the
    // tab bar / row does not reflow when isReady flips.
    final color = isReady ? accent : accent.withValues(alpha: _kLoadingOpacity);
    final turn = CardAudioAutoplayQueue.of(context);
    final onPlayPause = isReady
        ? () {
            turn.stop();
            notifier.playPause();
          }
        : null;

    final control = widget.compact
        ? _compactControl(
            color: color,
            isPlaying: isPlaying,
            onPressed: onPlayPause,
          )
        : _fullControl(
            accent: accent,
            color: color,
            isPlaying: isPlaying,
            isReady: isReady,
            onPressed: onPlayPause,
          );
    return _autoplay(context, ready: isReady, child: control);
  }

  Widget _autoplay(
    BuildContext context, {
    bool ready = false,
    bool failed = false,
    required Widget child,
  }) {
    final item = widget.autoplayItem;
    final turn = CardAudioAutoplayQueue.of(context);
    return _Autoplay(
      stopped: turn.stopped,
      waitWhileCovered: turn.waitWhileCovered,
      play:
          CardAudioAutoplayGate.of(context) &&
          item != null &&
          identical(turn.item, item),
      ready: ready,
      failed: failed,
      onDone: () => turn.done(item!),
      child: child,
    );
  }

  Widget _staticControl() {
    final color = widget.color ?? Colors.blue;
    void noop() {}
    if (widget.compact) {
      return _compactControl(color: color, isPlaying: false, onPressed: noop);
    }
    return SizedBox(
      height: _kFullHeight,
      child: Align(
        alignment: Alignment.centerLeft,
        child: AppIconButton(
          icon: LucideIcons.volume2,
          size: _kFullIconSize,
          iconSize: _kFullIconSize,
          padding: const EdgeInsets.all(8),
          color: color,
          onPressed: noop,
        ),
      ),
    );
  }

  Widget _loadFailure(BuildContext context) {
    final failIcon = Icon(
      LucideIcons.volumeX,
      size: widget.compact ? 20 : _kFullIconSize,
      color: Theme.of(context).disabledColor,
    );
    return widget.compact
        ? Tooltip(
            message: context.loc.cardAudioUnavailable,
            child: SizedBox(
              width: _kCompactSize,
              height: _kCompactSize,
              child: Align(alignment: widget.alignment, child: failIcon),
            ),
          )
        : SizedBox(
            height: _kFullHeight,
            child: Tooltip(
              message: context.loc.cardAudioUnavailable,
              child: Center(child: failIcon),
            ),
          );
  }

  Widget _compactControl({
    required Color color,
    required bool isPlaying,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: _kCompactSize,
      height: _kCompactSize,
      child: IconButton(
        padding: EdgeInsets.zero,
        alignment: widget.alignment,
        constraints: const BoxConstraints(
          minWidth: _kCompactSize,
          minHeight: _kCompactSize,
        ),
        iconSize: _kCompactIconSize,
        color: color,
        onPressed: onPressed,
        icon: Icon(isPlaying ? LucideIcons.pause : LucideIcons.volume2),
      ),
    );
  }

  Widget _fullControl({
    required Color accent,
    required Color color,
    required bool isPlaying,
    required bool isReady,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: _kFullHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AppIconButton(
            icon: isPlaying ? LucideIcons.pause : LucideIcons.volume2,
            size: _kFullIconSize,
            iconSize: _kFullIconSize,
            padding: const EdgeInsets.all(8),
            color: color,
            onPressed: onPressed,
          ),
          Expanded(
            child: Consumer(
              builder: (context, ref, _) => _progressSlider(
                context,
                ref,
                accent: accent,
                isReady: isReady,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressSlider(
    BuildContext context,
    WidgetRef ref, {
    required Color accent,
    required bool isReady,
  }) {
    final position = ref.watch(
      audioPlayerProvider.select((value) => value.positionMs),
    );
    final max = ref.watch(
      audioPlayerProvider.select((value) => value.maxDurationMs),
    );
    final progress = max > 0 ? position.clamp(0, max) : 0;
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 3,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
        activeTrackColor: accent,
        inactiveTrackColor: Theme.of(context).colorScheme.secondaryContainer,
        thumbColor: accent,
        disabledActiveTrackColor: accent.withValues(alpha: _kLoadingOpacity),
        disabledInactiveTrackColor: Theme.of(
          context,
        ).colorScheme.secondaryContainer,
        disabledThumbColor: accent.withValues(alpha: _kLoadingOpacity),
      ),
      child: Slider(
        value: progress.toDouble(),
        min: 0,
        max: (max <= 0 ? 1 : max).toDouble(),
        onChanged: !isReady || max <= 0
            ? null
            : (value) => ref
                  .read(audioPlayerProvider.notifier)
                  .seekToMs(value.round()),
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

/// Plays the clip once each time [play] turns on, and pauses it when it turns off.
/// [onDone] follows a clip that played to its end or cannot play.
class _Autoplay extends ConsumerStatefulWidget {
  const _Autoplay({
    required this.play,
    required this.ready,
    required this.failed,
    required this.onDone,
    required this.stopped,
    required this.waitWhileCovered,
    required this.child,
  });

  final bool play;
  final bool ready;
  final bool failed;
  final VoidCallback onDone;

  /// True once a tap has ended the sequence.
  final ValueGetter<bool> stopped;
  final bool waitWhileCovered;
  final Widget child;

  @override
  ConsumerState<_Autoplay> createState() => _AutoplayState();
}

class _AutoplayState extends ConsumerState<_Autoplay> {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Autoplay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (!widget.play) {
      if (!_started) return;
      _started = false;
      unawaited(ref.read(audioPlayerProvider.notifier).pause());
    } else if (!_started &&
        (widget.ready || widget.failed) &&
        // Depending on the route brings us back here once it is uncovered.
        !(widget.waitWhileCovered &&
            ModalRoute.isCurrentOf(context) == false)) {
      _started = true;
      unawaited(_play());
    }
  }

  Future<void> _play() async {
    // Not during a build: finishing moves the queue on.
    await null;
    if (!_inView()) return;
    final finished =
        widget.failed ||
        await ref
            .read(audioPlayerProvider.notifier)
            .playFromStart(stillWanted: _inView);
    if (finished && mounted && widget.play) widget.onDone();
  }

  /// False behind a sheet or screen (e.g. while a fact is being recorded), and
  /// after the user has switched to another app.
  bool _inView() {
    if (!mounted ||
        !widget.play ||
        widget.stopped() ||
        ModalRoute.of(context)?.isCurrent == false) {
      return false;
    }
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return lifecycle == null || lifecycle == AppLifecycleState.resumed;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
