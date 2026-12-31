import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:retentio/screen/deck/providers/card_audio_mic_handoff.dart';
import 'package:retentio/utils/audio_cache_utils.dart';
import 'package:retentio/utils/log.dart';

final audioPlayerProvider = NotifierProvider(
  AudioPlayerNotifier.new,
  dependencies: [audioUrlProvider],
);
final audioUrlProvider = Provider.autoDispose<String>(
  (ref) => throw UnimplementedError(
    'audioUrlProvider must be overridden in AudioPlayerNotifier',
  ),
);

Future<void> _logInvalidAudioFile(String path) async {
  final f = File(path);
  if (!await f.exists()) return;
  final n = await f.length();
  final head = <int>[];
  await for (final chunk in f.openRead(0, 12)) {
    head.addAll(chunk);
    if (head.length >= 12) break;
  }
  final hex = head.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  final isFtypM4a = head.length >= 8 && bytesLookLikeIsoBmffFtyp(head);
  logger.e(
    'preparePlayer diagnostics: bytes=$n prefixHex=$hex '
    '${isFtypM4a && n < kMinAudioFileBytesForPlayback ? "(empty M4A shell — no mic audio on Simulator, or upload failed) " : ""}'
    '(JSON error body often starts with 7b22)',
  );
}

class AudioPlayerNotifier extends Notifier<AudioPlayerState> {
  static const _kEndOfTrackToleranceMs = 200;

  @visibleForTesting
  static bool computeAtEnd({
    required ProcessingState processingState,
    required int liveDurationMs,
    required int livePositionMs,
  }) {
    final endThresholdMs = liveDurationMs > _kEndOfTrackToleranceMs
        ? liveDurationMs - _kEndOfTrackToleranceMs
        : liveDurationMs;
    return processingState == ProcessingState.completed ||
        (liveDurationMs > 0 && livePositionMs >= endThresholdMs);
  }

  @visibleForTesting
  static AudioPlayer Function() playerFactory = AudioPlayer.new;

  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _playerStateSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration?>? _durationSubscription;
  int? _micHandoffRegId;
  int _playRequest = 0;

  @override
  AudioPlayerState build() {
    final audioUrl = ref.watch(audioUrlProvider);
    final micHandoff = ref.read(cardAudioMicHandoffProvider.notifier);
    _initPlayers();
    _micHandoffRegId = micHandoff.register(pause);
    _loadAudio(audioUrl);
    ref.onDispose(() {
      logger.w('AudioPlayerNotifier  dispose');
      final id = _micHandoffRegId;
      if (id != null) {
        micHandoff.unregister(id);
      }
      _positionSubscription?.cancel();
      _playerStateSubscription?.cancel();
      _durationSubscription?.cancel();
      unawaited(_player?.dispose());
    });
    return AudioPlayerState(audioUrl: audioUrl);
  }

  void _initPlayers() {
    _player = playerFactory();
    _playerStateSubscription = _player?.playerStateStream.listen((playerState) {
      if (ref.mounted) {
        state = state.copyWith(
          isPlaying:
              playerState.playing &&
              playerState.processingState != ProcessingState.completed,
        );
      }
    });
    _positionSubscription = _player?.positionStream.listen((position) {
      if (ref.mounted) {
        state = state.copyWith(positionMs: position.inMilliseconds);
      }
    });
    _durationSubscription = _player?.durationStream.listen((duration) {
      if (ref.mounted && duration != null) {
        state = state.copyWith(maxDurationMs: duration.inMilliseconds);
      }
    });
  }

  Future<void> playPause() async {
    if (state.loadFailed || !state.isReady) return;
    final player = _player;
    if (player == null) return;
    if (state.isPlaying) {
      await pause();
      return;
    }
    final request = ++_playRequest;
    await _pauseOthers();
    if (!ref.mounted || request != _playRequest) return;
    final liveDurationMs =
        player.duration?.inMilliseconds ?? state.maxDurationMs;
    final livePositionMs = player.position.inMilliseconds;
    final atEnd = AudioPlayerNotifier.computeAtEnd(
      processingState: player.processingState,
      liveDurationMs: liveDurationMs,
      livePositionMs: livePositionMs,
    );
    if (atEnd) {
      await player.seek(Duration.zero);
      if (ref.mounted) {
        state = state.copyWith(positionMs: 0);
      }
    }
    if (!ref.mounted || request != _playRequest) return;
    await player.play();
  }

  /// [stillWanted] is asked once the clip is rewound. True if it played to the
  /// end.
  Future<bool> playFromStart({bool Function()? stillWanted}) async {
    final player = _player;
    if (player == null || state.loadFailed || !state.isReady) return false;
    final request = ++_playRequest;
    await _pauseOthers();
    // A pause in the meantime cancels this play.
    if (!ref.mounted || request != _playRequest) return false;
    // A finished clip still counts as playing, so play() would return at once.
    await player.pause();
    await player.seek(Duration.zero);
    if (!ref.mounted ||
        request != _playRequest ||
        stillWanted?.call() == false) {
      return false;
    }
    await player.play();
    return ref.mounted &&
        request == _playRequest &&
        player.processingState == ProcessingState.completed;
  }

  Future<void> _pauseOthers() => ref
      .read(cardAudioMicHandoffProvider.notifier)
      .pauseOthers(_micHandoffRegId);

  Future<void> pause() async {
    _playRequest++;
    await _player?.pause();
  }

  Future<void> seekToMs(int ms) async {
    if (state.loadFailed || !state.isReady) return;
    final max = state.maxDurationMs;
    final clamped = max > 0 ? ms.clamp(0, max) : ms.clamp(0, 1 << 30);
    final player = _player;
    if (player != null) {
      await player.seek(Duration(milliseconds: clamped));
    }
    if (ref.mounted) {
      state = state.copyWith(positionMs: clamped);
    }
  }

  Future<void> _loadAudio(String audioUrl) async {
    try {
      final path = await ensureAudioCached(audioUrl);
      if (path == null) {
        logger.e('音频缓存失败');
        if (ref.mounted) {
          state = state.copyWith(loadFailed: true);
        }
        return;
      }
      var pathForPlayer = await renameMp3CacheToM4aIfFtyp(path);
      final bytes = await File(pathForPlayer).length();
      if (bytes == 0) {
        logger.w('Audio file is empty: $pathForPlayer');
        if (ref.mounted) {
          state = state.copyWith(loadFailed: true);
        }
        return;
      }
      if (bytes < kMinAudioFileBytesForPlayback) {
        logger.w(
          'Audio file too small ($bytes B), skipping playback. '
          'Use a real device or Simulator → I/O → Microphone, then re-record.',
        );
        if (ref.mounted) {
          state = state.copyWith(loadFailed: true);
        }
        return;
      }
      final max = await _player?.setFilePath(pathForPlayer);
      if (!ref.mounted) return;
      final maxMs = max?.inMilliseconds ?? 0;
      state = state.copyWith(
        isReady: true,
        maxDurationMs: maxMs > 0 ? maxMs : state.maxDurationMs,
        positionMs: 0,
      );
    } catch (e) {
      logger.e(e);
      if (ref.mounted) {
        state = state.copyWith(loadFailed: true);
      }
      try {
        await _logInvalidAudioFile(await localAudioCachePath(audioUrl));
      } catch (_) {}
    }
  }
}

class AudioPlayerState {
  final String audioUrl;
  final bool isPlaying;
  final bool isReady;

  /// True when the file is missing, empty, too small, or decode/prepare failed.
  final bool loadFailed;

  /// Playback position in milliseconds (last known; kept while paused).
  final int positionMs;

  /// Total duration in milliseconds from native player, or 0 if unknown.
  final int maxDurationMs;

  AudioPlayerState({
    this.audioUrl = '',
    this.isPlaying = false,
    this.isReady = false,
    this.loadFailed = false,
    this.positionMs = 0,
    this.maxDurationMs = 0,
  });

  AudioPlayerState copyWith({
    String? audioUrl,
    bool? isPlaying,
    bool? isReady,
    bool? loadFailed,
    int? positionMs,
    int? maxDurationMs,
  }) => AudioPlayerState(
    audioUrl: audioUrl ?? this.audioUrl,
    isPlaying: isPlaying ?? this.isPlaying,
    isReady: isReady ?? this.isReady,
    loadFailed: loadFailed ?? this.loadFailed,
    positionMs: positionMs ?? this.positionMs,
    maxDurationMs: maxDurationMs ?? this.maxDurationMs,
  );
}
