import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';
import 'package:retentio/screen/decks/deck_list_screen.dart';
import 'package:retentio/services/storage/hydrated_storage.dart';

import '../../helpers/in_memory_hydrated_storage.dart';
import '../../helpers/test_wrapper.dart';

/// Counts the status checks of one never-published deck, one request each.
class _StatusApi extends Interceptor {
  int checks = 0;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.uri.path.endsWith('/d1/contributions')) checks++;
    handler.resolve(
      Response(
        requestOptions: options,
        statusCode: 200,
        data: {
          'code': 0,
          'msg': 'ok',
          'data': {'contributions': <Object>[]},
        },
      ),
    );
  }
}

class _ListCubit extends DeckListCubit {
  bool fails = false;

  @override
  Future<void> onRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (fails) {
      emit(state.copyWith(isLoading: false, error: 'unreachable'));
      return;
    }
    emit(
      state.copyWith(
        isLoading: false,
        decks: [
          Deck.fromJson({
            'id': 'd1',
            'name': 'D',
            'stats': <String, dynamic>{},
            'rate': 10,
            'fields': ['a'],
            'owner': {'username': 'u', 'email': 'u@t.com'},
          }),
        ],
      ),
    );
  }
}

void main() {
  late _StatusApi api;
  late _ListCubit cubit;
  final tab = ValueNotifier(0);

  setUp(() async {
    await setupTestEnvironment();
    HydratedStorage.instance = InMemoryHydratedStorage();
    api = _StatusApi();
    networkDioClient.dio.interceptors.add(api);
    tab.value = 0;
  });

  tearDown(() {
    networkDioClient.dio.interceptors.remove(api);
    tearDownTestEnvironment();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      buildTestableWidget(
        ValueListenableBuilder(
          valueListenable: tab,
          builder: (context, index, _) => IndexedStack(
            index: index,
            children: [
              DeckListScreen(createCubit: () => cubit = _ListCubit()),
              const SizedBox(),
            ],
          ),
        ),
      ),
    );
    await settle(tester);
    expect(api.checks, 1);
  }

  NavigatorState navigator(WidgetTester tester) =>
      tester.state(find.byType(Navigator).first);

  testWidgets('checks when the list reloads, not by itself', (tester) async {
    await open(tester);

    await tester.pump(const Duration(minutes: 20));
    await settle(tester);
    expect(api.checks, 1);

    unawaited(cubit.onRefresh());
    await settle(tester);
    expect(api.checks, 2);
  });

  testWidgets('checks when a reload fails, each time', (tester) async {
    await open(tester);

    cubit.fails = true;
    for (final checks in [2, 3]) {
      unawaited(cubit.onRefresh());
      await settle(tester);
      expect(api.checks, checks);
    }
  });

  testWidgets('rests on another tab and checks on return', (tester) async {
    await open(tester);

    tab.value = 1;
    await tester.pump();
    await tester.pump(const Duration(minutes: 20));
    // Resuming the app on another tab does not check either.
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(minutes: 20));
    await settle(tester);
    expect(api.checks, 1);

    tab.value = 0;
    await settle(tester);
    expect(api.checks, 2);
  });

  testWidgets('rests below a page; the reload after it checks once', (
    tester,
  ) async {
    await open(tester);

    navigator(tester).push<void>(
      MaterialPageRoute(builder: (_) => const Scaffold(body: Text('study'))),
    );
    await settle(tester);
    await tester.pump(const Duration(minutes: 20));
    expect(api.checks, 1);

    navigator(tester).pop();
    await settle(tester);
    expect(api.checks, 1);
    unawaited(cubit.onRefresh());
    await settle(tester);
    expect(api.checks, 2);
  });

  testWidgets('a list reloaded below a page is checked on return', (
    tester,
  ) async {
    await open(tester);

    navigator(tester).push<void>(
      MaterialPageRoute(builder: (_) => const Scaffold(body: Text('study'))),
    );
    await settle(tester);
    unawaited(cubit.onRefresh());
    await settle(tester);
    expect(api.checks, 1);

    navigator(tester).pop();
    await settle(tester);
    expect(api.checks, 2);
  });

  testWidgets('checks when the app resumes on the list', (tester) async {
    await open(tester);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(minutes: 20));
    expect(api.checks, 1);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
    expect(api.checks, 2);
  });
}
