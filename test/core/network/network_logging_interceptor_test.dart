import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
import 'package:retentio/core/network/interceptors/network_logging_interceptor.dart';

class _LoginBackend extends Interceptor {
  Object? received;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    received = options.data;
    handler.resolve(
      Response(
        requestOptions: options,
        data: {
          'data': {'token': 'jwt-secret'},
        },
      ),
      true,
    );
  }
}

void main() {
  test('a login leaves no password or token in the log', () async {
    final logged = <String>[];
    void listen(LogEvent event) => logged.add('${event.message}');
    Logger.addLogListener(listen);
    addTearDown(() => Logger.removeLogListener(listen));
    final backend = _LoginBackend();
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..interceptors.addAll([NetworkLoggingInterceptor(), backend]);

    final response = await dio.post(
      '/auth/login',
      data: {'username': 'ann', 'password': 'pw-secret'},
    );

    final log = logged.join();
    expect(log, contains('ann'));
    expect(log, contains('/auth/login'));
    expect('<redacted>'.allMatches(log), hasLength(2));
    expect(log, isNot(contains('secret')));
    // The server and the app still get the real values.
    expect(backend.received, {'username': 'ann', 'password': 'pw-secret'});
    expect((response.data as Map)['data'], {'token': 'jwt-secret'});
  });
}
