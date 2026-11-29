import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/extensions/context_extension.dart';
import 'package:retentio/utils/audio_cache_utils.dart';
import 'package:retentio/utils/log.dart';
import 'package:retentio/widgets/app_icon_button.dart';

/// Downloads [url] into the audio cache; returns a playable path or null.
Future<String?> cacheContributionClip(
  String url, {
  AudioDownloadFn? download,
  Future<String> Function(String audioUrl)? cachePath,
}) async {
  final path = await ensureAudioCached(
    url,
    download: download,
    cachePath: cachePath,
  );
  if (path == null) return null;
  final playable = await renameMp3CacheToM4aIfFtyp(path);
  if (await File(playable).length() < kMinAudioFileBytesForPlayback) {
    return null;
  }
  return playable;
}

/// One player shared by a whole sheet. Clips download and play only on tap, so
/// a long list never holds more than one platform audio track (Android caps
/// them per app; one eager player per button exhausted the cap).
class ContributionAudioController extends ChangeNotifier {
  ContributionAudioController({
    AudioPlayer Function()? createPlayer,
    Future<String?> Function(String url)? fetchClip,
  }) : _createPlayer = createPlayer ?? AudioPlayer.new,
       _fetchClip = fetchClip ?? cacheContributionClip;

  final AudioPlayer Function() _createPlayer;
  final Future<String?> Function(String url) _fetchClip;

  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _stateSub;
  String? _activeUrl;
  bool _loading = false;
  bool _playing = false;
  bool _disposed = false;
  final Set<String> _failed = {};

  bool isLoading(String url) => _loading && _activeUrl == url;

  bool isPlaying(String url) => _playing && _activeUrl == url;

  bool hasFailed(String url) => _failed.contains(url);

  AudioPlayer get _ensurePlayer {
    final existing = _player;
    if (existing != null) return existing;
    final player = _createPlayer();
    _stateSub = player.playerStateStream.listen((s) {
      final playing =
          s.playing && s.processingState != ProcessingState.completed;
      if (playing == _playing) return;
      _playing = playing;
      _notify();
    });
    return _player = player;
  }

  /// Plays [url], pauses it when it is playing, or switches from another clip.
  Future<void> toggle(String url) async {
    final player = _ensurePlayer;
    if (_activeUrl == url) {
      if (_loading) return;
      if (_playing) {
        await player.pause();
        return;
      }
      if (player.processingState == ProcessingState.completed) {
        await player.seek(Duration.zero);
      }
      unawaited(player.play());
      return;
    }

    _activeUrl = url;
    _loading = true;
    _playing = false;
    _failed.remove(url);
    _notify();
    try {
      await player.stop();
      final path = await _fetchClip(url);
      if (_disposed || _activeUrl != url) return;
      if (path == null) throw StateError('clip unavailable: $url');
      await player.setFilePath(path);
      if (_disposed || _activeUrl != url) return;
      _loading = false;
      _notify();
      unawaited(player.play());
    } catch (e) {
      logger.e(e);
      if (_disposed || _activeUrl != url) return;
      _failed.add(url);
      _activeUrl = null;
      _loading = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_stateSub?.cancel());
    unawaited(_player?.dispose());
    super.dispose();
  }
}

/// Tap-to-play button backed by a shared [ContributionAudioController].
class ContributionAudioButton extends StatelessWidget {
  const ContributionAudioButton({
    super.key,
    required this.url,
    required this.controller,
  });

  final String url;
  final ContributionAudioController controller;

  static const _kSize = 44.0;
  static const _kIconSize = 22.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.isLoading(url)) {
          return const SizedBox(
            width: _kSize,
            height: _kSize,
            child: Center(
              child: SizedBox(
                width: _kIconSize - 4,
                height: _kIconSize - 4,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        final failed = controller.hasFailed(url);
        return AppIconButton(
          icon: failed
              ? LucideIcons.volumeX
              : controller.isPlaying(url)
              ? LucideIcons.pause
              : LucideIcons.volume2,
          tooltip: failed ? context.loc.cardAudioUnavailable : null,
          size: _kIconSize,
          color: failed ? Theme.of(context).disabledColor : scheme.primary,
          onPressed: () => controller.toggle(url),
        );
      },
    );
  }
}
