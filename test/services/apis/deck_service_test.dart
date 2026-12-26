import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/services/apis/deck_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineAdapter implements HttpClientAdapter {
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Failed host lookup',
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NetworkDioClient.instance.configure(baseUrl: 'https://example.test');
    NetworkDioClient.instance.dio.httpClientAdapter = _OfflineAdapter();
  });

  test(
    'getDeckDetail reports a failed request as the connection error',
    () async {
      await expectLater(
        DeckService.of.getDeckDetail('deck-1'),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.connectionError,
          ),
        ),
      );
    },
  );

  test('deck requests send the device UTC offset', () async {
    final adapter = _OfflineAdapter();
    NetworkDioClient.instance.dio.httpClientAdapter = adapter;
    final offset = DateTime.now().timeZoneOffset.inMinutes;

    await expectLater(
      DeckService.of.getDecks(throwOnError: true),
      throwsA(isA<DioException>()),
    );
    expect(adapter.lastRequest?.path, '/api/decks');
    expect(adapter.lastRequest?.queryParameters['utc_offset'], offset);

    await expectLater(
      DeckService.of.getDeckDetail('deck-1'),
      throwsA(isA<DioException>()),
    );
    expect(adapter.lastRequest?.path, '/api/decks/deck-1');
    expect(adapter.lastRequest?.queryParameters['utc_offset'], offset);
  });
}
