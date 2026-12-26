import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/screen/decks/widgets/field_tag_languages.dart';
import 'package:intl/intl.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/features/tags/tag_manager_cubit.dart';
import 'package:retentio/models/deck_contribution.dart';
import 'package:retentio/screen/deck/deck_widgets/contribution_audio.dart';
import 'package:retentio/screen/deck/deck_widgets/contributions_inbox_sheet.dart';
import 'package:retentio/screen/deck/fact_widgets/fact_edit.dart';
import 'package:retentio/screen/deck/providers/card_audio_mic_handoff.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/test_wrapper.dart';

class _InboxAdapter implements HttpClientAdapter {
  _InboxAdapter({
    required this.contributions,
    this.failIds = const {},
    this.acceptExtras = const {},
    this.preview,
  });

  final List<Map<String, dynamic>> contributions;
  final Set<String> failIds;

  /// Extra accept-response fields per contribution id (e.g. `qa_review`).
  final Map<String, Map<String, dynamic>> acceptExtras;

  /// `data` for `GET …/qa-review`; null answers 500.
  Map<String, dynamic>? preview;
  final List<String> acceptedIds = [];

  /// `offset` query of each `GET …/contributions` list request.
  final List<String?> listOffsets = [];

  /// Bodies of `PATCH …/contributions/{id}` requests.
  final List<Object?> patchBodies = [];

  /// Awaited before each accept is answered, to observe progress.
  Future<void>? acceptHold;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    final method = options.method;

    if (method == 'GET' && path.endsWith('/qa-review')) {
      final data = preview;
      return data == null
          ? _error('Error processing contribution', 500)
          : _ok(data);
    }

    if (method == 'GET' && path.contains('/contributions')) {
      listOffsets.add(options.uri.queryParameters['offset']);
      // After accepts, return only remaining open rows.
      final open = contributions
          .where((c) => !acceptedIds.contains(c['contribution_id']))
          .toList();
      return _ok({'contributions': open});
    }

    if (method == 'POST' && path.contains('/accept')) {
      final id = path.split('/contributions/').last.split('/').first;
      if (acceptHold != null) await acceptHold;
      if (failIds.contains(id)) {
        return _error('accept failed for $id');
      }
      acceptedIds.add(id);
      return _ok({
        'contribution_id': id,
        'type': 'fact_edit',
        'status': 'accepted',
        'working_copy_updated': true,
        ...?acceptExtras[id],
      });
    }

    if (method == 'PATCH' && path.contains('/contributions/')) {
      patchBodies.add(options.data);
      return _ok({
        'contribution': {
          'contribution_id': 'patched',
          'type': 'report',
          'status': 'dismissed',
        },
      });
    }

    return _error('not found', 404);
  }

  ResponseBody _ok(Map<String, dynamic> data) => ResponseBody.fromString(
    jsonEncode({'code': 0, 'msg': 'ok', 'data': data}),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  ResponseBody _error(String msg, [int status = 400]) =>
      ResponseBody.fromString(
        jsonEncode({'code': -1, 'msg': msg}),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

class _StopCountingAudio extends ContributionAudioController {
  int stops = 0;

  @override
  Future<void> stop() async {
    stops++;
    await super.stop();
  }
}

Map<String, dynamic> _row({
  required String id,
  required String type,
  String reporter = 'bob',
}) => {
  'contribution_id': id,
  'type': type,
  'status': 'open',
  'reporter': reporter,
  'fact_id': 'fact-1',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _InboxAdapter adapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ApiService.clearToken();
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
  });

  tearDown(() {
    AppToast.dismiss();
  });

  Future<void> pumpInbox(
    WidgetTester tester, {
    ContributionAudioController Function() createAudioController =
        ContributionAudioController.new,
    List<String> fields = const ['Front'],
    Locale locale = const Locale('en'),
  }) async {
    await tester.pumpWidget(
      buildTestableWidgetWithoutProvider(
        Scaffold(
          body: SingleChildScrollView(
            child: ContributionsInboxSheet(
              sourceDeckId: 'src-1',
              fields: fields,
              createAudioController: createAudioController,
            ),
          ),
        ),
        locale: locale,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
  }

  testWidgets('cards show when the contribution was submitted', (tester) async {
    adapter = _InboxAdapter(
      contributions: [
        {
          ..._row(id: 'c1', type: 'report'),
          'created_at': '2026-11-29T12:00:00Z',
        },
        {..._row(id: 'c2', type: 'report'), 'created_at': 'not a date'},
      ],
    );
    networkDioClient.dio.httpClientAdapter = adapter;

    await pumpInbox(tester);

    final submitted = DateFormat.yMMMd(
      'en',
    ).add_Hm().format(DateTime.parse('2026-11-29T12:00:00Z').toLocal());
    expect(find.textContaining('bob · $submitted'), findsOneWidget);
    expect(
      find.text('bob · fact-1'),
      findsOneWidget,
      reason: 'no date when unparsable',
    );
  });

  testWidgets(
    'the shared-suggestion row has its own sheet, and paging counts it',
    (tester) async {
      adapter = _InboxAdapter(
        contributions: [
          _row(id: 'shared-src-1', type: 'shared_suggestion'),
          for (var i = 0; i < 50; i++) _row(id: 'c$i', type: 'report'),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);

      expect(find.textContaining('shared suggestion'), findsNothing);
      // 51 rows sent for a page of 50: one of them is the hidden shared row.
      await tester.dragUntilVisible(
        find.text('Load more'),
        find.byType(SingleChildScrollView),
        const Offset(0, -300),
      );
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(adapter.listOffsets, [
        '0',
        '50',
      ], reason: 'the next page starts after every row the server sent');
    },
  );

  testWidgets('cards name the reporter by display name', (tester) async {
    adapter = _InboxAdapter(
      contributions: [
        {..._row(id: 'c1', type: 'report'), 'reporter_display_name': 'Bobby'},
      ],
    );
    networkDioClient.dio.httpClientAdapter = adapter;

    await pumpInbox(tester);

    expect(find.text('Bobby · fact-1'), findsOneWidget);
    expect(find.textContaining('bob ·'), findsNothing);
  });

  testWidgets('description_edit rows show the before and after text', (
    tester,
  ) async {
    adapter = _InboxAdapter(
      contributions: [
        {
          ..._row(id: 'c1', type: 'description_edit'),
          'reported_description': 'Old summary',
          'proposed_description': 'New summary',
        },
        {
          ..._row(id: 'c2', type: 'description_edit'),
          'proposed_description': 'First summary',
          'reported_fields': ['Front'],
          'proposed_fields': ['Word'],
          'add_tags': ['verbs'],
        },
      ],
    );
    networkDioClient.dio.httpClientAdapter = adapter;

    await pumpInbox(tester);

    expect(find.text('Description'), findsNWidgets(2));
    expect(find.text('Before: Old summary'), findsOneWidget);
    expect(find.text('After: New summary'), findsOneWidget);
    expect(find.text('Before: —'), findsOneWidget);
    expect(find.text('After: First summary'), findsOneWidget);
  });

  testWidgets('a column tag suggestion names each changed column', (
    tester,
  ) async {
    adapter = _InboxAdapter(
      contributions: [
        {
          ..._row(id: 'c1', type: 'field_rename'),
          'reported_fields': ['Front', 'Back'],
          'proposed_fields': ['Front', 'Back'],
          'reported_field_tags': ['', 'en'],
          'proposed_field_tags': ['ja', 'en'],
        },
        {
          ..._row(id: 'c2', type: 'field_rename'),
          'reported_fields': ['Term'],
          'proposed_fields': ['Word'],
          'reported_field_tags': ['ko'],
          'proposed_field_tags': [''],
        },
      ],
    );
    networkDioClient.dio.httpClientAdapter = adapter;

    await pumpInbox(tester);

    expect(find.text('Front: No tag → ${fieldTagName('ja', 'en')}'), findsOne);
    expect(find.text('Word: ${fieldTagName('ko', 'en')} → No tag'), findsOne);
    expect(find.textContaining('Back:'), findsNothing);
    // The unchanged names of a tag-only suggestion are not repeated.
    expect(find.text('Front · Back → Front · Back'), findsNothing);
    expect(find.text('Term → Word'), findsOne);
  });

  testWidgets('audio rows share one player that is only created on tap', (
    tester,
  ) async {
    Map<String, dynamic> audioEdit(String id) => {
      ..._row(id: id, type: 'fact_edit'),
      'source_deck_id': 'src-1',
      'reported_fact': {
        'id': 'fact-1',
        'entries': [
          {'text': 'word', 'audio': 'old-word'},
          {'text': 'sentence', 'audio': 'old-sentence'},
        ],
      },
      'proposed_entries': [
        {'text': 'word', 'audio': 'old-word'},
        {'text': 'sentence', 'audio': 'new-$id'},
      ],
    };
    adapter = _InboxAdapter(
      contributions: [
        audioEdit('c1'),
        audioEdit('c2'),
        audioEdit('c3'),
        {
          ..._row(id: 'add1', type: 'fact_add'),
          'proposed_entries': [
            {'text': 'new word', 'audio': 'new-add1'},
          ],
        },
        {
          ..._row(id: 'rep1', type: 'report'),
          'reported_fact': {
            'id': 'fact-1',
            'entries': [
              {'text': 'bad word', 'audio': 'old-rep1'},
            ],
          },
        },
      ],
    );
    networkDioClient.dio.httpClientAdapter = adapter;
    final controllers = <ContributionAudioController>[];
    var players = 0;

    await pumpInbox(
      tester,
      createAudioController: () {
        final c = ContributionAudioController(
          createPlayer: () => throw StateError('player ${++players}'),
        );
        controllers.add(c);
        return c;
      },
    );

    // 3 edits x (changed sentence: before + after), 1 added fact, 1 report.
    expect(find.byType(ContributionAudioButton), findsNWidgets(8));
    final buttons = tester.widgetList<ContributionAudioButton>(
      find.byType(ContributionAudioButton),
    );
    expect(buttons.map((b) => b.controller).toSet(), {controllers.single});
    expect(
      buttons.map((b) => b.url),
      contains('/api/decks/src-1/contributions/c2/media/new-c2'),
    );
    expect(players, 0);
  });

  group('fact edit diff', () {
    Map<String, dynamic> edit(
      String id,
      List<Map<String, dynamic>> before,
      List<Map<String, dynamic>> after, {
      List<Map<String, dynamic>> attachments = const [],
    }) => {
      ..._row(id: id, type: 'fact_edit'),
      'source_deck_id': 'src-1',
      'reported_fact': {'id': 'fact-1', 'entries': before},
      'proposed_entries': after,
      'media_attachments': attachments,
    };

    List<String> audioUrls(WidgetTester tester) => tester
        .widgetList<ContributionAudioButton>(
          find.byType(ContributionAudioButton),
        )
        .map((b) => b.url)
        .toList();

    testWidgets('shows only changed entries, labelled by field', (
      tester,
    ) async {
      adapter = _InboxAdapter(
        contributions: [
          edit(
            'c1',
            [
              {'text': 'cat', 'audio': 'a-word'},
              {'text': 'neko', 'audio': 'a-old'},
              {'text': 'unchanged note'},
              {'text': 'old example'},
            ],
            [
              {'text': 'cat', 'audio': 'a-word'},
              {'text': 'neko', 'audio': 'a-new'},
              {'text': 'unchanged note'},
              {'text': 'new example'},
            ],
          ),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester, fields: const ['Word', 'Reading']);

      expect(find.text('Word'), findsNothing);
      expect(find.text('cat'), findsNothing);
      expect(find.text('unchanged note'), findsNothing);
      expect(find.text('Reading'), findsOneWidget);
      expect(find.text('neko'), findsOneWidget);
      // Index 3 has no field name: falls back to its position.
      expect(find.text('#4'), findsOneWidget);
      expect(find.text('old example → new example'), findsOneWidget);
      // Only the entry whose audio changed gets clips.
      expect(audioUrls(tester), [
        '/api/media/a-old',
        '/api/decks/src-1/contributions/c1/media/a-new',
      ]);
    });

    testWidgets('added and removed entries diff against a dash', (
      tester,
    ) async {
      adapter = _InboxAdapter(
        contributions: [
          edit(
            'c1',
            [
              {'text': 'keep'},
            ],
            [
              {'text': 'keep'},
              {'text': 'added'},
            ],
          ),
          edit(
            'c2',
            [
              {'text': 'keep'},
              {'text': 'gone', 'audio': 'a-gone'},
            ],
            [
              {'text': 'keep'},
            ],
          ),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);

      expect(find.text('— → added'), findsOneWidget);
      expect(find.text('gone → —'), findsOneWidget);
      expect(audioUrls(tester), ['/api/media/a-gone']);
    });

    testWidgets('an audio attachment marks its entry changed', (tester) async {
      adapter = _InboxAdapter(
        contributions: [
          edit(
            'c1',
            [
              {'text': 'word', 'audio': 'same-id'},
            ],
            [
              {'text': 'word', 'audio': 'same-id'},
            ],
            attachments: [
              {
                'attachment_id': 'att1',
                'source_media_id': 'same-id',
                'references': [
                  {'entry_index': 0, 'field': 'audio'},
                ],
                'mime': 'audio/mpeg',
                'preview_path': '/preview/att1',
              },
            ],
          ),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);

      expect(find.text('Front'), findsOneWidget);
      expect(audioUrls(tester), ['/api/media/same-id', '/preview/att1']);
    });

    testWidgets('a new clip shows only Proposed; a json change is shown', (
      tester,
    ) async {
      adapter = _InboxAdapter(
        contributions: [
          edit(
            'c1',
            [
              {'text': 'cat'},
              {'text': 'note', 'json': 'j1', 'image': 'i1', 'video': 'v1'},
            ],
            [
              {'text': 'cat', 'audio': 'a-new'},
              {'text': 'note', 'json': 'j2', 'image': 'i2', 'video': 'v2'},
            ],
          ),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester, fields: const ['Word', 'Notes']);

      expect(find.text('Original'), findsNothing, reason: 'no clip to compare');
      expect(find.text('Proposed'), findsOneWidget);
      expect(audioUrls(tester), [
        '/api/decks/src-1/contributions/c1/media/a-new',
      ]);
      expect(find.text('Notes'), findsOneWidget);
      expect(find.text('Data changed'), findsOneWidget);
      expect(find.text('Image changed'), findsOneWidget);
      expect(find.text('Video changed'), findsOneWidget);
      expect(find.text('No changes to the current entry'), findsNothing);
    });

    testWidgets('an edit matching the source says there are no changes', (
      tester,
    ) async {
      adapter = _InboxAdapter(
        contributions: [
          edit(
            'c1',
            [
              {'text': 'same', 'audio': 'a1'},
            ],
            [
              {'text': ' same ', 'audio': 'a1'},
            ],
          ),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);

      expect(find.text('No changes to the current entry'), findsOneWidget);
      expect(find.byType(ContributionAudioButton), findsNothing);
    });

    testWidgets('renders ruby markup instead of raw brackets', (tester) async {
      adapter = _InboxAdapter(
        contributions: [
          edit(
            'c1',
            [
              {'text': '[[猫|ねこ]]'},
            ],
            [
              {'text': '[[猫|ネコ]]'},
            ],
          ),
          {
            ..._row(id: 'add1', type: 'fact_add'),
            'proposed_entries': [
              {'text': '[[犬|いぬ]]'},
            ],
          },
          {
            ..._row(id: 'rep1', type: 'report'),
            'reported_fact': {
              'id': 'fact-1',
              'entries': [
                {'text': '[[鳥|とり]]'},
              ],
            },
          },
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);

      expect(find.textContaining('[['), findsNothing);
      expect(find.text('猫'), findsNWidgets(2));
      expect(find.text('ねこ'), findsOneWidget);
      expect(find.text('ネコ'), findsOneWidget);
      expect(find.text('犬'), findsOneWidget);
      expect(find.text('いぬ'), findsOneWidget);
      expect(find.text('鳥'), findsOneWidget);
      expect(find.text('とり'), findsOneWidget);
    });
  });

  testWidgets('mic capture and list reloads stop inbox audio', (tester) async {
    adapter = _InboxAdapter(
      contributions: [_row(id: 'c1', type: 'fact_edit')],
    );
    networkDioClient.dio.httpClientAdapter = adapter;
    final audio = _StopCountingAudio();

    await pumpInbox(tester, createAudioController: () => audio);
    final afterFirstLoad = audio.stops;
    expect(afterFirstLoad, 1);

    final handoff = ProviderScope.containerOf(
      tester.element(find.byType(ContributionsInboxSheet)),
    ).read(cardAudioMicHandoffProvider.notifier);
    await handoff.pauseAllForMic();
    expect(audio.stops, afterFirstLoad + 1);

    await tester.tap(find.text('Accept').first);
    await tester.pumpAndSettle();
    expect(audio.stops, afterFirstLoad + 2);
    AppToast.dismiss();

    // Unmounting unregisters the sheet from the mic handoff.
    await tester.pumpWidget(const SizedBox());
    await handoff.pauseAllForMic();
    expect(audio.stops, afterFirstLoad + 2);
  });

  group('contributionCanAccept', () {
    test('rejects reports only', () {
      expect(
        contributionCanAccept(
          const DeckContribution(id: '1', type: 'fact_edit', status: 'open'),
        ),
        isTrue,
      );
      expect(
        contributionCanAccept(
          const DeckContribution(id: '2', type: 'report', status: 'open'),
        ),
        isFalse,
      );
    });
  });

  group('ContributionsInboxSheet', () {
    testWidgets('shows empty state when inbox has no open rows', (
      tester,
    ) async {
      adapter = _InboxAdapter(contributions: []);
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);

      expect(find.text('No open contributions'), findsOneWidget);
      expect(find.textContaining('Accept all'), findsNothing);
    });

    testWidgets('shows Accept all for accept-able rows and skips reports', (
      tester,
    ) async {
      adapter = _InboxAdapter(
        contributions: [
          _row(id: 'c1', type: 'fact_edit'),
          _row(id: 'c2', type: 'report'),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);

      expect(find.text('Accept all (1)'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('fact edit'), findsOneWidget);
      expect(find.text('report'), findsOneWidget);
    });

    testWidgets('localizes contribution types in the Chinese inbox', (
      tester,
    ) async {
      const labels = {
        'fact_edit': '词条修改',
        'fact_add': '新增词条',
        'fact_tag_update': '词条标签修改',
        'deck_tag_update': '卡组标签修改',
        'template_add': '新增模板',
        'field_rename': '列名修改',
        'description_edit': '简介修改',
        'report': '问题反馈',
        'qa_review': '内容核对',
        'unknown_type': '其他贡献',
      };
      adapter = _InboxAdapter(
        contributions: [
          for (final type in labels.keys) _row(id: type, type: type),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester, locale: const Locale('zh'));

      for (final label in labels.values) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('fact edit'), findsNothing);
      expect(find.text('unknown type'), findsNothing);
    });

    testWidgets('hides Accept all when only reports are open', (tester) async {
      adapter = _InboxAdapter(
        contributions: [_row(id: 'c2', type: 'report')],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);

      expect(find.textContaining('Accept all'), findsNothing);
      expect(find.text('Accept'), findsNothing);
      expect(find.text('Dismiss'), findsOneWidget);
    });

    testWidgets('Mark fixed resolves a report; edits do not offer it', (
      tester,
    ) async {
      adapter = _InboxAdapter(
        contributions: [
          _row(id: 'c1', type: 'fact_edit'),
          _row(id: 'c2', type: 'report'),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);
      expect(find.text('Mark fixed'), findsOneWidget);

      await tester.tap(find.text('Mark fixed'));
      await tester.pumpAndSettle();

      expect(adapter.patchBodies, hasLength(1));
      expect(jsonEncode(adapter.patchBodies.single), contains('resolved'));
      AppToast.dismiss();
    });

    testWidgets('Dismiss closes the row; there is no Resolve', (tester) async {
      adapter = _InboxAdapter(
        contributions: [_row(id: 'c1', type: 'fact_edit')],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);
      expect(find.text('Resolve'), findsNothing);

      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();

      expect(adapter.patchBodies, hasLength(1));
      expect(jsonEncode(adapter.patchBodies.single), contains('dismissed'));
      AppToast.dismiss();
    });

    testWidgets('report rows offer Edit Fact; other rows do not', (
      tester,
    ) async {
      adapter = _InboxAdapter(
        contributions: [
          _row(id: 'c1', type: 'fact_edit'),
          _row(id: 'c2', type: 'report'),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);

      expect(find.text('Edit Card'), findsOneWidget);
    });

    testWidgets('Edit Fact opens the fact editor sheet', (tester) async {
      adapter = _InboxAdapter(
        contributions: [_row(id: 'c2', type: 'report')],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);
      await tester.tap(find.text('Edit Card'));
      await tester.pumpAndSettle();

      expect(find.byType(FactEdit), findsOneWidget);
      final tags = tester
          .element(find.byType(FactEdit))
          .read<TagManagerCubit>();
      expect(tags.usedOn, 'fact');
      await tester.pumpAndSettle();
    });

    testWidgets('saving the fact edit resolves the report', (tester) async {
      adapter = _InboxAdapter(
        contributions: [_row(id: 'c2', type: 'report')],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);
      await tester.tap(find.text('Edit Card'));
      await tester.pumpAndSettle();
      final saved = tester.widget<FactEdit>(find.byType(FactEdit)).onSaved();
      await tester.pumpAndSettle();
      await saved;

      expect(adapter.patchBodies, hasLength(1));
      expect(jsonEncode(adapter.patchBodies.single), contains('resolved'));
      AppToast.dismiss();
    });

    test('contributionCanEditFact needs a report with a fact id', () {
      DeckContribution parse(Map<String, dynamic> json) =>
          DeckContribution.fromJson(json);

      expect(
        contributionCanEditFact(parse(_row(id: 'r', type: 'report'))),
        isTrue,
      );
      expect(
        contributionCanEditFact(
          parse({..._row(id: 'r', type: 'report'), 'fact_id': ''}),
        ),
        isFalse,
      );
      expect(
        contributionCanEditFact(parse(_row(id: 'e', type: 'fact_edit'))),
        isFalse,
      );
    });

    testWidgets('Accept all confirm cancel leaves rows unchanged', (
      tester,
    ) async {
      adapter = _InboxAdapter(
        contributions: [
          _row(id: 'c1', type: 'fact_edit'),
          _row(id: 'c2', type: 'fact_add'),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);
      await tester.tap(find.text('Accept all (2)'));
      await tester.pumpAndSettle();

      expect(find.text('Accept all?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(adapter.acceptedIds, isEmpty);
      expect(find.text('Accept all (2)'), findsOneWidget);
    });

    testWidgets('Accept all accepts every accept-able row', (tester) async {
      adapter = _InboxAdapter(
        contributions: [
          _row(id: 'c1', type: 'fact_edit'),
          _row(id: 'c2', type: 'fact_add'),
          _row(id: 'c3', type: 'report'),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);
      await tester.tap(find.text('Accept all (2)'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Accept'),
        ),
      );
      await tester.pumpAndSettle();

      expect(adapter.acceptedIds, ['c1', 'c2']);
      expect(find.text('Accepted 2 contributions'), findsOneWidget);
      expect(find.text('Accept all'), findsNothing);
      expect(find.text('report'), findsOneWidget);
      AppToast.dismiss();
    });

    testWidgets('Accept all shows progress while it runs', (tester) async {
      final hold = Completer<void>();
      adapter = _InboxAdapter(
        contributions: [
          _row(id: 'c1', type: 'fact_edit'),
          _row(id: 'c2', type: 'fact_add'),
        ],
      )..acceptHold = hold.future;
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);
      expect(find.textContaining('Accepting'), findsNothing);
      await tester.tap(find.text('Accept all (2)'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Accept'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Accepting 0 of 2…'), findsOneWidget);

      hold.complete();
      await tester.pumpAndSettle();
      expect(adapter.acceptedIds, ['c1', 'c2']);
      expect(find.textContaining('Accepting'), findsNothing);
      AppToast.dismiss();
    });

    testWidgets('Accept all reports partial failures', (tester) async {
      adapter = _InboxAdapter(
        contributions: [
          _row(id: 'c1', type: 'fact_edit'),
          _row(id: 'c2', type: 'fact_add'),
        ],
        failIds: {'c2'},
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);
      await tester.tap(find.text('Accept all (2)'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Accept'),
        ),
      );
      await tester.pumpAndSettle();

      expect(adapter.acceptedIds, ['c1']);
      expect(find.text('Accepted 1; 1 failed'), findsOneWidget);
      AppToast.dismiss();
    });

    testWidgets('Accept all shows error when every accept fails', (
      tester,
    ) async {
      adapter = _InboxAdapter(
        contributions: [_row(id: 'c1', type: 'fact_edit')],
        failIds: {'c1'},
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);
      await tester.tap(find.text('Accept all (1)'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Accept'),
        ),
      );
      await tester.pumpAndSettle();

      expect(adapter.acceptedIds, isEmpty);
      expect(find.textContaining('accept failed'), findsOneWidget);
      expect(find.text('Accept all (1)'), findsOneWidget);
      AppToast.dismiss();
    });

    testWidgets('single Accept still works one-by-one', (tester) async {
      adapter = _InboxAdapter(
        contributions: [
          _row(id: 'c1', type: 'fact_edit'),
          _row(id: 'c2', type: 'fact_add'),
        ],
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      await pumpInbox(tester);
      await tester.tap(find.text('Accept').first);
      await tester.pumpAndSettle();

      expect(adapter.acceptedIds, ['c1']);
      expect(find.text('Contribution accepted'), findsOneWidget);
      expect(find.text('Accept all (1)'), findsOneWidget);
      AppToast.dismiss();
    });

    group('qa_review', () {
      Map<String, dynamic> qaRow() => {
        'contribution_id': 'qa1',
        'type': 'qa_review',
        'status': 'open',
        'reporter': 'bob',
        'qa_review': {'facts': 2, 'aspects': 4},
      };

      final previewData = {
        'summary': {'ready': 1, 'changed': 1, 'verified': 0, 'removed': 1},
        'facts': [
          {
            'fact_id': 'fa',
            'preview': 'Apple',
            'aspects': [
              {'entry': 0, 'aspect': 'text', 'status': 'ready'},
              {'entry': 1, 'aspect': 'audio', 'status': 'changed'},
            ],
          },
          {
            'fact_id': 'fb',
            'preview': '',
            'aspects': [
              {'entry': 0, 'aspect': 'text', 'status': 'removed'},
            ],
          },
        ],
      };

      testWidgets('shows the summary and signs off on accept', (tester) async {
        adapter = _InboxAdapter(
          contributions: [qaRow()],
          acceptExtras: {
            'qa1': {
              'type': 'qa_review',
              'qa_review': {
                'facts': 2,
                'aspects': 4,
                'signed_aspects': 3,
                'skipped_aspects': 1,
              },
            },
          },
        );
        networkDioClient.dio.httpClientAdapter = adapter;

        await pumpInbox(tester);
        expect(find.text('QA review'), findsOneWidget);
        expect(find.text('Verified 2 entries (4 checks)'), findsOneWidget);

        await tester.tap(find.text('Accept'));
        await tester.pumpAndSettle();
        expect(adapter.acceptedIds, ['qa1']);
        expect(find.text('Signed off 3 checks'), findsOneWidget);
        AppToast.dismiss();
      });

      testWidgets('Review checks lists each field status', (tester) async {
        adapter = _InboxAdapter(contributions: [qaRow()], preview: previewData);
        networkDioClient.dio.httpClientAdapter = adapter;

        await pumpInbox(tester);
        await tester.tap(find.text('Review checks'));
        await tester.pumpAndSettle();

        expect(find.text('1 of 3 checks ready to sign off'), findsOneWidget);
        expect(find.text('Apple'), findsOneWidget);
        expect(find.text('Front · text — Ready'), findsOneWidget);
        expect(find.text('#2 · audio — Changed since'), findsOneWidget);
        expect(find.text('fb'), findsOneWidget, reason: 'removed fact by id');
        expect(find.text('Front · text — Entry removed'), findsOneWidget);
      });

      testWidgets('preview failure offers retry', (tester) async {
        adapter = _InboxAdapter(contributions: [qaRow()]);
        networkDioClient.dio.httpClientAdapter = adapter;

        await pumpInbox(tester);
        await tester.tap(find.text('Review checks'));
        await tester.pumpAndSettle();
        expect(find.text('Retry'), findsOneWidget);

        adapter.preview = {
          'summary': {'verified': 2},
          'facts': [
            {
              'fact_id': 'fa',
              'preview': 'Apple',
              'aspects': [
                {'entry': 0, 'aspect': 'text', 'status': 'verified'},
              ],
            },
          ],
        };
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        expect(find.text('0 of 2 checks ready to sign off'), findsOneWidget);
        expect(find.text('Front · text — Already verified'), findsOneWidget);
      });

      testWidgets('an empty request says so', (tester) async {
        adapter = _InboxAdapter(
          contributions: [qaRow()],
          preview: {'summary': <String, dynamic>{}, 'facts': <dynamic>[]},
        );
        networkDioClient.dio.httpClientAdapter = adapter;

        await pumpInbox(tester);
        await tester.tap(find.text('Review checks'));
        await tester.pumpAndSettle();
        expect(find.text('No checks in this request.'), findsOneWidget);
      });
    });
  });
}
