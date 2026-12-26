import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/di/app_service_locator.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:retentio/features/auth/presentation/bloc/auth_event.dart';
import 'package:retentio/features/discovery/presentation/discovery_detail_screen.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/routers/app_pages.dart';
import 'package:retentio/screen/login/login_screen.dart';
import 'package:retentio/screen/register/register_screen.dart';
import 'package:retentio/widgets/app_button.dart';

import '../../helpers/test_wrapper.dart';

/// Accepts code 012345 for the latest sign-up.
class _Api extends Interceptor {
  final registers = <Map<String, dynamic>>[];
  final verifies = <Map<String, dynamic>>[];
  String? registerError;
  String verifyError = 'Invalid or expired code';
  bool loginWorks = true;
  bool accountCreated = false;
  Completer<void>? hold;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final path = options.uri.path;
    Object? data;
    var error = 'nope';
    if (path == '/auth/register') {
      registers.add(Map<String, dynamic>.from(options.data as Map));
      error = registerError ?? '';
      if (registerError == null) {
        data = {'signup_id': 'sid-${registers.length}'};
      }
    } else if (path == '/auth/verify-email') {
      final body = Map<String, dynamic>.from(options.data as Map);
      verifies.add(body);
      error = verifyError;
      if (body['code'] == '012345' &&
          body['signup_id'] == 'sid-${registers.length}') {
        data = {'msg': 'Email verified successfully'};
        accountCreated = true;
      }
    } else if (path == '/auth/login' && loginWorks && accountCreated) {
      data = {'token': 'server-token-123'};
    } else if (path == '/api/decks/catalog/src-1') {
      data = {
        'id': 'src-1',
        'name': 'N5',
        'owner': 'o',
        'published_version': 1,
        'fact_count': 1,
      };
    }
    await hold?.future;
    if (data == null) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: options,
            statusCode: 400,
            data: {'msg': error},
          ),
        ),
      );
      return;
    }
    handler.resolve(
      Response(
        requestOptions: options,
        statusCode: 200,
        data: {'code': 0, 'msg': 'ok', 'data': data},
      ),
    );
  }
}

void main() {
  late _Api api;

  setUp(() async {
    await setupTestEnvironment();
    api = _Api();
    networkDioClient.dio.interceptors.add(api);
    await registerCoreDependencies();
  });

  tearDown(() async {
    await sl
        .reset(); // a login left running by one test must not block the next
    networkDioClient.dio.interceptors.clear();
    tearDownTestEnvironment();
  });

  /// Signs up from the login page and waits on the code screen.
  Future<void> openCodeScreen(WidgetTester tester) async {
    sl<AuthBloc>().add(const AuthRestoreSessionRequested());
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          routerConfig: AppPages.routes,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    AppPages.routes.go('/login?from=/discovery/src-1');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(AppButton, 'Register'));
    await tester.tap(find.widgetWithText(AppButton, 'Register'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'a@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.tap(find.widgetWithText(AppButton, 'Register'));
    await tester.pumpAndSettle();
    expect(find.byType(SignupCodeScreen), findsOneWidget);
    expect(find.textContaining('a@example.com'), findsOneWidget);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  }

  testWidgets('the sixth digit signs in and returns to the deck page', (
    tester,
  ) async {
    await openCodeScreen(tester);
    await tester.enterText(find.byType(TextField), '012345');
    await tester.pumpAndSettle();

    expect(api.verifies, [
      {'signup_id': 'sid-1', 'code': '012345'},
    ]);
    expect(find.byType(SignupCodeScreen), findsNothing);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(DiscoveryDetailScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('a pasted code may contain spaces', (tester) async {
    await openCodeScreen(tester);
    await tester.enterText(find.byType(TextField), ' 012 345');
    await tester.pumpAndSettle();

    expect(api.verifies.single['code'], '012345');
    expect(find.byType(DiscoveryDetailScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('a short or wrong code shows why', (tester) async {
    await openCodeScreen(tester);
    await tester.enterText(find.byType(TextField), '123');
    await tester.tap(find.text('Finish signing up'));
    await tester.pump();
    expect(find.text('Enter all 6 digits.'), findsOneWidget);
    expect(api.verifies, isEmpty);

    await tester.enterText(find.byType(TextField), '999999');
    await tester.pumpAndSettle();
    expect(find.text('That code is wrong or has expired.'), findsOneWidget);
    expect(find.text('Enter all 6 digits.'), findsNothing);
    await close(tester);
  });

  testWidgets('too many attempts are explained', (tester) async {
    await openCodeScreen(tester);
    api.verifyError = 'Too many attempts. Try again later.';
    await tester.enterText(find.byType(TextField), '999999');
    await tester.pumpAndSettle();
    expect(
      find.text('Too many attempts. Please try again later.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), '999998');
    await tester.pumpAndSettle();
    expect(api.verifies, hasLength(2), reason: 'the form is usable again');
    await close(tester);
  });

  testWidgets('sends one request while verifying', (tester) async {
    await openCodeScreen(tester);
    api.hold = Completer();
    await tester.enterText(find.byType(TextField), '999999');
    await tester.pump();
    await tester.enterText(find.byType(TextField), '999998');
    await tester.pump();
    api.hold!.complete();
    await tester.pumpAndSettle();
    expect(api.verifies, hasLength(1));
    await close(tester);
  });

  testWidgets('back waits for a code that is being checked', (tester) async {
    await openCodeScreen(tester);
    api.hold = Completer();
    await tester.enterText(find.byType(TextField), '012345');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SignupCodeScreen), findsOneWidget);

    api.hold!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(DiscoveryDetailScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('goes back to login when signing in fails', (tester) async {
    api.loginWorks = false;
    await openCodeScreen(tester);
    await tester.enterText(find.byType(TextField), '012345');
    await tester.pumpAndSettle();

    expect(find.byType(RegisterScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Email verified successfully.'), findsOneWidget);

    api.loginWorks = true;
    await tester.enterText(find.byType(TextField).first, 'a@example.com');
    await tester.enterText(find.byType(TextField).last, 'secret123');
    await tester.ensureVisible(find.widgetWithText(AppButton, 'Login'));
    await tester.tap(find.widgetWithText(AppButton, 'Login'));
    await tester.pumpAndSettle();
    expect(find.byType(DiscoveryDetailScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('back returns to the filled-in form', (tester) async {
    await openCodeScreen(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.text('a@example.com'), findsOneWidget);
    await close(tester);
  });

  testWidgets('registering again after back reopens the code screen', (
    tester,
  ) async {
    await openCodeScreen(tester);
    await tester.pump(const Duration(seconds: 61));
    await tester.tap(find.text('Send a new code'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, 'Register'));
    await tester.pumpAndSettle();
    expect(api.registers, hasLength(2), reason: 'no third email');
    expect(find.textContaining('Send a new code in'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '012345');
    await tester.pumpAndSettle();
    expect(api.verifies.single['signup_id'], 'sid-2');
    expect(find.byType(DiscoveryDetailScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('registering again after the code expired sends a new one', (
    tester,
  ) async {
    final real = clock;
    var away = Duration.zero;
    await withClock(Clock(() => real.now().add(away)), () async {
      await openCodeScreen(tester);
      await tester.pageBack();
      await tester.pumpAndSettle();
      away = const Duration(minutes: 15);
      await tester.tap(find.widgetWithText(AppButton, 'Register'));
      await tester.pumpAndSettle();
      expect(api.registers, hasLength(2));
      expect(find.byType(SignupCodeScreen), findsOneWidget);
      await close(tester);
    });
  });

  testWidgets('changed details after back start a new sign-up', (tester) async {
    await openCodeScreen(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), ' b@example.com ');
    await tester.tap(find.widgetWithText(AppButton, 'Register'));
    await tester.pumpAndSettle();
    expect(api.registers, hasLength(2));
    expect(api.registers.last['email'], 'b@example.com');
    expect(find.textContaining('b@example.com'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a used code signs in when the account exists', (tester) async {
    await openCodeScreen(tester);
    api.accountCreated = true; // by the emailed link
    await tester.enterText(find.byType(TextField), '999999');
    await tester.pumpAndSettle();
    expect(find.byType(DiscoveryDetailScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('the resend wait includes time the app was suspended', (
    tester,
  ) async {
    final real = clock;
    var suspended = Duration.zero;
    await withClock(Clock(() => real.now().add(suspended)), () async {
      await openCodeScreen(tester);
      suspended = const Duration(minutes: 2);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Send a new code'), findsOneWidget);
      await close(tester);
    });
  });

  testWidgets('resends after a minute and uses the new sign-up', (
    tester,
  ) async {
    await openCodeScreen(tester);
    await tester.tap(find.textContaining('Send a new code in'));
    await tester.pump();
    expect(api.registers, hasLength(1));

    await tester.pump(const Duration(seconds: 61));
    await tester.tap(find.text('Send a new code'));
    await tester.pumpAndSettle();
    expect(api.registers, hasLength(2));
    expect(api.registers.last, api.registers.first);
    expect(find.text('New code sent. Use the newest one.'), findsOneWidget);
    expect(find.textContaining('Send a new code in'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '012345');
    await tester.pumpAndSettle();
    expect(api.verifies.single['signup_id'], 'sid-2');
    expect(find.byType(DiscoveryDetailScreen), findsOneWidget);
    await close(tester);
  });

  for (final (serverMsg, shown) in [
    ('Username already exists', 'An account with this email already exists'),
    (
      'Please wait a minute before requesting another code',
      'Please wait a minute before asking for another code.',
    ),
  ]) {
    testWidgets('resend failure "$serverMsg" is explained', (tester) async {
      await openCodeScreen(tester);
      api.registerError = serverMsg;
      await tester.pump(const Duration(seconds: 61));
      await tester.tap(find.text('Send a new code'));
      await tester.pumpAndSettle();
      expect(find.textContaining(shown), findsOneWidget);
      await close(tester);
    });
  }

  testWidgets('leaving during any request does not throw', (tester) async {
    for (final resend in [false, true]) {
      api.hold = null;
      await openCodeScreen(tester);
      if (resend) await tester.pump(const Duration(seconds: 61));
      api.hold = Completer();
      if (resend) {
        await tester.tap(find.text('Send a new code'));
      } else {
        await tester.enterText(find.byType(TextField), '999999');
      }
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      api.hold!.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await close(tester);
  });
}
