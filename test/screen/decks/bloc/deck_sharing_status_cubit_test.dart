import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/decks/bloc/deck_sharing_status_cubit.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Deck _source({required String id, int publishedVersion = 2}) {
  return Deck.fromJson({
    'id': id,
    'name': 'S',
    'published_version': publishedVersion,
    'stats': <String, dynamic>{},
    'rate': 10,
    'fields': ['a'],
    'owner': {'username': 'u', 'email': 'u@t.com'},
  });
}

Deck _import({required String id}) {
  return Deck.fromJson({
    'id': id,
    'name': 'I',
    'source_deck_id': 'src',
    'stats': <String, dynamic>{},
    'rate': 10,
    'fields': ['a'],
    'owner': {'username': 'u', 'email': 'u@t.com'},
  });
}

class _SharingStatusAdapter implements HttpClientAdapter {
  _SharingStatusAdapter({
    this.unpublished = false,
    this.hasUpdates = false,
    this.openContributions = false,
    this.failPublish = false,
    this.failUpdates = false,
    this.failContributions = false,
    this.unseenByDeck = const {},
    this.failMine = false,
    this.openTypes,
  });

  /// Types of the open inbox rows, newest first; overrides [openContributions].
  final List<String>? openTypes;

  final bool unpublished;
  final bool hasUpdates;
  final bool openContributions;
  final bool failPublish;
  final bool failUpdates;
  final bool failContributions;

  /// `unseen_by_deck` for `GET /api/contributions/mine`.
  final Map<String, int> unseenByDeck;
  final bool failMine;
  int mineRequestCount = 0;

  int contributionRequestCount = 0;
  int publishPreviewRequestCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    if (path.contains('publish-preview')) {
      publishPreviewRequestCount++;
      if (failPublish) return _error('preview failed');
      return _ok({
        'has_unpublished_changes': unpublished,
        'published_version': 1,
      });
    }
    if (path.contains('/updates')) {
      if (failUpdates) return _error('updates failed');
      return _ok({'source_version': 1, 'latest_version': hasUpdates ? 2 : 1});
    }
    if (path.endsWith('/contributions/mine')) {
      mineRequestCount++;
      if (failMine) return _error('mine failed', 500);
      return _ok({'unseen_by_deck': unseenByDeck});
    }
    if (path.contains('/contributions')) {
      contributionRequestCount++;
      if (failContributions) return _error('contributions failed');
      final types = openTypes;
      if (types != null) {
        final type = options.queryParameters['type'];
        final limit = options.queryParameters['limit'] as int;
        return _ok({
          'contributions': [
            for (final (i, t) in types.indexed)
              if (type == null || t == type)
                {'contribution_id': 'c$i', 'type': t, 'status': 'open'},
          ].take(limit).toList(),
        });
      }
      return _ok({
        'contributions': openContributions
            ? [
                {
                  'contribution_id': 'c1',
                  'type': 'fact_edit',
                  'status': 'open',
                  'reporter': 'bob',
                },
              ]
            : <Map<String, dynamic>>[],
      });
    }
    return _error('not found', 404);
  }

  ResponseBody _ok(Map<String, dynamic> data) => ResponseBody.fromString(
    jsonEncode({'code': 0, 'msg': 'ok', 'data': data}),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  ResponseBody _error(String msg, [int status = 400]) =>
      ResponseBody.fromString(
        jsonEncode({'code': -1, 'msg': msg}),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ApiService.clearToken();
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
  });

  group('DeckSharingStatusCubit', () {
    test('markDirty and clear update flashing set', () {
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);

      expect(cubit.state.shouldFlash('d1'), isFalse);
      cubit.markDirty('d1');
      expect(cubit.state.shouldFlash('d1'), isTrue);
      cubit.clear('d1');
      expect(cubit.state.shouldFlash('d1'), isFalse);
    });

    test('markOpenContributions and clearOpenContributions', () {
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      cubit.markOpenContributions('');
      expect(cubit.state.openContributionDeckIds, isEmpty);
      cubit.markOpenContributions('d1');
      expect(cubit.state.hasOpenContributions('d1'), isTrue);
      cubit.clearOpenContributions('d1');
      expect(cubit.state.hasOpenContributions('d1'), isFalse);
      cubit.clearOpenContributions('');
      expect(cubit.state.openContributionDeckIds, isEmpty);
    });

    for (final (name, types, open) in [
      ('a shared suggestion', ['shared_suggestion'], true),
      ('a contribution', ['edit_fact'], true),
      ('nothing', <String>[], false),
    ]) {
      test('refresh badges the inbox with one check: $name', () async {
        final adapter = _SharingStatusAdapter(openTypes: types);
        networkDioClient.dio.httpClientAdapter = adapter;
        final cubit = DeckSharingStatusCubit(isOnline: () async => true);
        addTearDown(cubit.close);
        cubit.setDecks([_source(id: 'src1')]);

        await cubit.refresh();

        expect(cubit.state.hasOpenContributions('src1'), open);
        expect(adapter.contributionRequestCount, 1);

        // A failed poll keeps the badge as it was.
        networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
          failContributions: true,
        );
        await cubit.refresh();
        expect(cubit.state.hasOpenContributions('src1'), open);
      });
    }

    test('refresh badges a never-published deck with something open', () async {
      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        openTypes: ['shared_suggestion'],
      );
      final cubit = DeckSharingStatusCubit(isOnline: () async => true);
      addTearDown(cubit.close);
      cubit.setDecks([_source(id: 'draft', publishedVersion: 0)]);

      await cubit.refresh();

      expect(cubit.state.hasOpenContributions('draft'), isTrue);
    });

    test('markDirty ignores empty id', () {
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      cubit.markDirty('');
      expect(cubit.state.flashingDeckIds, isEmpty);
    });

    test('refresh with empty decks clears prior flashes', () async {
      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        openContributions: true,
      );
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      cubit.setDecks([_source(id: 'stale')]);
      await cubit.refresh();
      expect(cubit.state.hasOpenContributions('stale'), isTrue);
      cubit.markDirty('stale');

      cubit.setDecks(const []);
      await cubit.refresh();
      expect(cubit.state.flashingDeckIds, isEmpty);
      expect(cubit.state.openContributionDeckIds, isEmpty);
    });

    final importedDeck = Deck.fromJson({
      'id': 'imp1',
      'name': 'I',
      'source_deck_id': 'src',
      'stats': <String, dynamic>{},
      'owner': 'u',
    });

    test('offline: hides badges without requesting', () async {
      var checks = 0;
      final cubit = DeckSharingStatusCubit(
        isOnline: () async {
          checks++;
          return false;
        },
      );
      addTearDown(cubit.close);
      cubit.markDirty('imp1');
      cubit.markOpenContributions('imp1');
      cubit.setDecks([importedDeck]);

      await cubit.refresh();

      expect(checks, 1);
      expect(cubit.state.flashingDeckIds, isEmpty);
      expect(cubit.state.openContributionDeckIds, isEmpty);
    });

    test('a refresh during a check replaces its outdated answer', () async {
      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        unpublished: true,
      );
      final online = [Completer<bool>(), Completer<bool>()];
      var checks = 0;
      final cubit = DeckSharingStatusCubit(
        isOnline: () => online[checks++].future,
      );
      addTearDown(cubit.close);
      final emitted = <bool>[];
      final sub = cubit.stream.listen((s) => emitted.add(s.shouldFlash('a')));
      addTearDown(sub.cancel);
      cubit.setDecks([_source(id: 'a')]);

      final running = cubit.refresh();
      // Published meanwhile, and the reloaded list has another deck.
      cubit.setDecks([_source(id: 'a'), _source(id: 'b')]);
      await cubit.refresh();
      expect(checks, 1);
      online[0].complete(true);
      await pumpEventQueue();
      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        openContributions: true,
      );
      online[1].complete(true);
      await running;
      await pumpEventQueue();

      expect(checks, 2);
      expect(emitted, [false]);
      expect(cubit.state.hasOpenContributions('b'), isTrue);
    });

    test('no repeat check once the list is left', () async {
      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter();
      final online = Completer<bool>();
      var checks = 0;
      final cubit = DeckSharingStatusCubit(
        isOnline: () {
          checks++;
          return online.future;
        },
      );
      addTearDown(cubit.close);
      cubit.setDecks([_source(id: 'a')]);
      cubit.startWatching(checkNow: true);
      final running = cubit.refresh();

      cubit.stopWatching();
      online.complete(true);
      await running;
      await pumpEventQueue();

      expect(checks, 1);
    });

    testWidgets('looks for a network again soon after an offline check', (
      tester,
    ) async {
      var checks = 0;
      final cubit = DeckSharingStatusCubit(
        isOnline: () async {
          checks++;
          return false;
        },
      );
      cubit.setDecks([importedDeck]);
      cubit.startWatching(checkNow: true);
      await tester.pump();
      expect(checks, 1);
      await tester.pump(const Duration(seconds: 10));
      expect(checks, 2);

      cubit.stopWatching();
      await tester.pump(const Duration(minutes: 10));
      expect(checks, 2);
      await cubit.close();
    });

    test('unknown connectivity keeps the previous badges', () async {
      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        failUpdates: true,
      );
      final cubit = DeckSharingStatusCubit(
        isOnline: () => Future.error(StateError('no plugin')),
      );
      addTearDown(cubit.close);
      cubit.markDirty('imp1');
      cubit.setDecks([importedDeck]);

      await cubit.refresh();

      expect(cubit.state.shouldFlash('imp1'), isTrue);
    });

    test('startWatching and stopWatching do not throw', () {
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      cubit.setDecks(const []);
      cubit.startWatching(checkNow: true);
      cubit.stopWatching();
    });

    test('setDecks stores list for later refresh', () {
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      final decks = [_source(id: 'src1')];
      cubit.setDecks(decks);
      expect(decks.single.isPublishedSource, isTrue);
    });

    test('refresh marks unpublished source and open contributions', () async {
      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        unpublished: true,
        openContributions: true,
      );
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      cubit.setDecks([_source(id: 'src1')]);

      await cubit.refresh();

      expect(cubit.state.shouldFlash('src1'), isTrue);
      expect(cubit.state.hasOpenContributions('src1'), isTrue);
    });

    test('refresh marks import updates without contribution badge', () async {
      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        hasUpdates: true,
        openContributions: true,
      );
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      cubit.setDecks([_import(id: 'imp1')]);

      await cubit.refresh();

      expect(cubit.state.shouldFlash('imp1'), isTrue);
      expect(cubit.state.hasOpenContributions('imp1'), isFalse);
    });

    test('refresh marks imports with unseen author feedback', () async {
      final adapter = _SharingStatusAdapter(unseenByDeck: {'src': 2});
      networkDioClient.dio.httpClientAdapter = adapter;
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      final other = Deck.fromJson({
        ..._import(id: 'imp2').toJson(),
        'source_deck_id': 'src-other',
      });
      cubit.setDecks([_import(id: 'imp1'), other]);

      await cubit.refresh();

      expect(cubit.state.hasContributionFeedback('imp1'), isTrue);
      expect(cubit.state.hasContributionFeedback('imp2'), isFalse);
      expect(adapter.mineRequestCount, 1, reason: 'one request for all decks');

      cubit.clearContributionFeedback('imp1');
      expect(cubit.state.hasContributionFeedback('imp1'), isFalse);
      cubit.clearContributionFeedback('');
    });

    test('clearing one import clears others of the same source', () async {
      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        unseenByDeck: {'src': 1, 'src-other': 1},
      );
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      final other = Deck.fromJson({
        ..._import(id: 'imp3').toJson(),
        'source_deck_id': 'src-other',
      });
      cubit.setDecks([_import(id: 'imp1'), _import(id: 'imp2'), other]);
      await cubit.refresh();
      expect(cubit.state.contributionFeedbackDeckIds, {'imp1', 'imp2', 'imp3'});

      cubit.clearContributionFeedback('imp1');
      expect(cubit.state.contributionFeedbackDeckIds, {'imp3'});

      cubit.clearContributionFeedback('unknown');
      expect(cubit.state.contributionFeedbackDeckIds, {'imp3'});
    });

    test('feedback keeps its badges when the request fails', () async {
      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        unseenByDeck: {'src': 1},
      );
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      cubit.setDecks([_import(id: 'imp1')]);
      await cubit.refresh();

      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        failMine: true,
      );
      await cubit.refresh();
      expect(cubit.state.hasContributionFeedback('imp1'), isTrue);
    });

    test('no imports, no feedback request', () async {
      final adapter = _SharingStatusAdapter();
      networkDioClient.dio.httpClientAdapter = adapter;
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      cubit.setDecks([_source(id: 'src1')]);
      await cubit.refresh();
      expect(adapter.mineRequestCount, 0);
    });

    test('refresh keeps prior flags when poll requests fail', () async {
      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        unpublished: true,
        hasUpdates: true,
        openContributions: true,
      );
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      cubit.setDecks([_source(id: 'src1'), _import(id: 'imp1')]);
      await cubit.refresh();
      expect(cubit.state.shouldFlash('src1'), isTrue);
      expect(cubit.state.shouldFlash('imp1'), isTrue);
      expect(cubit.state.hasOpenContributions('src1'), isTrue);

      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        failPublish: true,
        failUpdates: true,
        failContributions: true,
      );
      await cubit.refresh();

      expect(cubit.state.shouldFlash('src1'), isTrue);
      expect(cubit.state.shouldFlash('imp1'), isTrue);
      expect(cubit.state.hasOpenContributions('src1'), isTrue);
    });

    test('refresh clears contribution badge when inbox is empty', () async {
      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        openContributions: true,
      );
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      cubit.setDecks([_source(id: 'src1')]);
      await cubit.refresh();
      expect(cubit.state.hasOpenContributions('src1'), isTrue);

      networkDioClient.dio.httpClientAdapter = _SharingStatusAdapter(
        openContributions: false,
      );
      await cubit.refresh();

      expect(cubit.state.hasOpenContributions('src1'), isFalse);
      expect(cubit.state.shouldFlash('src1'), isFalse);
    });

    test('refresh checks only the inbox of a local draft', () async {
      final adapter = _SharingStatusAdapter(openContributions: true);
      networkDioClient.dio.httpClientAdapter = adapter;
      final cubit = DeckSharingStatusCubit();
      addTearDown(cubit.close);
      cubit.setDecks([_source(id: 'draft1', publishedVersion: 0)]);

      await cubit.refresh();

      expect(adapter.contributionRequestCount, 1);
      expect(adapter.publishPreviewRequestCount, 0);
      expect(cubit.state.hasOpenContributions('draft1'), isTrue);
      expect(cubit.state.shouldFlash('draft1'), isFalse);
    });
  });
}
