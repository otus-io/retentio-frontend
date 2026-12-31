import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/screen/deck/bloc/deck_audio_autoplay_cubit.dart';
import 'package:retentio/screen/deck/card_widgets/card_flip.dart';
import 'package:retentio/screen/deck/card_widgets/card_menu.dart';
import 'package:retentio/screen/deck/deck_view_screen.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_audio_sheet.dart';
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
  /// Whether a clip played runs to its end.
  static bool finishes = false;

  String clip = '';
  ProcessingState _state = ProcessingState.ready;
  static Completer<void>? nextSeekGate;

  /// Holds back the load of the named clip.
  static ({String clip, Completer<void> gate})? loadGate;
  Completer<void>? seekGate;

  @override
  Duration? get duration => const Duration(seconds: 1);
  @override
  Duration get position => Duration.zero;
  @override
  ProcessingState get processingState => _state;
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
    if (loadGate?.clip == clip) await loadGate!.gate.future;
    return const Duration(seconds: 1);
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    _state = ProcessingState.ready;
    _log.add('seek $clip');
    await (seekGate ?? nextSeekGate)?.future;
  }

  @override
  Future<void> play() async {
    _log.add('play $clip');
    if (finishes) _state = ProcessingState.completed;
  }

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

CardDetail _card(
  String id, {
  bool sameFrontClip = false,
  bool backColumns = false,
  bool brokenThree = false,
}) => CardDetail.fromJson({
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
          if (backColumns)
            {
              'type': 'audio',
              'value': brokenThree
                  ? (File('${_clips.path}/$id-broken.m4a')..createSync()).path
                  : _clip('$id-three'),
            }
          else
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
    _FakePlayer.finishes = false;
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

  test(
    'no column autoplays by default, and ticks are saved per deck',
    () async {
      expect(await DeckAudioPrefs.loadColumns('a'), isEmpty);

      final cubit = DeckAudioAutoplayCubit('a');
      await cubit.setColumn('One', true);
      await cubit.setColumn('Two', true);
      await cubit.setColumn('One', false);

      expect(cubit.state, {'Two'});
      expect(await DeckAudioPrefs.loadColumns('a'), {'Two'});
      expect(await DeckAudioPrefs.loadColumns('b'), isEmpty);
      await cubit.close();
    },
  );

  test('a tick made as the screen closes is still saved', () async {
    await DeckAudioPrefs.saveColumns('a', {'One'});
    final cubit = DeckAudioAutoplayCubit('a');
    final ticked = cubit.setColumn('Two', true);
    await cubit.close();
    await ticked;

    expect(await DeckAudioPrefs.loadColumns('a'), {'One', 'Two'});
  });

  test('a tick made while loading keeps the saved columns', () async {
    await DeckAudioPrefs.saveColumns('a', {'One'});
    final cubit = DeckAudioAutoplayCubit('a');
    await cubit.setColumn('Two', true);

    expect(cubit.state, {'One', 'Two'});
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
      expect(await notifier.playFromStart(), isFalse);
      _log.clear();
      _FakePlayer.finishes = true;
      expect(await notifier.playFromStart(), isTrue);

      expect(_log, ['pause clip', 'seek clip', 'play clip']);
    });

    test('a pause while rewinding cancels the play', () async {
      final notifier = await start();
      player.seekGate = Completer<void>();
      final playing = notifier.playFromStart();
      await pumpEventQueue();
      await notifier.pause();
      player.seekGate!.complete();
      await playing;

      expect(_log, ['pause clip', 'seek clip', 'pause clip']);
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

      expect(_log, ['pause clip', 'seek clip', 'pause clip']);
    });

    test('a play no longer wanted after rewinding is dropped', () async {
      final notifier = await start();
      await notifier.playFromStart(stillWanted: () => false);

      expect(_log, ['pause clip', 'seek clip']);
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
      Set<String> columns = const {'One', 'Two', 'Four'},
      bool sameFrontClip = false,
      bool backColumns = false,
      bool brokenThree = false,
      List<String> cards = const ['a', 'b'],
    }) async {
      final deck = sampleDeck();
      await DeckAudioPrefs.saveColumns(deck.id, columns);
      final harness = FakeDeckStudyBlocHarness(
        deckId: deck.id,
        loadResults: [
          for (final id in cards)
            DeckStudyLoadResult(
              cardDetail: _card(
                id,
                sameFrontClip: sameFrontClip,
                backColumns: backColumns,
                brokenThree: brokenThree,
              ),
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
      await pump(tester, columns: const {});
      await flip(tester);

      expect(_log, isEmpty);
    });

    testWidgets('plays the side being shown, on new cards and flips', (
      tester,
    ) async {
      await pump(tester);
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
      await pump(tester);
      _log.clear();
      await tester.tap(find.text('Two'));
      await settle(tester);

      expect(heard(), contains('play a-second-tab'));
      expect(heard(), isNot(contains('play a-front')));
    });

    testWidgets('plays again for a second tab with the same clip', (
      tester,
    ) async {
      await pump(tester, sameFrontClip: true);
      expect(played(), ['play a-front']);
      _log.clear();
      await tester.tap(find.text('Two'));
      await settle(tester);

      expect(played(), ['play a-front']);
    });

    testWidgets('does not start behind a screen opened while rewinding', (
      tester,
    ) async {
      await pump(tester, columns: const {});
      final gate = Completer<void>();
      _FakePlayer.nextSeekGate = gate;
      addTearDown(() => _FakePlayer.nextSeekGate = null);
      await tester
          .element(find.byType(DeckMenu))
          .read<DeckAudioAutoplayCubit>()
          .setColumn('One', true);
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
      await pump(tester, cards: const []);

      final menu = tester.element(find.byType(DeckMenu));
      expect(menu.read<DeckAudioAutoplayCubit>().state, isNotEmpty);
    });

    testWidgets('plays the next card, and not one being hidden', (
      tester,
    ) async {
      await (await SharedPreferences.getInstance()).setBool(
        'skip_hide_card_confirm',
        true,
      );
      await pump(tester);
      _log.clear();
      await tester.tap(find.byType(HideCardButton).hitTestable().first);
      await settle(tester);

      expect(heard().where((e) => e.startsWith('play')), ['play b-front']);
    });

    testWidgets('stays silent while another screen covers the card', (
      tester,
    ) async {
      await pump(tester, columns: const {});
      final context = tester.element(find.byType(DeckMenu));
      unawaited(
        Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
      );
      await tester.pumpAndSettle();
      await context.read<DeckAudioAutoplayCubit>().setColumn('One', true);
      await settle(tester);

      expect(heard().where((e) => e.startsWith('play')), isEmpty);
    });

    testWidgets('stays silent while the app is in the background', (
      tester,
    ) async {
      await pump(tester, columns: const {});
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      await tester
          .element(find.byType(DeckMenu))
          .read<DeckAudioAutoplayCubit>()
          .setColumn('One', true);
      await settle(tester);

      expect(heard().where((e) => e.startsWith('play')), isEmpty);
    });

    testWidgets('plays only ticked columns', (tester) async {
      await pump(tester, columns: const {'Four'});
      expect(played(), isEmpty);
      await flip(tester);

      expect(played(), ['play a-back']);
    });

    testWidgets('plays the ticked columns of a side one after another', (
      tester,
    ) async {
      _FakePlayer.finishes = true;
      await pump(tester, columns: const {'Three', 'Four'}, backColumns: true);
      await flip(tester);
      await settle(tester);

      expect(played(), ['play a-three', 'play a-back']);

      _log.clear();
      await flip(tester);
      await flip(tester);
      await settle(tester);
      expect(played(), ['play a-three', 'play a-back']);
    });

    testWidgets('passes over a clip that cannot play', (tester) async {
      _FakePlayer.finishes = true;
      await pump(
        tester,
        columns: const {'Three', 'Four'},
        backColumns: true,
        brokenThree: true,
      );
      await flip(tester);
      await settle(tester);

      expect(played(), ['play a-back']);
    });

    testWidgets('a tap keeps a clip still loading from cutting in', (
      tester,
    ) async {
      final gate = Completer<void>();
      _FakePlayer.loadGate = (clip: 'a-three', gate: gate);
      addTearDown(() => _FakePlayer.loadGate = null);
      await pump(tester, columns: const {'Three'}, backColumns: true);
      await flip(tester);
      await settle(tester);
      // The second clip of the back side is ready; the first is still loading.
      await tester.tap(find.byIcon(LucideIcons.volume2).hitTestable().at(1));
      await settle(tester);
      gate.complete();
      await settle(tester);

      expect(played(), ['play a-back']);
    });

    Future<void> openSheet(WidgetTester tester, List<String> columns) async {
      final cubit = DeckAudioAutoplayCubit('a');
      addTearDown(cubit.close);
      await tester.pumpWidget(
        buildTestableWidget(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    showDeckAudioSheet(context, cubit: cubit, columns: columns),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('explains itself and fits a short column list', (tester) async {
      await openSheet(tester, ['Word', 'Meaning']);

      expect(find.textContaining('play by itself'), findsOneWidget);
      expect(find.textContaining('one after another'), findsOneWidget);
      expect(find.byType(Divider), findsOneWidget);
      expect(
        tester.getSize(find.byType(DeckAudioSheet)).width,
        lessThanOrEqualTo(640),
      );
      // The default sheet would leave more than half of it empty.
      expect(tester.getSize(find.byType(DeckAudioSheet)).height, lessThan(300));

      await tester.tap(find.text('Meaning'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SwitchListTile>(
              find.widgetWithText(SwitchListTile, 'Meaning'),
            )
            .value,
        isTrue,
      );
      expect(await DeckAudioPrefs.loadColumns('a'), {'Meaning'});
    });

    testWidgets('scrolls a long column list by its rows', (tester) async {
      await openSheet(tester, [for (var i = 0; i < 40; i++) 'Column $i']);
      expect(find.text('Column 39').hitTestable(), findsNothing);
      for (var i = 0; i < 6; i++) {
        await tester.dragFrom(const Offset(400, 500), const Offset(0, -500));
        await tester.pumpAndSettle();
      }

      expect(find.text('Column 39').hitTestable(), findsOneWidget);
    });

    testWidgets('ticks columns from the deck menu', (tester) async {
      await pump(tester, columns: const {});
      await tester.tap(find.byType(DeckMenu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Autoplay audio'));
      await settle(tester);
      await tester.tap(find.widgetWithText(SwitchListTile, 'Back'));
      await settle(tester);

      expect(await DeckAudioPrefs.loadColumns(sampleDeck().id), {'Back'});
    });
  });
}
