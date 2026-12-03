import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/screen/profile/bloc/profile_cubit.dart';

import '../../../helpers/test_wrapper.dart';

/// Answers GET /api/profile, and PATCH /api/profile/display-name by name:
/// `Taken` is refused, `Bare` succeeds without data, `Empty` gets an empty
/// body, anything else is saved.
class _FakeDisplayNameApi extends Interceptor {
  final sent = <Object?>[];

  /// When set, GET /api/profile waits for it before answering.
  Completer<void>? profileGate;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.method == 'PATCH' &&
        options.path == '/api/profile/display-name') {
      final name = (options.data as Map)['display_name'] as String;
      sent.add(options.data);
      if (name == 'Empty') {
        handler.resolve(Response(requestOptions: options, statusCode: 200));
        return;
      }
      if (name == 'Taken') {
        handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.badResponse,
            response: Response(
              requestOptions: options,
              statusCode: 409,
              data: {'msg': 'Display name is already taken'},
            ),
          ),
        );
        return;
      }
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {
            'data': name == 'Bare'
                ? 'done'
                : {'username': 'user8k2m', 'display_name': name},
          },
        ),
      );
      return;
    }
    await profileGate?.future;
    handler.resolve(
      Response(
        requestOptions: options,
        statusCode: 200,
        data: {
          'data': {
            'username': 'user8k2m',
            'email': 'a@example.com',
            'email_verified': true,
            'display_name': 'Old',
          },
        },
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeDisplayNameApi api;

  setUp(() async {
    await setupTestEnvironment();
    api = _FakeDisplayNameApi();
    networkDioClient.dio.interceptors.add(api);
  });

  tearDown(() {
    networkDioClient.dio.interceptors.clear();
    tearDownTestEnvironment();
  });

  Future<ProfileCubit> loadedCubit() async {
    final c = ProfileCubit(
      wipeOfflineData: () async {},
      isOnline: () async => true,
    );
    addTearDown(c.close);
    await c.getProfile();
    return c;
  }

  test('success saves the name and keeps the rest of the user', () async {
    final c = await loadedCubit();
    expect(c.state.user.displayName, 'Old');

    expect(await c.changeDisplayName('Ally'), isNull);
    expect(api.sent, [
      {'display_name': 'Ally'},
    ]);
    expect(c.state.user.displayName, 'Ally');
    expect(c.state.user.username, 'user8k2m');
    expect(c.state.user.email, 'a@example.com');
    expect(c.state.user.emailVerified, isTrue);
  });

  test('clearing the name shows the username again', () async {
    final c = await loadedCubit();

    expect(await c.changeDisplayName(''), isNull);
    expect(c.state.user.shownName, 'user8k2m');
  });

  test('success without data keeps the name that was sent', () async {
    final c = await loadedCubit();

    expect(await c.changeDisplayName('Bare'), isNull);
    expect(c.state.user.displayName, 'Bare');
  });

  test('a refused name returns the server message', () async {
    final c = await loadedCubit();

    expect(await c.changeDisplayName('Taken'), 'Display name is already taken');
    expect(c.state.user.displayName, 'Old');
  });

  test('a closed cubit does not update after saving', () async {
    final c = await loadedCubit();
    await c.close();

    expect(await c.changeDisplayName('Ally'), isNull);
    expect(c.state.user.displayName, 'Old');
  });

  test('an empty response returns a generic error', () async {
    final c = await loadedCubit();

    expect(await c.changeDisplayName('Empty'), 'Unknown error');
    expect(c.state.user.displayName, 'Old');
  });

  test('a profile load started before saving does not undo it', () async {
    final c = await loadedCubit();
    api.profileGate = Completer<void>();
    final staleLoad = c.getProfile();

    expect(await c.changeDisplayName('Ally'), isNull);
    api.profileGate!.complete();
    await staleLoad;

    expect(c.state.user.displayName, 'Ally');
  });
}
