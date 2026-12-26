import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/deck/card_widgets/card_audio.dart';
import 'package:retentio/screen/deck/providers/audio_player.dart';
import 'package:retentio/widgets/app_icon_button.dart';

class _CountingAudioPlayer extends AudioPlayerNotifier {
  static var builds = 0;

  @override
  AudioPlayerState build() {
    builds++;
    return AudioPlayerState();
  }
}

class _FailedAudioPlayer extends AudioPlayerNotifier {
  @override
  AudioPlayerState build() => AudioPlayerState(loadFailed: true);
}

Future<void> _pump(
  WidgetTester tester, {
  required bool compact,
  required bool static,
}) async {
  final audio = CardAudio(
    audioUrl: 'https://example.com/a.mp3',
    color: Colors.red,
    compact: compact,
    useExternalScope: true,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        audioUrlProvider.overrideWithValue('https://example.com/a.mp3'),
        audioPlayerProvider.overrideWith(_CountingAudioPlayer.new),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: static ? StaticCardAudioScope(child: audio) : audio,
        ),
      ),
    ),
  );
}

void main() {
  setUp(() => _CountingAudioPlayer.builds = 0);

  group('CardAudio under StaticCardAudioScope', () {
    testWidgets('live control starts a player and shows it loading', (
      tester,
    ) async {
      await _pump(tester, compact: true, static: false);

      expect(_CountingAudioPlayer.builds, 1);
      final button = tester.widget<IconButton>(find.byType(IconButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('compact control is ready-looking and starts no player', (
      tester,
    ) async {
      await _pump(tester, compact: true, static: true);

      expect(_CountingAudioPlayer.builds, 0);
      final button = tester.widget<IconButton>(find.byType(IconButton));
      expect(button.color, Colors.red);
      expect(button.onPressed, isNotNull);
      button.onPressed!();
      expect(find.byIcon(LucideIcons.volume2), findsOneWidget);
    });

    testWidgets('full control shows only the play icon and starts no player', (
      tester,
    ) async {
      await _pump(tester, compact: false, static: true);

      expect(_CountingAudioPlayer.builds, 0);
      final button = tester.widget<AppIconButton>(find.byType(AppIconButton));
      expect(button.color, Colors.red);
      expect(button.onPressed, isNotNull);
      button.onPressed!();
      expect(find.byIcon(LucideIcons.volume2), findsOneWidget);
      expect(find.byType(Slider), findsNothing);
    });
  });

  testWidgets('compact load-failure icon follows the alignment', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioUrlProvider.overrideWithValue('https://example.com/a.mp3'),
          audioPlayerProvider.overrideWith(_FailedAudioPlayer.new),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: CardAudio(
              audioUrl: 'https://example.com/a.mp3',
              compact: true,
              alignment: Alignment.centerLeft,
              useExternalScope: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.byIcon(LucideIcons.volumeX)).dx,
      tester.getTopLeft(find.byType(CardAudio)).dx,
    );
  });
}
