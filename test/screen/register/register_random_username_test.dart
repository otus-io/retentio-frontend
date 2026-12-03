import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/screen/register/register_screen.dart';
import 'package:retentio/widgets/app_button.dart';

import '../../helpers/test_wrapper.dart';

/// Answers 409 for the first [takenCount] register calls, then 201.
class _RegisterApi extends Interceptor {
  _RegisterApi(this.takenCount);

  final int takenCount;
  final usernames = <String>[];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    usernames.add((options.data as Map)['username'] as String);
    if (usernames.length <= takenCount) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: options,
            statusCode: 409,
            data: {'msg': 'Username already exists'},
          ),
        ),
      );
      return;
    }
    handler.resolve(
      Response(
        requestOptions: options,
        statusCode: 201,
        data: {'code': 201, 'msg': 'success', 'data': <String, dynamic>{}},
      ),
    );
  }
}

/// Holds each register call until [release] completes, then answers 201, or
/// 409 when [taken].
class _SlowRegisterApi extends Interceptor {
  _SlowRegisterApi({this.taken = false});

  final bool taken;
  final release = Completer<void>();
  var calls = 0;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    calls++;
    await release.future;
    if (taken) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: options,
            statusCode: 409,
            data: {'msg': 'Username already exists'},
          ),
        ),
      );
      return;
    }
    handler.resolve(
      Response(
        requestOptions: options,
        statusCode: 201,
        data: {'code': 201, 'msg': 'success', 'data': <String, dynamic>{}},
      ),
    );
  }
}

void main() {
  setUp(setupTestEnvironment);

  tearDown(() {
    networkDioClient.dio.interceptors.clear();
    tearDownTestEnvironment();
  });

  Future<_RegisterApi> register(WidgetTester tester, int takenCount) async {
    final api = _RegisterApi(takenCount);
    networkDioClient.dio.interceptors.add(api);
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
            ),
            child: const Text('open register'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open register'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Alice@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.tap(find.widgetWithText(AppButton, 'Register'));
    await tester.pumpAndSettle();
    return api;
  }

  testWidgets('sends a random username that hides the email', (tester) async {
    final api = await register(tester, 0);

    expect(api.usernames, hasLength(1));
    expect(api.usernames.single, matches(RegExp(r'^user[a-z0-9]{10}$')));
    expect(find.textContaining('Check your email'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('retries a taken username with a new one', (tester) async {
    final api = await register(tester, 1);

    expect(api.usernames, hasLength(2));
    expect(api.usernames.last, matches(RegExp(r'^user[a-z0-9]{10}$')));
    expect(api.usernames.last, isNot(api.usernames.first));
    expect(find.textContaining('Check your email'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('stops after three taken usernames', (tester) async {
    final api = await register(tester, 99);

    expect(api.usernames, hasLength(3));
    expect(find.text('Username is already taken'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('leaving the screen mid-request does not throw', (tester) async {
    final api = _SlowRegisterApi();
    networkDioClient.dio.interceptors.add(api);
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(const RegisterScreen()),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'a@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.tap(find.widgetWithText(AppButton, 'Register'));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    api.release.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('stops retrying once the screen is gone', (tester) async {
    final api = _SlowRegisterApi(taken: true);
    networkDioClient.dio.interceptors.add(api);
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(const RegisterScreen()),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'a@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.tap(find.widgetWithText(AppButton, 'Register'));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    api.release.complete();
    await tester.pumpAndSettle();

    expect(api.calls, 1);
  });
}
