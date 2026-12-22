import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/screen/deck/deck_widgets/contribution_audio.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_inbox_sheet.dart';
import 'package:retentio/screen/deck/deck_widgets/shared_suggestions_sheet.dart';
import 'package:retentio/widgets/app_toast.dart';

import '../../../helpers/path_provider_mock.dart';
import '../../../helpers/test_wrapper.dart';

Map<String, dynamic> _item(
  String factId, {
  String kind = 'add',
  String aspect = 'audio',
  Map<String, dynamic>? before,
  Map<String, dynamic>? after,
  List<String>? translation,
}) => {
  'fact_id': factId,
  'label': 'Word',
  'aspect': aspect,
  'kind': kind,
  'preview': 'hola',
  'signer': 'ada',
  'source_deck_name': 'Spanish',
  'before': before ?? {'audio': false},
  'after': after ?? {'audio': true},
  'translation': ?translation,
};

class _Call {
  _Call(this.method, this.path, this.query, this.body);
  final String method;
  final String path;
  final Map<String, dynamic> query;
  final Object? body;
}

class _Adapter implements HttpClientAdapter {
  final calls = <_Call>[];

  /// Pages answered in order for `GET …/shared-suggestions`; the last repeats.
  List<Map<String, dynamic>> pages = [];
  bool enabled = true;
  bool failList = false;
  bool failRead = false;
  bool failWrite = false;

  /// Holds the accept response back until completed.
  Completer<void>? acceptGate;
  Map<String, dynamic> acceptResult = {
    'accepted': [{}],
    'refreshed': [],
    'withdrawn': [],
    'failed': [],
  };
  int listed = 0;
  int dismissed = 1;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    calls.add(
      _Call(options.method, path, options.uri.queryParameters, options.data),
    );
    Object? data;
    if (path.endsWith('/shared-fields')) {
      if (options.method == 'PUT') {
        if (failWrite) return _fail();
        enabled = (options.data as Map)['suggestions'] == true;
      }
      if (failRead && options.method == 'GET') return _fail();
      data = {'suggestions': enabled};
    } else if (path.endsWith('/accept')) {
      if (failWrite) return _fail();
      await acceptGate?.future;
      data = acceptResult;
    } else if (path.endsWith('/dismiss')) {
      if (failWrite) return _fail();
      data = {'dismissed': dismissed};
    } else {
      if (failList) return _fail();
      final i = listed < pages.length ? listed : pages.length - 1;
      listed++;
      data = pages[i];
    }
    return ResponseBody.fromString(
      jsonEncode({'code': 0, 'msg': 'ok', 'data': data}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  ResponseBody _fail() => ResponseBody.fromString(
    jsonEncode({'code': -1, 'msg': 'boom'}),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _page(List<Map<String, dynamic>> items, {String? next}) =>
    {
      'summary': {
        'open': items.length,
        'accepted': 2,
        'dismissed': 1,
        'withdrawn': 0,
      },
      'items': items,
      'next_cursor': ?next,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Adapter adapter;

  setUp(() {
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
    adapter = _Adapter();
    networkDioClient.dio.httpClientAdapter = adapter;
  });

  tearDown(() {
    AppToast.dismiss();
    networkDioClient.dio.httpClientAdapter = IOHttpClientAdapter();
  });

  Future<void> pumpSheet(WidgetTester tester) async {
    // Tall enough to build every card of the list.
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        const Scaffold(body: SharedSuggestionsSheet(deckId: 'd1')),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// A toast's timer must not outlive the test.
  Future<void> endToast(WidgetTester tester) async {
    AppToast.dismiss();
    await tester.pump();
  }

  int callsTo(String suffix) =>
      adapter.calls.where((c) => c.path.endsWith(suffix)).length;

  testWidgets('shows each kind with recordings, text and the unsign warning', (
    tester,
  ) async {
    adapter.pages = [
      _page([
        _item('f1'),
        _item('f2', kind: 'replace', before: {'audio': true}),
        _item(
          'f3',
          kind: 'correct',
          aspect: 'text',
          before: {'text': 'helo'},
          after: {'text': 'hello'},
          translation: ['Meaning', 'Note'],
        ),
        _item('f4', kind: 'correct', aspect: 'text', before: {}, after: {}),
      ]),
    ];
    await pumpSheet(tester);

    expect(find.text('New recording · Word'), findsOneWidget);
    expect(find.text('Better recording · Word'), findsOneWidget);
    expect(find.text('Text correction · Word'), findsNWidgets(2));
    expect(find.text('No recording'), findsOneWidget);
    expect(find.byType(ContributionAudioButton), findsNWidgets(3));
    expect(find.text('helo'), findsOneWidget);
    expect(find.text('hello'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(2));
    expect(
      find.text('Accepting removes the sign-off of: Meaning, Note'),
      findsOneWidget,
    );
    expect(find.text('Signed off by ada in Spanish'), findsNWidgets(4));
    expect(
      find.text('4 open · 2 accepted · 1 dismissed · 0 withdrawn'),
      findsOneWidget,
    );
    await endToast(tester);
  });

  testWidgets('tapping a clip fetches it through its own cache path', (
    tester,
  ) async {
    PathProviderMock.setup();
    addTearDown(PathProviderMock.teardown);
    adapter.pages = [
      _page([_item('f1')]),
    ];
    await pumpSheet(tester);
    await tester.tap(find.byType(ContributionAudioButton));
    // The download does real file I/O.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump();

    await endToast(tester);
  });

  testWidgets('a reload gives every clip a new revision', (tester) async {
    adapter.pages = [
      _page([_item('f1')]),
    ];
    await pumpSheet(tester);
    String url() => tester
        .widget<ContributionAudioButton>(find.byType(ContributionAudioButton))
        .url;
    final first = url();
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(url(), isNot(first));
    await endToast(tester);
  });

  testWidgets('an empty list says so and offers no bulk buttons', (
    tester,
  ) async {
    adapter.pages = [_page([])];
    await pumpSheet(tester);
    expect(find.text('No open suggestions'), findsOneWidget);
    expect(find.text('Dismiss all'), findsNothing);
    await endToast(tester);
  });

  testWidgets('an accept that lands after closing still reports the change', (
    tester,
  ) async {
    // Tall enough to show the Accept button.
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    adapter
      ..pages = [
        _page([_item('f1')]),
      ]
      ..acceptGate = Completer<void>();
    var changes = 0;
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDeckInboxSheet(
                context,
                deckId: 'd1',
                fields: const ['Word'],
                published: false,
                onSuggestionAccepted: () => changes++,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accept'));
    await tester.pump();
    Navigator.of(tester.element(find.byType(SharedSuggestionsSheet))).pop();
    await tester.pumpAndSettle();
    expect(changes, 0);

    adapter.acceptGate!.complete();
    await tester.pumpAndSettle();
    expect(changes, 1);
  });

  testWidgets('accepts one entry and reloads', (tester) async {
    adapter.pages = [
      _page([_item('f1')]),
    ];
    await pumpSheet(tester);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();

    final accept = adapter.calls.firstWhere((c) => c.path.endsWith('/accept'));
    expect(accept.body, {
      'scope': 'entry',
      'fact_id': 'f1',
      'label': 'Word',
      'aspect': 'audio',
    });
    expect(find.text('Accepted 1 suggestion'), findsOneWidget);
    expect(callsTo('/shared-suggestions'), 2);
    await endToast(tester);
  });

  testWidgets('accept all and dismiss all send the all scope', (tester) async {
    adapter.pages = [
      _page([_item('f1')]),
    ];
    await pumpSheet(tester);
    await tester.tap(find.text('Accept all (1)'));
    await tester.pumpAndSettle();
    expect(adapter.calls.last.path, endsWith('/shared-suggestions'));
    expect(adapter.calls.firstWhere((c) => c.path.endsWith('/accept')).body, {
      'scope': 'all',
    });

    await tester.tap(find.text('Dismiss all'));
    await tester.pumpAndSettle();
    expect(adapter.calls.firstWhere((c) => c.path.endsWith('/dismiss')).body, {
      'scope': 'all',
    });
    expect(find.text('Suggestion dismissed'), findsOneWidget);
    await endToast(tester);
  });

  testWidgets('says so when entries changed or failed instead of accepted', (
    tester,
  ) async {
    adapter.pages = [
      _page([_item('f1')]),
    ];
    adapter.acceptResult = {
      'accepted': [],
      'refreshed': [{}, {}],
      'failed': [],
    };
    await pumpSheet(tester);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        '2 suggestions changed since you saw them and were not applied',
      ),
      findsOneWidget,
    );

    AppToast.dismiss();
    adapter.acceptResult = {
      'accepted': [{}],
      'failed': [{}],
    };
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(
      find.text('Accepted 1 suggestion · 1 suggestion failed'),
      findsOneWidget,
    );
    await endToast(tester);
  });

  testWidgets(
    'withdrawn and empty accepts say so, and a dismiss reports its count',
    (tester) async {
      adapter.pages = [
        _page([_item('f1')]),
      ];
      adapter.acceptResult = {
        'withdrawn': [{}],
      };
      await pumpSheet(tester);
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();
      expect(
        find.text('1 suggestion was withdrawn by its signer'),
        findsOneWidget,
      );

      AppToast.dismiss();
      adapter.acceptResult = {};
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing to accept'), findsOneWidget);

      AppToast.dismiss();
      adapter.dismissed = 0;
      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing was dismissed'), findsOneWidget);
      await endToast(tester);
    },
  );

  testWidgets('a failed accept or dismiss keeps the list and shows the error', (
    tester,
  ) async {
    adapter.pages = [
      _page([_item('f1')]),
    ];
    await pumpSheet(tester);
    adapter.failWrite = true;
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(find.text('boom'), findsOneWidget);
    expect(callsTo('/shared-suggestions'), 1);

    AppToast.dismiss();
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.text('boom'), findsOneWidget);
    await endToast(tester);
  });

  testWidgets('loads more without repeating an entry', (tester) async {
    adapter.pages = [
      _page([_item('f1')], next: 'f1:Word:audio'),
      _page([_item('f1'), _item('f2')]),
    ];
    await pumpSheet(tester);
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();

    expect(
      adapter.calls.last.query['cursor'],
      'f1:Word:audio',
      reason: 'the next page starts after the last key',
    );
    expect(find.text('New recording · Word'), findsNWidgets(2));
    expect(find.text('Load more'), findsNothing);
    await endToast(tester);
  });

  testWidgets('a failed next page reports the error and keeps the list', (
    tester,
  ) async {
    adapter.pages = [
      _page([_item('f1')], next: 'f1:Word:audio'),
    ];
    await pumpSheet(tester);
    adapter.failList = true;
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(find.text('boom'), findsOneWidget);
    expect(find.text('New recording · Word'), findsOneWidget);
    await endToast(tester);
  });

  testWidgets('offers a retry when loading fails', (tester) async {
    adapter.failList = true;
    await pumpSheet(tester);
    expect(find.text('boom'), findsOneWidget);

    adapter.failList = false;
    adapter.pages = [_page([])];
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No open suggestions'), findsOneWidget);
    await endToast(tester);
  });

  testWidgets('the switch stays usable when only the queue fails to load', (
    tester,
  ) async {
    adapter.failList = true;
    await pumpSheet(tester);
    expect(find.text('boom'), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(adapter.enabled, isFalse);
    expect(find.text('Retry'), findsOneWidget);
    await endToast(tester);
  });

  testWidgets('no switch is shown when the setting itself fails to load', (
    tester,
  ) async {
    adapter.failRead = true;
    await pumpSheet(tester);
    expect(find.text('boom'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
    await endToast(tester);
  });

  testWidgets('the switch turns suggestions off and on', (tester) async {
    adapter.pages = [
      _page([_item('f1')]),
    ];
    await pumpSheet(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(adapter.calls.lastWhere((c) => c.method == 'PUT').body, {
      'suggestions': false,
    });
    expect(find.text('New recording · Word'), findsNothing);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('New recording · Word'), findsOneWidget);

    adapter.failWrite = true;
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('boom'), findsOneWidget);
    expect(find.text('New recording · Word'), findsOneWidget);
    await endToast(tester);
  });
}
