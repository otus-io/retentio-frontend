import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/interceptors/header_interceptor.dart';
import 'package:retentio/core/network/interceptors/response_normalize_interceptor.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers 401 once [release] completes.
class _LateUnauthorizedAdapter implements HttpClientAdapter {
  final sent = Completer<void>();
  final release = Completer<void>();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    sent.complete();
    await release.future;
    return ResponseBody.fromString('{}', 401);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _LateUnauthorizedAdapter adapter;
  late Dio dio;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ApiService.init();
    adapter = _LateUnauthorizedAdapter();
    dio = Dio(BaseOptions(baseUrl: 'http://localhost'))
      ..httpClientAdapter = adapter
      ..interceptors.addAll([
        HeaderInterceptor(),
        ResponseNormalizeInterceptor(),
      ]);
  });

  tearDown(ApiService.clearToken);

  /// Sends a request, runs [meanwhile], then lets the 401 arrive.
  Future<void> rejectLate(Future<void> Function() meanwhile) async {
    final rejected = expectLater(
      dio.get<dynamic>('/api/decks'),
      throwsA(isA<DioException>()),
    );
    await adapter.sent.future;
    await meanwhile();
    adapter.release.complete();
    await rejected;
    await pumpEventQueue();
  }

  test('a 401 for the current login ends the session', () async {
    await ApiService.setToken('current');
    await rejectLate(() async {});
    expect(ApiService.authorization, '');
  });

  test('a late 401 for an old login keeps the newer one', () async {
    await ApiService.setToken('old');
    await rejectLate(() => ApiService.setToken('new'));

    expect(ApiService.authorization, 'new');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('token'), 'new');
  });
}
