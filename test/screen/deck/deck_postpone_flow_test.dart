import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/features/offline_learning/offline_learning_session.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/deck/deck_view_screen.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_study_card_stage.dart';
import 'package:retentio/screen/deck/deck_widgets/postpone_prompt.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/card_test_samples.dart';
import '../../helpers/test_wrapper.dart';

/// A server whose deck asks for a postpone until one is sent.
class _Server implements HttpClientAdapter {
  final List<dynamic> postponed = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final latest = now - 10 * Duration.secondsPerDay;
    Object? data;
    var meta = <String, dynamic>{'msg': 'ok'};
    if (options.path.endsWith('/card')) {
      data = sampleCardDetail().toJson();
      meta = {
        ...meta,
        'latest_review': postponed.isEmpty ? latest : now,
        if (postponed.isEmpty) 'postpone_suggested': true,
      };
    } else if (options.path.endsWith('/postpone')) {
      if (options.method == 'POST') {
        postponed.add(options.data);
        data = {'steps': 1};
      } else {
        data = {
          'latest_review': 1765360800,
          'step_hours': 12,
          'break_steps': 1,
          'max_steps': 1,
          'options': [
            {'due_reviews': 80, 'due_new': 0, 'oldest_due_days': 9},
            {'due_reviews': 12, 'due_new': 0, 'oldest_due_days': 1},
          ],
        };
      }
    }
    return ResponseBody.fromString(
      jsonEncode({'data': data, 'meta': meta}),
      data == null ? 404 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('postpone_flow');
    Hive.init(dir.path);
    FlutterSecureStorage.setMockInitialValues({});
  });

  // Closing Hive would wait for a write left in the widget test's fake clock.
  tearDown(() => dir.deleteSync(recursive: true));

  testWidgets('skips time from the real study screen to the server', (
    tester,
  ) async {
    await setupTestEnvironment();
    addTearDown(tearDownTestEnvironment);
    SharedPreferences.setMockInitialValues({'username': 'alice'});
    // Without the offline store there is no prompt.
    await tester.runAsync(OfflineLearningSessions.instance.current);
    const network = EventChannel(
      'dev.fluttercommunity.plus/connectivity_status',
    );
    tester.binding.defaultBinaryMessenger.setMockStreamHandler(
      network,
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockStreamHandler(
        network,
        null,
      ),
    );
    final server = _Server();
    networkDioClient.dio.httpClientAdapter = server;
    Future<void> until(Finder finder) async {
      for (var i = 0; i < 50 && finder.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(finder, findsOneWidget);
    }

    await tester.pumpWidget(
      buildTestableWidget(DeckViewScreen(deck: sampleDeck())),
    );
    await until(find.byType(PostponePrompt));
    expect(find.text('80'), findsOneWidget);

    await tester.tap(
      find.textContaining(RegExp(r'^(Review \d+ cards?|Move all to later)$')),
    );
    await until(find.byType(DeckStudyCardStage));
    expect(server.postponed, [
      {'steps': 1, 'latest_review': 1765360800},
    ]);
  });

  test('the postpone errors are translated', () {
    final texts = {
      for (final code in ['en', 'zh', 'ja'])
        for (final loc in [lookupAppLocalizations(Locale(code))]) ...[
          ApiErrorMessages.resolve('postpone_failed', loc),
          loc.offlineCardsOutdated,
        ],
    };
    expect(texts, hasLength(6));
  });
}
