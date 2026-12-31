import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/deck/providers/audio_player.dart';
import 'package:retentio/screen/qa/qa_mode_screen.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:retentio/utils/audio_cache_utils.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_qa_api_adapter.dart';
import '../../helpers/test_wrapper.dart';

/// Plays every clip to its end at once, noting which.
class _FakePlayer implements AudioPlayer {
  _FakePlayer(this.played);

  final List<String> played;

  /// While set, a clip keeps playing until this completes.
  static Completer<void>? hold;
  static final paused = <String>[];
  String _clip = '';
  ProcessingState _state = ProcessingState.ready;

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
    _clip = path.split('/').last.replaceAll('.m4a', '');
    return duration;
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async =>
      _state = ProcessingState.ready;
  @override
  Future<void> play() async {
    played.add(_clip);
    await hold?.future;
    _state = ProcessingState.completed;
  }

  @override
  Future<void> pause() async => paused.add(_clip);
  @override
  Future<void> dispose() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Deck _importedDeck() => Deck.fromJson({
  'id': 'imp-1',
  'name': 'Imported deck',
  'rate': 30,
  'fields': ['日文', '中文'],
  'min_interval': 60,
  'def_interval': 300,
  'max_interval': 86400,
  'source_deck_id': 'src-1',
  'source_version': 15,
});

Deck _sourceDeck() => Deck.fromJson({
  'id': 'src-1',
  'name': 'My deck',
  'rate': 30,
  'fields': ['日文', '中文'],
  'min_interval': 60,
  'def_interval': 300,
  'max_interval': 86400,
});

void main() {
  late FakeQaApiAdapter adapter;

  setUp(() async {
    await setupTestEnvironment();
    await ApiService.clearToken();
    SharedPreferences.setMockInitialValues({});
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
  });

  tearDown(() {
    _FakePlayer.hold = null;
    _FakePlayer.paused.clear();
    AppToast.dismiss();
    networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter();
    tearDownTestEnvironment();
  });

  void useAdapter({
    List<String> factIds = const ['fact-1', 'fact-2'],
    Map<String, dynamic>? stats,
    bool qualityPutFails = false,
    bool contributionFails = false,
    String fact1Col0Model = 'claude',
    List<Map<String, dynamic>>? fact1Entries,
  }) {
    adapter = FakeQaApiAdapter(
      factIds: factIds,
      entriesByFactId: {
        'fact-1':
            fact1Entries ??
            [
              {'text': 'headword'},
              {'text': 'meaning'},
            ],
        'fact-2': [
          {'text': 'second'},
          {'image': 'img-1'},
        ],
        'fact-3': [
          {'text': 'third'},
        ],
      },
      qualityByFactId: {
        'fact-1': {
          '0': {
            'text': {'score': 10, 'model': fact1Col0Model},
          },
        },
      },
      stats: stats,
      qualityPutFails: qualityPutFails,
      contributionFails: contributionFails,
    );
    networkDioClient.dio.httpClientAdapter = adapter;
  }

  Future<void> startQaWalk(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Start QA'));
    await tester.pumpAndSettle();
  }

  Future<void> pumpQaMode(
    WidgetTester tester, {
    Deck? deck,
    bool startWalk = true,
  }) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => QaModeScreen(deck: deck ?? _importedDeck()),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('zh'), Locale('ja')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (startWalk) await startQaWalk(tester);
  }

  Future<List<String>> pumpAutoplayWalk(WidgetTester tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
          const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
          MockStreamHandler.inline(onListen: (_, _) {}),
        );
    final clips = Directory.systemTemp.createTempSync();
    addTearDown(() => clips.deleteSync(recursive: true));
    String clip(String name) => (File(
      '${clips.path}/$name.m4a',
    )..writeAsBytesSync(List.filled(kMinAudioFileBytesForPlayback, 1))).path;
    final played = <String>[];
    final factory = AudioPlayerNotifier.playerFactory;
    addTearDown(() => AudioPlayerNotifier.playerFactory = factory);
    AudioPlayerNotifier.playerFactory = () => _FakePlayer(played);
    SharedPreferences.setMockInitialValues({
      'audio_autoplay_columns_imp-1': ['日文', '中文'],
    });
    useAdapter(
      fact1Entries: [
        {'text': 'headword', 'audio': clip('first')},
        {'text': 'meaning', 'audio': clip('second')},
      ],
    );
    await pumpQaMode(tester);
    return played;
  }

  /// Lets the real file reads between clips run.
  Future<void> settleClips(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> openDialog(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Hide card'));
    await tester.pumpAndSettle();
  }

  Future<void> cancelDialog(WidgetTester tester) async {
    await tester.tap(find.text('Cancel'));
    await settleClips(tester);
  }

  for (final covered in [false, true]) {
    testWidgets(
      'plays the ticked columns in turn${covered ? ' once a dialog closes' : ''}',
      (tester) async {
        final played = await pumpAutoplayWalk(tester);
        if (covered) {
          // The clips are still loading when the dialog opens over them.
          await openDialog(tester);
          await settleClips(tester);
          expect(played, isEmpty);
          await cancelDialog(tester);
        }
        await settleClips(tester);
        expect(played, ['first', 'second']);

        // Ticking a box must not start the sequence over.
        await tester.tap(find.byType(Checkbox).first);
        await tester.pumpAndSettle();
        expect(played, ['first', 'second']);

        // Nor does opening a dialog and cancelling it.
        await openDialog(tester);
        await cancelDialog(tester);
        expect(played, ['first', 'second']);
      },
    );
  }

  testWidgets('a dialog leaves the playing clip alone and holds the next one', (
    tester,
  ) async {
    final finish = _FakePlayer.hold = Completer<void>();
    final played = await pumpAutoplayWalk(tester);
    await settleClips(tester);
    expect(played, ['first']);
    _FakePlayer.paused.clear();

    await openDialog(tester);
    expect(_FakePlayer.paused, isEmpty);
    _FakePlayer.hold = null;
    finish.complete();
    await settleClips(tester);
    expect(played, ['first']);

    await cancelDialog(tester);
    expect(played, ['first', 'second']);
  });

  testWidgets('a tap still ends the sequence after a dialog', (tester) async {
    final finish = _FakePlayer.hold = Completer<void>();
    final played = await pumpAutoplayWalk(tester);
    await settleClips(tester);
    // Tapping the second clip ends the sequence.
    await tester.tap(find.byIcon(LucideIcons.volume2).last);
    _FakePlayer.hold = null;
    finish.complete();
    await settleClips(tester);
    final heard = [...played];

    await openDialog(tester);
    await cancelDialog(tester);
    expect(played, heard);
    expect(played, ['first', 'second']);
  });

  group('qaAudioUrl', () {
    test('builds a media URL and passes absolute ones through', () {
      expect(qaAudioUrl(audioId: ' '), isNull);
      expect(qaAudioUrl(audioId: 'aud1'), '/api/media/aud1');
      expect(qaAudioUrl(audioId: '/api/media/aud1'), '/api/media/aud1');
      expect(qaAudioUrl(audioId: 'https://cdn/aud1'), 'https://cdn/aud1');
      expect(qaAudioUrl(audioId: 'http://cdn/aud1'), 'http://cdn/aud1');
    });

    test('uses pinned media_versions when present', () {
      expect(
        qaAudioUrl(
          audioId: 'eloc-00gqha52-2-21359-6677192576',
          mediaVersions: {'eloc-00gqha52-2-21359-6677192576': 1},
        ),
        '/api/media/eloc-00gqha52-2-21359-6677192576?v=1',
      );
    });

    test('omits v for overlay ids not in media_versions', () {
      // Fresh QA upload is owner working copy; ?v=sourceVersion would 404.
      expect(
        qaAudioUrl(audioId: 'newaud0001', mediaVersions: {'oldsnap001': 1}),
        '/api/media/newaud0001',
      );
      expect(
        qaAudioUrl(audioId: 'newaud0001', mediaVersions: {'newaud0001': 0}),
        '/api/media/newaud0001',
      );
    });
  });

  group('QaModeScreen', () {
    testWidgets('pre-checks columns someone already signed off', (
      tester,
    ) async {
      useAdapter(
        fact1Col0Model: 'human',
        stats: {
          'verified_aspects': 1,
          'total_aspects': 3,
          'columns': {
            '0': {'verified_aspects': 1, 'total_aspects': 2},
            '1': {'verified_aspects': 0, 'total_aspects': 2},
          },
        },
      );
      await pumpQaMode(tester);

      expect(find.text('日文'), findsOneWidget);
      expect(find.text('中文'), findsOneWidget);
      expect(find.text('headword'), findsOneWidget);
      expect(find.text('日文 50%'), findsOneWidget);
      expect(find.text('中文 0%'), findsOneWidget);
      expect(find.text('0 / 2 verified'), findsOneWidget);

      final checkboxes = tester
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .toList();
      expect(checkboxes.map((c) => c.value), [true, false]);
    });

    testWidgets(
      'Verified stays disabled until every scoreable column is checked',
      (tester) async {
        useAdapter();
        await pumpQaMode(tester);

        OutlinedButton disabledVerified() => tester.widget<OutlinedButton>(
          find.widgetWithText(OutlinedButton, 'Verified'),
        );
        expect(disabledVerified().onPressed, isNull);
        expect(find.text('Next'), findsNothing);

        await tester.tap(find.text('日文'));
        await tester.pumpAndSettle();
        expect(disabledVerified().onPressed, isNull);

        await tester.tap(find.text('中文'));
        await tester.pumpAndSettle();
        expect(find.widgetWithText(FilledButton, 'Verified'), findsOneWidget);
        expect(find.widgetWithText(FilledButton, 'Previous'), findsNothing);
      },
    );

    testWidgets('Previous is disabled when every scoreable column is checked', (
      tester,
    ) async {
      useAdapter();
      await pumpQaMode(tester);

      await tester.tap(find.text('日文'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('中文'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Verified'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilledButton, 'Previous'), findsOneWidget);

      await tester.tap(find.text('日文'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(OutlinedButton, 'Previous'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Previous'),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('Previous works on a signed-off fact left unchanged', (
      tester,
    ) async {
      useAdapter(
        factIds: const ['fact-2', 'fact-1', 'fact-3'],
        fact1Col0Model: 'human',
      );
      await pumpQaMode(tester);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('中文'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Verified'));
      await tester.pumpAndSettle();
      expect(find.text('third'), findsWidgets);
      await tester.tap(find.widgetWithText(FilledButton, 'Previous'));
      await tester.pumpAndSettle();

      final previous = find.widgetWithText(OutlinedButton, 'Previous');
      expect(tester.widget<OutlinedButton>(previous).onPressed, isNotNull);
      await tester.tap(previous);
      await tester.pumpAndSettle();
      expect(find.text('second'), findsWidgets);
    });

    testWidgets('Verified sends quality for checked columns and advances', (
      tester,
    ) async {
      useAdapter();
      await pumpQaMode(tester);

      await tester.tap(find.text('日文'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('中文'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Verified'));
      await tester.pumpAndSettle();

      expect(adapter.qualityPuts, hasLength(1));
      expect(
        (adapter.qualityPuts.first['entries'] as Map).keys,
        containsAll(<String>['0', '1']),
      );
      expect(find.text('second'), findsOneWidget);
      expect(find.text('1 / 2 verified'), findsOneWidget);
      expect(
        find.text("You're done with these columns. Thank you."),
        findsNothing,
      );
    });

    testWidgets('Verified signs the last fact and shows the complete screen', (
      tester,
    ) async {
      useAdapter(factIds: const ['fact-1']);
      await pumpQaMode(tester);

      expect(find.text('0 / 1 verified'), findsOneWidget);

      await tester.tap(find.text('日文'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('中文'));
      await tester.pumpAndSettle();

      final next = find.widgetWithText(FilledButton, 'Verified');
      expect(next, findsOneWidget);
      expect(tester.widget<FilledButton>(next).onPressed, isNotNull);

      await tester.tap(next);
      await tester.pumpAndSettle();

      expect(adapter.qualityPuts, hasLength(1));
      expect(find.textContaining('/ 1 verified'), findsNothing);
      expect(find.text('headword'), findsNothing);
      expect(
        find.text("You're done with these columns. Thank you."),
        findsOneWidget,
      );
      expect(find.byIcon(LucideIcons.circleCheck), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Back to Deck'), findsOneWidget);
    });

    testWidgets('Back to Deck pops the QA screen after walk complete', (
      tester,
    ) async {
      useAdapter(factIds: const ['fact-1']);
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/qa',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('Study deck')),
            routes: [
              GoRoute(
                path: 'qa',
                builder: (_, _) => QaModeScreen(deck: _importedDeck()),
              ),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            routerConfig: router,
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('zh'), Locale('ja')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await startQaWalk(tester);

      await tester.tap(find.text('日文'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('中文'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Verified'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Back to Deck'));
      await tester.pumpAndSettle();

      expect(find.text('Study deck'), findsOneWidget);
      expect(find.text('Quality Check'), findsNothing);
    });

    testWidgets('Skip moves on without signing off', (tester) async {
      useAdapter();
      await pumpQaMode(tester);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Skip'));
      await tester.pumpAndSettle();

      expect(find.text('second'), findsOneWidget);
      expect(adapter.qualityPuts, isEmpty);
      expect(find.text('0 / 2 verified'), findsOneWidget);
      // Nothing to skip to on the last fact.
      expect(
        tester
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Skip'))
            .onPressed,
        isNull,
      );
    });

    testWidgets('shows the API message when the PUT fails on Verified', (
      tester,
    ) async {
      useAdapter(qualityPutFails: true);
      await pumpQaMode(tester);

      await tester.tap(find.text('日文'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('中文'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Verified'));
      await tester.pumpAndSettle();

      expect(find.text('Card is not in the pinned snapshot'), findsOneWidget);
      expect(find.text('0 / 2 verified'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('Verified walks to the next fact and disables empty columns', (
      tester,
    ) async {
      useAdapter();
      await pumpQaMode(tester);

      await tester.tap(find.text('日文'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('中文'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Verified'));
      await tester.pumpAndSettle();

      expect(find.text('second'), findsOneWidget);
      expect(find.text('1 / 2 verified'), findsOneWidget);
      expect(find.text('Nothing to verify in this column'), findsOneWidget);
      final checkboxes = tester
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .toList();
      expect(checkboxes.last.onChanged, isNull);
    });

    testWidgets('editing a column sends a fact_edit contribution', (
      tester,
    ) async {
      useAdapter();
      await pumpQaMode(tester);

      await tester.tap(find.byIcon(LucideIcons.pencil).first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save card'));
      await tester.pumpAndSettle();

      expect(adapter.factPatches, contains('fact-1'));
      expect(adapter.contributionPosts, hasLength(1));
      expect(adapter.contributionPosts.first['entry_index'], 0);
      expect(find.text('Edit sent to the author'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('falls back to a numbered label for undeclared columns', (
      tester,
    ) async {
      useAdapter();
      await pumpQaMode(
        tester,
        deck: Deck.fromJson({
          'id': 'imp-1',
          'name': 'Imported deck',
          'rate': 30,
          'fields': ['', ''],
          'min_interval': 60,
          'def_interval': 300,
          'max_interval': 86400,
          'source_deck_id': 'src-1',
          'source_version': 15,
        }),
      );

      expect(find.text('Column 1'), findsOneWidget);
      expect(find.text('Column 2'), findsOneWidget);
    });

    testWidgets('column picker shows completion percent for every column', (
      tester,
    ) async {
      useAdapter(
        stats: {
          'columns': {
            '0': {'verified_aspects': 1, 'total_aspects': 2},
            '1': {'verified_aspects': 0, 'total_aspects': 2},
          },
        },
      );
      await pumpQaMode(tester, startWalk: false);

      expect(find.text('50%'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
    });

    testWidgets(
      'column picker ignores a second start while the walk is opening',
      (tester) async {
        useAdapter(
          stats: {
            'verified_aspects': 1,
            'total_aspects': 2,
            'columns': {
              '0': {'verified_aspects': 1, 'total_aspects': 2},
            },
          },
        );
        await pumpQaMode(tester);
        await tester.tap(find.byIcon(LucideIcons.columns3));
        await tester.pumpAndSettle();

        FilledButton startButton() => tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Start QA'),
        );

        // Clear both columns, then invoke the handler captured before rebuild
        // so an empty pick is ignored and the picker stays up.
        final startWithSelection = startButton().onPressed!;
        await tester.tap(find.text('日文'));
        await tester.tap(find.text('中文'));
        startWithSelection();
        await tester.pump();
        expect(find.text('Choose columns'), findsOneWidget);
        expect(startButton().onPressed, isNull);

        await tester.tap(find.text('日文'));
        await tester.pump();

        final hold = Completer<void>();
        final statsRequests = adapter.statsRequestCount;
        final idsRequests = adapter.factIdsRequestCount;
        adapter.statsHold = hold.future;
        try {
          final start = startButton().onPressed!;
          start();
          start();
          for (
            var i = 0;
            i < 10 && adapter.statsRequestCount == statsRequests;
            i++
          ) {
            await tester.pump(const Duration(milliseconds: 50));
          }

          expect(adapter.statsRequestCount, statsRequests + 1);
          expect(adapter.factIdsRequestCount, idsRequests + 1);
          // The picker closes at once; the walk shows a spinner while loading.
          expect(find.byType(CheckboxListTile), findsNothing);
          expect(find.byType(CircularProgressIndicator), findsOneWidget);

          hold.complete();
          await tester.pumpAndSettle();
        } finally {
          if (!hold.isCompleted) hold.complete();
        }

        expect(find.text('日文'), findsOneWidget);
        expect(find.text('中文'), findsNothing);
      },
    );

    testWidgets('column picker limits the walk to selected columns', (
      tester,
    ) async {
      useAdapter(
        stats: {
          'verified_aspects': 1,
          'total_aspects': 2,
          'columns': {
            '0': {'verified_aspects': 1, 'total_aspects': 2},
          },
        },
      );
      await pumpQaMode(tester, startWalk: false);

      await tester.tap(find.text('中文'));
      await tester.pumpAndSettle();
      await startQaWalk(tester);

      expect(find.text('日文'), findsOneWidget);
      expect(find.text('中文'), findsNothing);
      expect(find.text('日文 50%'), findsOneWidget);
    });

    testWidgets('shows the API message when the fact_edit POST fails', (
      tester,
    ) async {
      useAdapter(contributionFails: true);
      await pumpQaMode(tester);

      await tester.tap(find.byIcon(LucideIcons.pencil).first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save card'));
      await tester.pumpAndSettle();

      expect(
        find.text('Daily contribution limit reached. Try again tomorrow.'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('shows an empty message when the deck has no facts', (
      tester,
    ) async {
      useAdapter(
        factIds: const [],
        stats: {'verified_aspects': 0, 'total_aspects': 0},
      );
      await pumpQaMode(tester);

      expect(find.text('This deck has no cards to review.'), findsOneWidget);
    });

    testWidgets('shows a load error when the fact list cannot load', (
      tester,
    ) async {
      useAdapter();
      adapter.factIdsFails = true;
      await pumpQaMode(tester);

      expect(
        find.text('Could not load cards. Check your connection and try again.'),
        findsOneWidget,
      );
      expect(find.text('This deck has no cards to review.'), findsNothing);
    });

    testWidgets('shows a failure message when the fact cannot load', (
      tester,
    ) async {
      useAdapter(factIds: const ['missing']);
      await pumpQaMode(tester);

      expect(find.text('Could not load this card.'), findsOneWidget);
    });

    group('sharing with the author', () {
      const notice =
          'Your sign-offs are shared with the deck author when you leave Quality Check.';

      testWidgets('importers see that sign-offs are shared', (tester) async {
        useAdapter(stats: {'verified_aspects': 0, 'total_aspects': 4});
        await pumpQaMode(tester, startWalk: false);
        expect(find.text(notice), findsOneWidget);
      });

      testWidgets('walk complete has no send step', (tester) async {
        useAdapter(
          factIds: const [],
          stats: {'verified_aspects': 4, 'total_aspects': 4},
        );
        await pumpQaMode(tester);
        expect(find.text('Back to Deck'), findsOneWidget);
        expect(find.textContaining('author'), findsNothing);
        expect(adapter.qaReviewPosts, 0, reason: 'sent by the opener on close');
      });
    });

    group('author on a source deck', () {
      testWidgets('walks facts without the edited count', (tester) async {
        useAdapter(stats: {'verified_aspects': 1, 'total_aspects': 4});
        await pumpQaMode(tester, deck: _sourceDeck());

        expect(find.text('headword'), findsWidgets);
        expect(find.text('Edited 0'), findsNothing);
      });

      testWidgets('importers still see the edited count', (tester) async {
        useAdapter(stats: {'verified_aspects': 1, 'total_aspects': 4});
        await pumpQaMode(tester);
        expect(find.text('Edited 0'), findsOneWidget);
      });

      testWidgets('signs off and advances like an importer', (tester) async {
        useAdapter();
        await pumpQaMode(tester, deck: _sourceDeck());
        for (final box in find.byType(Checkbox).evaluate().toList()) {
          await tester.tap(find.byWidget(box.widget));
          await tester.pump();
        }
        await tester.tap(find.text('Verified'));
        await tester.pumpAndSettle();

        expect(adapter.qualityPuts, hasLength(1));
      });

      testWidgets('picker has no sharing notice', (tester) async {
        useAdapter(stats: {'verified_aspects': 3, 'total_aspects': 4});
        await pumpQaMode(tester, deck: _sourceDeck(), startWalk: false);
        expect(
          find.textContaining('shared with the deck author'),
          findsNothing,
        );
      });

      testWidgets('walk complete offers only going back', (tester) async {
        useAdapter(
          factIds: const [],
          stats: {'verified_aspects': 4, 'total_aspects': 4},
        );
        await pumpQaMode(tester, deck: _sourceDeck());
        expect(
          find.text("You're done with these columns. Thank you."),
          findsOneWidget,
        );
        expect(find.textContaining('author'), findsNothing);
      });
    });
  });

  group('deleting a fact', () {
    Future<void> confirm(WidgetTester tester, String action) async {
      await tester.tap(find.byTooltip(action));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, action));
      await tester.pumpAndSettle();
    }

    testWidgets('is not offered on the column picker', (tester) async {
      useAdapter();
      await pumpQaMode(tester, deck: _sourceDeck(), startWalk: false);
      expect(find.byTooltip('Delete card'), findsNothing);
    });

    testWidgets('authors delete the fact and move to the next one', (
      tester,
    ) async {
      useAdapter();
      await pumpQaMode(tester, deck: _sourceDeck());

      await tester.tap(find.byTooltip('Delete card'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this card?'), findsOneWidget);
      expect(
        find.textContaining('will be permanently deleted'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(AppButton, 'Delete card'));
      await tester.pumpAndSettle();

      expect(adapter.deletedFactIds, {'fact-1'});
      expect(find.text('Card deleted'), findsOneWidget);
      expect(find.text('second'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('cancel keeps the fact', (tester) async {
      useAdapter();
      await pumpQaMode(tester, deck: _sourceDeck());

      await tester.tap(find.byTooltip('Delete card'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, 'Cancel'));
      await tester.pumpAndSettle();

      expect(adapter.deletedFactIds, isEmpty);
      expect(find.text('headword'), findsOneWidget);
    });

    testWidgets('importers hide a snapshot fact from their copy', (
      tester,
    ) async {
      useAdapter();
      await pumpQaMode(tester);

      await tester.tap(find.byTooltip('Hide card'));
      await tester.pumpAndSettle();
      expect(find.text('Hide this card?'), findsOneWidget);
      expect(
        find.textContaining("won't show up in your review queue"),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(AppButton, 'Hide card'));
      await tester.pumpAndSettle();

      expect(adapter.deletedFactIds, {'fact-1'});
      expect(find.text('Card hidden'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('importers delete a fact they added themselves', (
      tester,
    ) async {
      useAdapter();
      adapter.localFactIds.add('fact-1');
      await pumpQaMode(tester);

      await confirm(tester, 'Delete card');

      expect(adapter.deletedFactIds, {'fact-1'});
      expect(find.text('Card deleted'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('shows an error when the delete fails', (tester) async {
      useAdapter();
      adapter.deleteFactError = 'Error deleting fact';
      await pumpQaMode(tester, deck: _sourceDeck());

      await confirm(tester, 'Delete card');

      expect(
        find.text('Could not delete card. Please try again.'),
        findsOneWidget,
      );
      expect(adapter.deletedFactIds, isEmpty);
      expect(find.text('headword'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
