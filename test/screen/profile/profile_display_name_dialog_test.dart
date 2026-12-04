import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/models/user.dart';
import 'package:retentio/screen/profile/bloc/profile_cubit.dart';
import 'package:retentio/screen/profile/profile_settings_dialogs.dart';

import '../../helpers/test_wrapper.dart';

class _Offline extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) =>
      handler.reject(DioException(requestOptions: options));
}

class _FakeProfileCubit extends ProfileCubit {
  _FakeProfileCubit() {
    emit(
      state.copyWith(
        user: const User(
          email: 'a@example.com',
          username: 'user8k2m',
          displayName: 'Old',
        ),
      ),
    );
  }

  final calls = <String>[];
  late Completer<String?> result;

  @override
  Future<void> getProfile() async {}

  @override
  Future<String?> changeDisplayName(String displayName) {
    calls.add(displayName);
    return result.future;
  }
}

void main() {
  late _FakeProfileCubit cubit;

  setUp(() async {
    await setupTestEnvironment();
    networkDioClient.dio.interceptors.add(_Offline());
    cubit = _FakeProfileCubit();
  });

  tearDown(() async {
    await cubit.close();
    networkDioClient.dio.interceptors.clear();
    tearDownTestEnvironment();
  });

  Future<void> open(WidgetTester tester) async {
    cubit.result = Completer<String?>();
    await tester.pumpWidget(
      buildTestableWidget(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showProfileDisplayNameDialog(context, cubit),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder field() => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(TextField),
  );

  String? fieldError(WidgetTester tester) =>
      tester.widget<TextField>(field()).decoration?.errorText;

  testWidgets('opens with the current name and says what empty does', (
    tester,
  ) async {
    await open(tester);

    expect(find.widgetWithText(TextField, 'Old'), findsOneWidget);
    expect(find.textContaining('your username, user8k2m'), findsOneWidget);
  });

  testWidgets('cancel closes without saving', (tester) async {
    await open(tester);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(cubit.calls, isEmpty);
  });

  testWidgets('save sends the trimmed name and confirms', (tester) async {
    await open(tester);
    await tester.enterText(field(), '  Ally  ');

    await tester.tap(find.text('Save'));
    await tester.pump();
    cubit.result.complete(null);
    await tester.pumpAndSettle();

    expect(cubit.calls, ['Ally']);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Display name updated'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a taken name shows under the field and clears on edit', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(field(), 'Sunny');

    await tester.tap(find.text('Save'));
    cubit.result.complete('Display name is already taken');
    await tester.pumpAndSettle();

    expect(fieldError(tester), 'That display name is already taken');
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(field(), 'Sunny2');
    await tester.pump();
    expect(fieldError(tester), isNull);
  });

  testWidgets('an unexpected failure shows a generic error', (tester) async {
    await open(tester);

    await tester.tap(find.text('Save'));
    cubit.result.completeError(StateError('boom'));
    await tester.pumpAndSettle();

    expect(fieldError(tester), isNotNull);
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}
