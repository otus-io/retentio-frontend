import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/models/shared_suggestion.dart';
import 'package:retentio/services/apis/shared_suggestion_service.dart';

import '../../helpers/path_provider_mock.dart';

class _Call {
  _Call(this.method, this.path, this.query, this.body);
  final String method;
  final String path;
  final Map<String, dynamic> query;
  final Object? body;
}

class _Adapter implements HttpClientAdapter {
  final calls = <_Call>[];
  Map<String, dynamic> data = {};
  bool fail = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(
      _Call(
        options.method,
        options.uri.path,
        options.uri.queryParameters,
        options.data,
      ),
    );
    return ResponseBody.fromString(
      jsonEncode(
        fail
            ? {'code': -1, 'msg': 'nope'}
            : {'code': 0, 'msg': 'ok', 'data': data},
      ),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Adapter adapter;
  const base = '/api/decks/d1/contributions/shared-d1/shared-suggestions';
  final service = SharedSuggestionService.of;

  setUp(() {
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
    adapter = _Adapter();
    networkDioClient.dio.httpClientAdapter = adapter;
  });

  tearDown(() {
    networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter();
  });

  test('names the deck item and the recording path', () {
    expect(SharedSuggestionService.itemId('d1'), 'shared-d1');
    const item = SharedSuggestion(
      factId: 'f1',
      label: 'Word 1',
      aspect: 'audio',
      kind: 'add',
    );
    expect(
      SharedSuggestionService.audioPath('d1', item, 'after'),
      '/api/decks/d1/contributions/shared-d1/shared-suggestions/audio'
      '?fact_id=f1&label=Word+1&aspect=audio&side=after',
    );
    expect(
      SharedSuggestionService.audioPath('d1', item, 'before', rev: '9'),
      endsWith('side=before&rev=9'),
    );
  });

  test(
    'clips with the same path but another query get their own file',
    () async {
      PathProviderMock.setup();
      addTearDown(PathProviderMock.teardown);
      String u(String fact, String side) =>
          '/api/decks/d1/contributions/shared-d1/shared-suggestions/audio'
          '?fact_id=$fact&label=Word&aspect=audio&side=$side&rev=1';
      final a = await SharedSuggestionService.clipCachePath(u('f1', 'before'));
      final b = await SharedSuggestionService.clipCachePath(u('f1', 'after'));
      final c = await SharedSuggestionService.clipCachePath(u('f2', 'before'));
      expect({a, b, c}, hasLength(3));
      expect(await SharedSuggestionService.clipCachePath(u('f1', 'before')), a);
      expect(a, endsWith('.mp3'));
    },
  );

  test('a clip is downloaded to a file named after its query', () async {
    PathProviderMock.setup();
    addTearDown(PathProviderMock.teardown);
    final targets = <String>[];
    const url =
        '/api/decks/d1/contributions/shared-d1/shared-suggestions/audio'
        '?fact_id=f1&label=Word&aspect=audio&side=after&rev=1';
    final path = await SharedSuggestionService.cacheClip(
      url,
      download: (u, to) async {
        targets.add(to);
        return null;
      },
    );
    expect(
      path,
      isNull,
      reason: 'a download that yields nothing is unplayable',
    );
    expect(targets.single, await SharedSuggestionService.clipCachePath(url));
    expect(targets.single, isNot(endsWith('/audio.mp3')));
  });

  test('reads and sets the suggestions switch', () async {
    adapter.data = {'suggestions': false};
    expect(await service.getEnabled('d1'), isFalse);
    expect(adapter.calls.last.path, '/api/decks/d1/shared-fields');

    adapter.data = {'suggestions': true};
    expect(await service.setEnabled('d1', true), isTrue);
    expect(adapter.calls.last.method, 'PUT');
    expect(adapter.calls.last.body, {'suggestions': true});

    adapter.data = {};
    expect(await service.getEnabled('d1'), isTrue, reason: 'on by default');
  });

  test('lists a page, with a cursor for the next', () async {
    adapter.data = {
      'summary': {'open': 1},
      'items': [
        {'fact_id': 'f1', 'label': 'Word', 'aspect': 'audio', 'kind': 'add'},
      ],
    };
    final page = await service.list('d1');
    expect(page.items.single.factId, 'f1');
    expect(adapter.calls.last.path, base);
    expect(adapter.calls.last.query, isEmpty);

    await service.list('d1', cursor: 'f1:Word:audio');
    expect(adapter.calls.last.query, {'cursor': 'f1:Word:audio'});
  });

  test('accepts and dismisses by scope', () async {
    adapter.data = {
      'accepted': [{}],
      'refreshed': [],
      'withdrawn': [],
      'failed': [],
    };
    final result = await service.accept('d1', {'scope': 'all'});
    expect(result.accepted, 1);
    expect(adapter.calls.last.path, '$base/accept');
    expect(adapter.calls.last.body, {'scope': 'all'});

    adapter.data = {'dismissed': 3};
    expect(await service.dismiss('d1', {'scope': 'all'}), 3);
    expect(adapter.calls.last.path, '$base/dismiss');

    adapter.data = {};
    expect(await service.dismiss('d1', {'scope': 'all'}), 0);
  });

  test('a failed answer throws its message', () async {
    adapter.fail = true;
    await expectLater(
      service.list('d1'),
      throwsA(predicate((e) => e.toString().contains('nope'))),
    );
    adapter.data = {};
    networkDioClient.dio.httpClientAdapter = _NoBody();
    await expectLater(service.getEnabled('d1'), throwsException);
  });
}

/// Answers a body that is not a JSON object, so the client has no response.
class _NoBody implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode({'code': 0, 'msg': 'ok', 'data': 'x'}),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}
