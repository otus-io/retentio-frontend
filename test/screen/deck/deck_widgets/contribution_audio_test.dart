import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/screen/deck/deck_widgets/contribution_audio.dart';

import '../../../helpers/test_wrapper.dart';

class _FakePlayer extends Fake implements AudioPlayer {
  final _states = StreamController<PlayerState>.broadcast(sync: true);
  final List<String> calls = [];
  ProcessingState state = ProcessingState.idle;
  Object? loadError;

  /// When set, `play()` waits for it and then throws [playError].
  Completer<void>? playGate;
  Object? playError;

  /// When set, `seek()` / `pause()` wait for their gate; [seekError] /
  /// [pauseError] (read when the call starts) make them throw.
  Completer<void>? seekGate;
  Object? seekError;
  Completer<void>? pauseGate;
  Object? pauseError;

  void emit({required bool playing, ProcessingState? processing}) {
    state = processing ?? state;
    _states.add(PlayerState(playing, state));
  }

  @override
  Stream<PlayerState> get playerStateStream => _states.stream;

  @override
  ProcessingState get processingState => state;

  @override
  Future<Duration?> setFilePath(
    String filePath, {
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) async {
    calls.add('load $filePath');
    if (loadError != null) throw loadError!;
    state = ProcessingState.ready;
    return const Duration(seconds: 1);
  }

  @override
  Future<void> play() async {
    calls.add('play');
    if (playGate != null) await playGate!.future;
    if (playError != null) throw playError!;
    emit(playing: true);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    final error = pauseError;
    final gate = pauseGate;
    if (gate != null) await gate.future;
    if (error != null) throw error;
    emit(playing: false);
  }

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    calls.add('seek $position');
    if (seekGate != null) await seekGate!.future;
    if (seekError != null) throw seekError!;
  }

  @override
  Future<void> dispose() async {
    calls.add('dispose');
    await _states.close();
  }
}

void main() {
  late _FakePlayer player;
  late int created;
  late Map<String, Completer<String?>> fetches;

  /// The pending fetch for [url]; created on first use by the test or the controller.
  Completer<String?> fetch(String url) =>
      fetches.putIfAbsent(url, Completer<String?>.new);

  ContributionAudioController controller() => ContributionAudioController(
    createPlayer: () {
      created++;
      return player;
    },
    fetchClip: (url) =>
        fetch(url).future.whenComplete(() => fetches.remove(url)),
  );

  setUp(() {
    player = _FakePlayer();
    created = 0;
    fetches = {};
  });

  group('ContributionAudioController', () {
    test('a tap on another controller silences the first', () async {
      final first = controller();
      final other = _FakePlayer();
      final second = ContributionAudioController(
        createPlayer: () => other,
        fetchClip: (url) => fetch(url).future,
      );
      final a = first.toggle('/a');
      fetch('/a').complete('/tmp/a.m4a');
      await a;
      player.emit(playing: true);
      expect(first.isPlaying('/a'), isTrue);

      var stops = player.calls.where((c) => c == 'stop').length;
      final b = second.toggle('/b');
      expect(first.isPlaying('/a'), isFalse);
      expect(player.calls.where((c) => c == 'stop').length, stops + 1);
      fetch('/b').complete('/tmp/b.m4a');
      await b;
      other.emit(playing: true);

      stops = other.calls.where((c) => c == 'stop').length;
      await ContributionAudioController.stopCurrent();
      expect(other.calls.where((c) => c == 'stop').length, stops + 1);
      expect(second.isPlaying('/b'), isFalse);
      first.dispose();
      second.dispose();
    });

    test('creates no player until the first tap, then reuses one', () async {
      final c = controller();
      expect(created, 0);

      final first = c.toggle('/a');
      expect(c.isLoading('/a'), isTrue);
      expect(c.isLoading('/b'), isFalse);
      fetch('/a').complete('/tmp/a.m4a');
      await first;
      expect(c.isPlaying('/a'), isTrue);
      expect(c.isPlaying('/b'), isFalse);

      final second = c.toggle('/b');
      expect(c.isPlaying('/a'), isFalse);
      fetch('/b').complete('/tmp/b.m4a');
      await second;

      expect(created, 1);
      expect(player.calls, [
        'stop',
        'load /tmp/a.m4a',
        'play',
        'stop',
        'load /tmp/b.m4a',
        'play',
      ]);
      c.dispose();
      expect(player.calls.last, 'dispose');
    });

    test('tapping the active clip pauses, resumes, and replays', () async {
      final c = controller();
      final load = c.toggle('/a');
      fetch('/a').complete('/tmp/a.m4a');
      await load;

      await c.toggle('/a');
      expect(c.isPlaying('/a'), isFalse);
      await c.toggle('/a');
      expect(c.isPlaying('/a'), isTrue);

      player.emit(playing: true, processing: ProcessingState.completed);
      expect(c.isPlaying('/a'), isFalse);
      await c.toggle('/a');

      expect(player.calls.sublist(3), [
        'pause',
        'play',
        'seek 0:00:00.000000',
        'play',
      ]);
      c.dispose();
    });

    test('ignores a tap on the clip that is still loading', () async {
      final c = controller();
      final load = c.toggle('/a');
      await c.toggle('/a');
      fetch('/a').complete('/tmp/a.m4a');
      await load;
      expect(player.calls.where((e) => e == 'stop'), hasLength(1));
      c.dispose();
    });

    test(
      'marks a clip failed when it cannot be fetched, then retries',
      () async {
        final c = controller();
        final load = c.toggle('/a');
        fetch('/a').complete(null);
        await load;
        expect(c.hasFailed('/a'), isTrue);
        expect(c.isLoading('/a'), isFalse);

        final retry = c.toggle('/a');
        expect(c.hasFailed('/a'), isFalse);
        fetch('/a').complete('/tmp/a.m4a');
        await retry;
        expect(c.isPlaying('/a'), isTrue);
        c.dispose();
      },
    );

    test('marks a clip failed when the player cannot load it', () async {
      player.loadError = StateError('bad file');
      final c = controller();
      final load = c.toggle('/a');
      fetch('/a').complete('/tmp/a.m4a');
      await load;
      expect(c.hasFailed('/a'), isTrue);
      c.dispose();
    });

    test('drops a stale fetch once another clip was tapped', () async {
      final c = controller();
      final first = c.toggle('/a');
      final second = c.toggle('/b');
      fetch('/b').complete('/tmp/b.m4a');
      await second;
      fetch('/a').complete('/tmp/a.m4a');
      await first;
      expect(player.calls.where((e) => e.startsWith('load')), [
        'load /tmp/b.m4a',
      ]);
      expect(c.isPlaying('/b'), isTrue);
      c.dispose();
    });

    test('drops a stale failure once another clip was tapped', () async {
      final c = controller();
      final first = c.toggle('/a');
      final second = c.toggle('/b');
      fetch('/a').completeError(StateError('offline'));
      await first;
      expect(c.hasFailed('/a'), isFalse);
      expect(c.isLoading('/b'), isTrue);
      fetch('/b').complete('/tmp/b.m4a');
      await second;
      c.dispose();
    });

    test('drops a load that finishes after another tap', () async {
      final loaded = Completer<void>();
      final slow = _SlowLoadPlayer(loaded);
      final c = ContributionAudioController(
        createPlayer: () => slow,
        fetchClip: (url) async => '/tmp$url.m4a',
      );
      final first = c.toggle('/a');
      await Future<void>.delayed(Duration.zero);
      final second = c.toggle('/b');
      loaded.complete();
      await first;
      await second;
      expect(slow.plays, 1);
      expect(c.isPlaying('/b'), isTrue);
      c.dispose();
    });

    test('does nothing after dispose while a fetch is pending', () async {
      final c = controller();
      final load = c.toggle('/a');
      c.dispose();
      fetch('/a').complete('/tmp/a.m4a');
      await load;
      expect(player.calls.where((e) => e.startsWith('load')), isEmpty);
    });

    test('does nothing after dispose when a fetch fails', () async {
      final c = controller();
      final load = c.toggle('/a');
      c.dispose();
      fetch('/a').completeError(StateError('offline'));
      await load;
      expect(c.hasFailed('/a'), isFalse);
    });
  });

  group('ContributionAudioController generations', () {
    test('tapping A, B, then A again plays A', () async {
      final c = controller();
      final a1 = c.toggle('/a');
      final b = c.toggle('/b');
      final a2 = c.toggle('/a');
      fetch('/b').complete('/tmp/b.m4a');
      fetch('/a').complete('/tmp/a.m4a');
      await Future.wait([a1, b, a2]);
      expect(c.hasFailed('/a'), isFalse);
      expect(c.isPlaying('/a'), isTrue);
      expect(player.calls.where((e) => e.startsWith('load')), [
        'load /tmp/a.m4a',
      ]);
      c.dispose();
    });

    test('marks a clip failed when play throws', () async {
      player.playError = StateError('interrupted');
      final c = controller();
      final load = c.toggle('/a');
      fetch('/a').complete('/tmp/a.m4a');
      await load;
      await Future<void>.delayed(Duration.zero);
      expect(c.hasFailed('/a'), isTrue);
      expect(c.isPlaying('/a'), isFalse);
      c.dispose();
    });

    test('ignores a play failure after another tap', () async {
      player
        ..playGate = Completer<void>()
        ..playError = StateError('interrupted');
      final c = controller();
      final load = c.toggle('/a');
      fetch('/a').complete('/tmp/a.m4a');
      await load;
      final next = c.toggle('/b');
      player.playGate!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(c.hasFailed('/a'), isFalse);
      expect(c.isLoading('/b'), isTrue);
      fetch('/b').complete('/tmp/b.m4a');
      await next;
      c.dispose();
    });

    Future<ContributionAudioController> completedA() async {
      final c = controller();
      final load = c.toggle('/a');
      fetch('/a').complete('/tmp/a.m4a');
      await load;
      player.emit(playing: true, processing: ProcessingState.completed);
      return c;
    }

    test('a replay seek interrupted by another tap does not play A', () async {
      final c = await completedA();
      player.seekGate = Completer<void>();
      final replay = c.toggle('/a');
      final other = c.toggle('/b');
      player.seekGate!.complete();
      await replay;
      expect(player.calls.where((e) => e == 'play'), hasLength(1));
      fetch('/b').complete('/tmp/b.m4a');
      await other;
      expect(c.isPlaying('/b'), isTrue);
      c.dispose();
    });

    test('a replay seek interrupted by stop does not play', () async {
      final c = await completedA();
      player.seekGate = Completer<void>();
      final replay = c.toggle('/a');
      await c.stop();
      player.seekGate!.complete();
      await replay;
      expect(player.calls.where((e) => e == 'play'), hasLength(1));
      c.dispose();
    });

    test('a failing replay seek marks the clip failed', () async {
      final c = await completedA();
      player.seekError = StateError('seek');
      await c.toggle('/a');
      expect(c.hasFailed('/a'), isTrue);
      c.dispose();
    });

    test('a failing pause marks the clip failed', () async {
      final c = controller();
      final load = c.toggle('/a');
      fetch('/a').complete('/tmp/a.m4a');
      await load;
      player.pauseError = StateError('pause');
      await c.toggle('/a');
      expect(c.hasFailed('/a'), isTrue);
      c.dispose();
    });

    test('a pause that fails after a newer tap is ignored', () async {
      final c = controller();
      final load = c.toggle('/a');
      fetch('/a').complete('/tmp/a.m4a');
      await load;
      final gate = Completer<void>();
      player
        ..pauseGate = gate
        ..pauseError = StateError('pause');
      final firstPause = c.toggle('/a');
      player
        ..pauseGate = null
        ..pauseError = null;
      await c.toggle('/a');
      gate.complete();
      await firstPause;
      expect(c.hasFailed('/a'), isFalse);
      c.dispose();
    });

    test('a replay failure after another tap is ignored', () async {
      final c = await completedA();
      player
        ..seekGate = Completer<void>()
        ..seekError = StateError('seek');
      final replay = c.toggle('/a');
      final other = c.toggle('/b');
      player.seekGate!.complete();
      await replay;
      expect(c.hasFailed('/a'), isFalse);
      player.seekError = null;
      fetch('/b').complete('/tmp/b.m4a');
      await other;
      c.dispose();
    });

    test('stop clears the active clip and cancels a pending load', () async {
      final c = controller();
      await c.stop();
      expect(created, 0);

      final load = c.toggle('/a');
      await c.stop();
      expect(c.isLoading('/a'), isFalse);
      fetch('/a').complete('/tmp/a.m4a');
      await load;
      expect(c.isPlaying('/a'), isFalse);
      expect(player.calls.where((e) => e.startsWith('load')), isEmpty);
      expect(player.calls.last, 'stop');
      c.dispose();
    });
  });

  group('cacheContributionClip', () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('contrib_clip_'));
    tearDown(() => dir.deleteSync(recursive: true));

    Future<String?> run(List<int>? bytes) => cacheContributionClip(
      '/api/media/x',
      cachePath: (_) async => '${dir.path}/x.mp3',
      download: (url, path) async {
        if (bytes == null) return null;
        File(path).writeAsBytesSync(bytes);
        return path;
      },
    );

    test('returns the cached path for a real clip', () async {
      expect(await run(List.filled(512, 1)), '${dir.path}/x.mp3');
    });

    test('renames an ISO-BMFF clip to .m4a', () async {
      final bytes = [
        0,
        0,
        0,
        0,
        0x66,
        0x74,
        0x79,
        0x70,
        ...List.filled(512, 1),
      ];
      expect(await run(bytes), '${dir.path}/x.m4a');
    });

    test('returns null when the download fails', () async {
      expect(await run(null), isNull);
    });

    test('returns null for a clip too small to play', () async {
      expect(await run([1, 2, 3]), isNull);
    });

    test('reuses a clip renamed to .m4a instead of downloading', () async {
      File('${dir.path}/x.m4a').writeAsBytesSync(List.filled(512, 1));
      expect(await run(null), '${dir.path}/x.m4a');
    });

    test('downloads again when the renamed clip is too small', () async {
      File('${dir.path}/x.m4a').writeAsBytesSync([1, 2, 3]);
      expect(await run(List.filled(512, 1)), '${dir.path}/x.mp3');
    });
  });

  group('ContributionAudioButton', () {
    Future<ContributionAudioController> pump(WidgetTester tester) async {
      final c = controller();
      addTearDown(c.dispose);
      await tester.pumpWidget(
        buildTestableWidgetWithoutProvider(
          Scaffold(
            body: ContributionAudioButton(url: '/a', controller: c),
          ),
        ),
      );
      return c;
    }

    testWidgets('shows play, loading, then pause', (tester) async {
      await pump(tester);
      expect(find.byIcon(LucideIcons.volume2), findsOneWidget);

      await tester.tap(find.byIcon(LucideIcons.volume2));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      fetch('/a').complete('/tmp/a.m4a');
      await tester.pump();
      await tester.pump();
      expect(find.byIcon(LucideIcons.pause), findsOneWidget);
    });

    testWidgets('shows unavailable after a failed load', (tester) async {
      await pump(tester);
      await tester.tap(find.byIcon(LucideIcons.volume2));
      await tester.pump();
      fetch('/a').complete(null);
      await tester.pump();
      await tester.pump();
      expect(find.byIcon(LucideIcons.volumeX), findsOneWidget);
      expect(find.byTooltip('Audio unavailable'), findsOneWidget);
    });
  });
}

class _SlowLoadPlayer extends _FakePlayer {
  _SlowLoadPlayer(this.loaded);

  final Completer<void> loaded;
  int plays = 0;

  @override
  Future<Duration?> setFilePath(
    String filePath, {
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) async {
    if (filePath.endsWith('/a.m4a')) await loaded.future;
    return super.setFilePath(filePath);
  }

  @override
  Future<void> play() async {
    plays++;
    await super.play();
  }
}
