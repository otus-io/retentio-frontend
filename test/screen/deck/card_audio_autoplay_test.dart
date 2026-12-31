import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/screen/deck/bloc/deck_audio_autoplay_cubit.dart';
import 'package:retentio/screen/deck/card_widgets/card_flip.dart';
import 'package:retentio/screen/deck/card_widgets/card_menu.dart';
import 'package:retentio/screen/deck/deck_view_screen.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_menu.dart';
import 'package:retentio/screen/deck/providers/audio_player.dart';
import 'package:retentio/screen/deck/providers/card_audio_mic_handoff.dart';
import 'package:retentio/screen/deck/providers/deck_audio_prefs.dart';
import 'package:retentio/utils/audio_cache_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/card_test_samples.dart';
import '../../helpers/fake_deck_study_bloc.dart';
import '../../helpers/test_wrapper.dart';

final _log = <String>[];

class _FakePlayer implements AudioPlayer {
  String clip = '';
  static Completer<void>? nextSeekGate;
  Completer<void>? seekGate;

  @override
  Duration? get duration => const Duration(seconds: 1);
  @override
  Duration get position => Duration.zero;
  @override
  ProcessingState get processingState => ProcessingState.ready;
  @override
  Stream<PlayerState> get playerStateStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  Future<Duration?> setFilePath(
    String path, {
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) async {
    clip = path.split('/').last.replaceAll('.m4a', '');
    return const Duration(seconds: 1);
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    _log.add('seek $clip');
    await (seekGate ?? nextSeekGate)?.future;
  }

  @override
  Future<void> play() async => _log.add('play $clip');
  @override
  Future<void> pause() async => _log.add('pause $clip');
  @override
  Future<void> dispose() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

late Directory _clips;

String _clip(String name) {
  final file = File('${_clips.path}/$name.m4a')
    ..writeAsBytesSync(List.filled(kMinAudioFileBytesForPlayback, 1));
  return file.path;
}

CardDetail _card(String id, {bool sameFrontClip = false}) =>
    CardDetail.fromJson({
      'urgency': 0.5,
      'card': {
        'id': id,
        'fact_id': 'fact-$id',
        'due_date': 9999999999,
        'last_review': 1,
        'front': [
          {
            'field': 'One',
            'items': [
              {'type': 'audio', 'value': _clip('$id-front')},
            ],
          },
          {
            'field': 'Two',
            'items': [
              {
                'type': 'audio',
                'value': _clip(sameFrontClip ? '$id-front' : '$id-second-tab'),
              },
            ],
          },
        ],
        'back': [
          {
            'field': 'Three',
            'items': [
              {'type': 'text', 'value': 'no audio here'},
            ],
          },
          {
            'field': 'Four',
            'items': [
              {'type': 'audio', 'value': _clip('$id-back')},
              {'type': 'audio', 'value': _clip('$id-back-extra')},
            ],
          },
        ],
      },
    });

void main() {
  setUpAll(setupTestEnvironment);
  tearDownAll(tearDownTestEnvironment);
  setUp(() {
    _log.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
          const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
          MockStreamHandler.inline(onListen: (_, _) {}),
        );
    _clips = Directory.systemTemp.createTempSync();
    addTearDown(() => _clips.deleteSync(recursive: true));
    final factory = AudioPlayerNotifier.playerFactory;
    addTearDown(() => AudioPlayerNotifier.playerFactory = factory);
    AudioPlayerNotifier.playerFactory = _FakePlayer.new;
    SharedPreferences.setMockInitialValues({});
  });

  test('autoplay is off by default and saved per deck', () async {
    expect(await DeckAudioPrefs.loadAutoplay('a'), isFalse);

    final cubit = DeckAudioAutoplayCubit('a');
    await cubit.toggle();

    expect(cubit.state, isTrue);
    expect(await DeckAudioPrefs.loadAutoplay('a'), isTrue);
    expect(await DeckAudioPrefs.loadAutoplay('b'), isFalse);
    final reopened = DeckAudioAutoplayCubit('a');
    await expectLater(reopened.stream, emits(true));
    await cubit.close();
    await reopened.close();
  });

  test('a toggle made while loading wins over the saved value', () async {
    await DeckAudioPrefs.saveAutoplay('a', true);
    final cubit = DeckAudioAutoplayCubit('a');
    final toggled = cubit.toggle();
    await toggled;
    await pumpEventQueue();

    expect(cubit.state, isTrue);
    await cubit.close();
  });

  group('AudioPlayerNotifier', () {
    late _FakePlayer player;
    late ProviderContainer container;

    Future<AudioPlayerNotifier> start() async {
      player = _FakePlayer();
      AudioPlayerNotifier.playerFactory = () => player;
      container = ProviderContainer(
        overrides: [audioUrlProvider.overrideWithValue(_clip('clip'))],
      );
      addTearDown(container.dispose);
      container.listen(audioPlayerProvider, (_, _) {});
      while (!container.read(audioPlayerProvider).isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      return container.read(audioPlayerProvider.notifier);
    }

    test('playFromStart rewinds and plays', () async {
      final notifier = await start();
      await notifier.playFromStart();

      expect(_log, ['seek clip', 'play clip']);
    });

    test('a pause while rewinding cancels the play', () async {
      final notifier = await start();
      player.seekGate = Completer<void>();
      final playing = notifier.playFromStart();
      await pumpEventQueue();
      await notifier.pause();
      player.seekGate!.complete();
      await playing;

      expect(_log, ['seek clip', 'pause clip']);
    });

    test('a mic handoff while rewinding cancels the play', () async {
      final notifier = await start();
      player.seekGate = Completer<void>();
      final playing = notifier.playFromStart();
      await pumpEventQueue();
      await container
          .read(cardAudioMicHandoffProvider.notifier)
          .pauseAllForMic();
      player.seekGate!.complete();
      await playing;

      expect(_log, ['seek clip', 'pause clip']);
    });

    test('a play no longer wanted after rewinding is dropped', () async {
      final notifier = await start();
      await notifier.playFromStart(stillWanted: () => false);

      expect(_log, ['seek clip']);
    });

    test('a manual start stops the other players', () async {
      final notifier = await start();
      final other = <String>[];
      container
          .read(cardAudioMicHandoffProvider.notifier)
          .register(() async => other.add('paused'));
      await notifier.playPause();

      expect(other, ['paused']);
      expect(_log.last, 'play clip');
    });

    test(
      'playFromStart stops the other players, so one clip is heard',
      () async {
        final first = await start();
        final players = [player, _FakePlayer()];
        AudioPlayerNotifier.playerFactory = () => players[1];
        final other = ProviderContainer(
          parent: container,
          overrides: [audioUrlProvider.overrideWithValue(_clip('other'))],
        );
        addTearDown(other.dispose);
        other.listen(audioPlayerProvider, (_, _) {});
        while (!other.read(audioPlayerProvider).isReady) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }

        await Future.wait([
          first.playFromStart(),
          other.read(audioPlayerProvider.notifier).playFromStart(),
        ]);

        expect(_log.where((e) => e.startsWith('play')), ['play other']);
        expect(_log, contains('pause clip'));
      },
    );
  });

  group('study screen', () {
    // Audio files load with real I/O, outside the test clock.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pumpAndSettle();
      }
    }

    List<String> heard() => _log.where((e) => !e.startsWith('seek')).toList();

    List<String> played() => _log.where((e) => e.startsWith('play')).toList();

    Future<void> pump(
      WidgetTester tester, {
      required bool enabled,
      bool sameFrontClip = false,
      List<String> cards = const ['a', 'b'],
    }) async {
      final deck = sampleDeck();
      await DeckAudioPrefs.saveAutoplay(deck.id, enabled);
      final harness = FakeDeckStudyBlocHarness(
        deckId: deck.id,
        loadResults: [
          for (final id in cards)
            DeckStudyLoadResult(
              cardDetail: _card(id, sameFrontClip: sameFrontClip),
            ),
        ],
      );
      addTearDown(harness.dispose);
      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: deck),
          overrides: [deckStudyBlocProvider.overrideWithValue(harness.bloc)],
        ),
      );
      await settle(tester);
    }

    Future<void> flip(WidgetTester tester) async {
      await tester.tapAt(tester.getCenter(find.byType(CardFlip)));
      await tester.pumpAndSettle();
    }

    testWidgets('stays silent when off', (tester) async {
      await pump(tester, enabled: false);
      await flip(tester);

      expect(_log, isEmpty);
    });

    testWidgets('plays the side being shown, on new cards and flips', (
      tester,
    ) async {
      await pump(tester, enabled: true);
      expect(played(), ['play a-front']);

      _log.clear();
      await flip(tester);
      expect(played(), ['play a-back']);
      expect(heard(), contains('pause a-front'));

      _log.clear();
      await flip(tester);
      expect(played(), ['play a-front']);
      expect(heard(), contains('pause a-back'));
    });

    testWidgets('follows the selected front tab', (tester) async {
      await pump(tester, enabled: true);
      _log.clear();
      await tester.tap(find.text('Two'));
      await settle(tester);

      expect(heard(), contains('play a-second-tab'));
      expect(heard(), isNot(contains('play a-front')));
    });

    testWidgets('plays again for a second tab with the same clip', (
      tester,
    ) async {
      await pump(tester, enabled: true, sameFrontClip: true);
      expect(played(), ['play a-front']);
      _log.clear();
      await tester.tap(find.text('Two'));
      await settle(tester);

      expect(played(), ['play a-front']);
    });

    testWidgets('does not start behind a screen opened while rewinding', (
      tester,
    ) async {
      await pump(tester, enabled: false);
      final gate = Completer<void>();
      _FakePlayer.nextSeekGate = gate;
      addTearDown(() => _FakePlayer.nextSeekGate = null);
      await tester
          .element(find.byType(DeckMenu))
          .read<DeckAudioAutoplayCubit>()
          .toggle();
      await tester.pump();
      unawaited(
        Navigator.of(
          tester.element(find.byType(DeckMenu)),
        ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
      );
      await tester.pumpAndSettle();
      gate.complete();
      await settle(tester);

      expect(_log, contains('seek a-front'));
      expect(played(), isEmpty);
    });

    testWidgets('has the saved setting before the menu first opens', (
      tester,
    ) async {
      await pump(tester, enabled: true, cards: const []);

      final menu = tester.element(find.byType(DeckMenu));
      expect(menu.read<DeckAudioAutoplayCubit>().state, isTrue);
    });

    testWidgets('plays the next card, and not one being hidden', (
      tester,
    ) async {
      await (await SharedPreferences.getInstance()).setBool(
        'skip_hide_card_confirm',
        true,
      );
      await pump(tester, enabled: true);
      _log.clear();
      await tester.tap(find.byType(HideCardButton).hitTestable().first);
      await settle(tester);

      expect(heard().where((e) => e.startsWith('play')), ['play b-front']);
    });

    testWidgets('stays silent while another screen covers the card', (
      tester,
    ) async {
      await pump(tester, enabled: false);
      final context = tester.element(find.byType(DeckMenu));
      unawaited(
        Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
      );
      await tester.pumpAndSettle();
      await context.read<DeckAudioAutoplayCubit>().toggle();
      await settle(tester);

      expect(heard().where((e) => e.startsWith('play')), isEmpty);
    });

    testWidgets('stays silent while the app is in the background', (
      tester,
    ) async {
      await pump(tester, enabled: false);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      await tester
          .element(find.byType(DeckMenu))
          .read<DeckAudioAutoplayCubit>()
          .toggle();
      await settle(tester);

      expect(heard().where((e) => e.startsWith('play')), isEmpty);
    });

    testWidgets('can be switched on from the deck menu', (tester) async {
      await pump(tester, enabled: false);
      await tester.tap(find.byType(DeckMenu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Autoplay audio'));
      await settle(tester);

      expect(played(), ['play a-front']);
      expect(await DeckAudioPrefs.loadAutoplay(sampleDeck().id), isTrue);
    });
  });
}
