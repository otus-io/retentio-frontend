import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/features/offline_learning/data/offline_deck_catalog.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/features/offline_learning/domain/repositories/offline_learning_store.dart';
import 'package:retentio/features/offline_learning/offline_learning_session.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';

import '../../../helpers/test_wrapper.dart';

class _DeckApi extends Interceptor {
  _DeckApi({required this.deleteOk});

  final bool deleteOk;
  final requested = <String>[];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    requested.add(options.uri.path);
    if (options.method == 'DELETE' && !deleteOk) {
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {'code': 1, 'msg': 'published decks cannot be deleted'},
        ),
      );
      return;
    }
    handler.resolve(
      Response(
        requestOptions: options,
        statusCode: 200,
        data: {
          'code': 0,
          'msg': 'ok',
          'data': {'decks': <Object>[]},
        },
      ),
    );
  }
}

class _Unreachable extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) =>
      handler.reject(DioException(requestOptions: options));
}

class _TimesOut extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) =>
      handler.reject(
        DioException.connectionTimeout(
          timeout: const Duration(seconds: 8),
          requestOptions: options,
        ),
      );
}

class _UnusedStore implements OfflineLearningStore {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A store with nothing downloaded yet.
class _EmptyStore extends _UnusedStore {
  @override
  Future<List<OfflineDeck>> getDecks() async => [];
}

class _ListCatalog extends _FakeCatalog {
  @override
  Future<List<Deck>> decks(Future<List<Deck>> Function() fetchRemote) async => [
    _deck,
  ];
}

/// Logs the upload queue being read.
class _LogStore extends _EmptyStore {
  _LogStore(this.log);

  final List<String> log;

  @override
  Future<List<StudySyncOperation>> getOperations() async {
    log.add('upload');
    return [];
  }
}

class _LogCatalog extends _ListCatalog {
  _LogCatalog(this.log);

  final List<String> log;

  @override
  Future<List<Deck>> decks(Future<List<Deck>> Function() fetchRemote) {
    log.add('list');
    return super.decks(fetchRemote);
  }
}

class _FakeCatalog implements OfflineDeckCatalog {
  final removed = <String>[];
  bool fail = false;
  Object? fetchError;

  @override
  Future<List<Deck>> decks(Future<List<Deck>> Function() fetchRemote) async {
    try {
      return await fetchRemote();
    } catch (e) {
      fetchError = e;
      rethrow;
    }
  }

  @override
  Future<Set<String>> readyDeckIds() async => {'d1'};

  @override
  Future<void> remove(String deckId) async {
    if (fail) throw StateError('disk');
    removed.add(deckId);
  }
}

const _deck = Deck(
  id: 'd1',
  name: 'N5',
  rate: 0,
  fields: [],
  minInterval: 0,
  defInterval: 0,
  maxInterval: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(setupTestEnvironment);

  tearDown(() {
    networkDioClient.dio.interceptors.clear();
    tearDownTestEnvironment();
  });

  Future<_FakeCatalog> delete({required bool ok, bool fail = false}) async {
    networkDioClient.dio.interceptors.add(_DeckApi(deleteOk: ok));
    final catalog = _FakeCatalog()..fail = fail;
    final cubit = DeckListCubit(offlineCatalog: catalog);
    await cubit.deleteDeck(_deck);
    await cubit.close();
    return catalog;
  }

  test('deleting a deck drops its offline copy', () async {
    expect((await delete(ok: true)).removed, ['d1']);
  });

  test('a rejected delete keeps the offline copy', () async {
    expect((await delete(ok: false)).removed, isEmpty);
  });

  test('offline cleanup errors do not fail the delete', () async {
    expect((await delete(ok: true, fail: true)).removed, isEmpty);
  });

  test('refresh carries the offline-ready deck ids', () async {
    networkDioClient.dio.interceptors.add(_DeckApi(deleteOk: true));
    final cubit = DeckListCubit(offlineCatalog: _FakeCatalog());
    await cubit.onRefresh();
    await cubit.close();

    expect(cubit.state.offlineReadyDeckIds, {'d1'});
    expect(cubit.state.copyWith(isLoading: true).offlineReadyDeckIds, {'d1'});
  });

  test('a failed deck request reaches the offline catalog', () async {
    networkDioClient.dio.interceptors.add(_Unreachable());
    final catalog = _FakeCatalog();
    final cubit = DeckListCubit(offlineCatalog: catalog);
    await cubit.onRefresh();
    await cubit.close();

    expect(catalog.fetchError, isA<DioException>());
  });

  test(
    'a connection timeout shows as a network error, not exception text',
    () async {
      networkDioClient.dio.interceptors.add(_TimesOut());
      final cubit = DeckListCubit(offlineCatalog: _FakeCatalog());
      await cubit.onRefresh();
      await cubit.close();

      expect(cubit.state.error, 'Connect timeout');
      expect(ApiErrorMessages.isNetworkError(cubit.state.error), isTrue);
    },
  );

  OfflineLearningSessions sessions({
    Future<String?> Function()? readUsername,
    OfflineLearningStore? store,
  }) => OfflineLearningSessions(
    readUsername: readUsername ?? () async => 'user',
    openStore: (_) async => store ?? _UnusedStore(),
    documentsDir: () async => Directory.systemTemp.path,
    isOnline: () async => true,
  );

  test('loads the account downloader apart from the list', () async {
    networkDioClient.dio.interceptors.add(_DeckApi(deleteOk: true));
    final cubit = DeckListCubit(
      offlineCatalog: _FakeCatalog(),
      sessions: sessions(),
    );

    final loaded = await cubit.stream.firstWhere((s) => s.downloader != null);
    await cubit.close();

    expect(loaded.downloader, isNotNull);
    expect(loaded.copyWith(isLoading: true).downloader, isNotNull);
  });

  test(
    'has no downloader without an account or when the session fails',
    () async {
      networkDioClient.dio.interceptors.add(_DeckApi(deleteOk: true));
      for (final read in <Future<String?> Function()>[
        () async => null,
        () async => throw StateError('locked'),
      ]) {
        final cubit = DeckListCubit(
          offlineCatalog: _FakeCatalog(),
          sessions: sessions(readUsername: read),
        );
        await cubit.onRefresh();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await cubit.close();

        expect(cubit.state.downloader, isNull);
        expect(cubit.state.offlineReadyDeckIds, {'d1'});
      }
    },
  );

  test('a session that opens after the cubit closed is ignored', () async {
    final gate = Completer<String?>();
    final cubit = DeckListCubit(
      offlineCatalog: _FakeCatalog(),
      sessions: sessions(readUsername: () => gate.future),
    );
    await cubit.close();

    gate.complete('user');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(cubit.state.downloader, isNull);
  });

  test('resumes the downloads of decks that are not downloaded', () async {
    final api = _DeckApi(deleteOk: true);
    networkDioClient.dio.interceptors.add(api);
    final cubit = DeckListCubit(
      offlineCatalog: _ListCatalog(),
      sessions: sessions(store: _EmptyStore()),
    );

    for (var i = 0; i < 100 && !api.requested.contains('/api/decks/d1'); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await cubit.close();

    expect(api.requested, contains('/api/decks/d1'));
  });

  test('uploads queued reviews before reloading after study', () async {
    networkDioClient.dio.interceptors.add(_DeckApi(deleteOk: true));
    final log = <String>[];
    final cubit = DeckListCubit(
      offlineCatalog: _LogCatalog(log),
      sessions: sessions(store: _LogStore(log)),
    );
    await pumpEventQueue();
    log.clear();

    await cubit.refreshAfterStudy();
    await cubit.close();

    expect(log.first, 'upload');
    expect(log.last, 'list');
  });

  for (final closed in [false, true]) {
    testWidgets('a slow upload reloads again when it ends, closed: $closed', (
      tester,
    ) async {
      final log = <String>[];
      final gate = Completer<String?>();
      final cubit = DeckListCubit(
        offlineCatalog: _LogCatalog(log),
        sessions: sessions(readUsername: () => gate.future),
      );
      await tester.pump();
      log.clear();

      unawaited(cubit.refreshAfterStudy());
      await tester.pump(const Duration(seconds: 4));
      expect(log, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      expect(log, ['list']);

      if (closed) await cubit.close();
      gate.complete(null);
      await tester.pump();
      expect(log, closed ? ['list'] : ['list', 'list']);
      if (!closed) await cubit.close();
    });
  }

  test('a failed upload still reloads after study', () async {
    final log = <String>[];
    final cubit = DeckListCubit(
      offlineCatalog: _LogCatalog(log),
      sessions: sessions(readUsername: () async => throw StateError('locked')),
    );
    await pumpEventQueue();
    log.clear();

    await cubit.refreshAfterStudy();
    await cubit.close();

    expect(log, ['list']);
  });

  test('does not reload after study once closed', () async {
    final log = <String>[];
    final cubit = DeckListCubit(
      offlineCatalog: _LogCatalog(log),
      sessions: sessions(readUsername: () async => null),
    );
    await pumpEventQueue();
    log.clear();

    final refresh = cubit.refreshAfterStudy();
    await cubit.close();
    await refresh;

    expect(log, isEmpty);
  });

  test('reloads on a new day only', () async {
    final log = <String>[];
    var now = DateTime(2026, 12, 26, 23, 50);
    final cubit = DeckListCubit(
      offlineCatalog: _LogCatalog(log),
      sessions: sessions(readUsername: () async => null),
      now: () => now,
    );
    await pumpEventQueue();
    log.clear();

    await cubit.refreshOnNewDay();
    expect(log, isEmpty);

    now = DateTime(2026, 12, 27, 0, 5);
    await cubit.refreshOnNewDay();
    await cubit.refreshOnNewDay();
    expect(log, ['list']);
    await cubit.close();
  });

  test('resumes nothing without a downloader', () async {
    final api = _DeckApi(deleteOk: true);
    networkDioClient.dio.interceptors.add(api);
    final cubit = DeckListCubit(
      offlineCatalog: _ListCatalog(),
      sessions: sessions(readUsername: () async => null),
    );
    await cubit.onRefresh();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await cubit.close();

    expect(cubit.state.decks, hasLength(1));
    expect(api.requested.where((p) => p.startsWith('/api/decks/d1')), isEmpty);
  });
}
