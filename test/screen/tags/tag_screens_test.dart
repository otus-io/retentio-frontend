import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/screen/tags/tag_facts_screen.dart';
import 'package:retentio/screen/tags/tags_screen.dart';

import '../../helpers/test_wrapper.dart';

const _tag = Tag(id: 't1', name: 'verbs', description: 'Action words');

class _FakeTagAdapter implements HttpClientAdapter {
  List<Map<String, dynamic>> tags = [];
  List<Map<String, dynamic>> refs = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    final Object data;
    if (path.endsWith('/tags')) {
      data = {'tags': tags};
    } else if (path.endsWith('/tags/t1/facts')) {
      data = {'facts': refs};
    } else {
      data = {
        'fact': {
          'id': 'f1',
          'fields': ['Word'],
          'entries': [
            {'text': 'run'},
          ],
        },
      };
    }
    return ResponseBody.fromString(
      jsonEncode({'code': 0, 'msg': 'ok', 'data': data}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _FakeTagAdapter adapter;

  setUp(() async {
    await setupTestEnvironment();
    adapter = _FakeTagAdapter();
    networkDioClient.dio.httpClientAdapter = adapter;
  });
  tearDown(tearDownTestEnvironment);

  Future<AppLocalizations> pump(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(buildTestableWidget(screen));
    await tester.pumpAndSettle();
    return AppLocalizations.of(tester.element(find.byType(Scaffold).first))!;
  }

  void expectMuted(WidgetTester tester, String text) {
    final finder = find.text(text);
    final scheme = Theme.of(tester.element(finder)).colorScheme;
    expect(tester.widget<Text>(finder).style?.color, scheme.onSurfaceVariant);
  }

  testWidgets('tags screen mutes the empty message', (tester) async {
    final loc = await pump(tester, const TagsScreen());
    expectMuted(tester, loc.noTags);
  });

  testWidgets('tags screen mutes tag details and the no-match message', (
    tester,
  ) async {
    adapter.tags = [
      {
        'id': 't1',
        'name': 'verbs',
        'description': 'Action words',
        'deck_count': 1,
        'fact_count': 2,
      },
    ];
    final loc = await pump(tester, const TagsScreen());
    expectMuted(tester, loc.tagUsageCounts(1, 2));
    expectMuted(tester, 'Action words');
    final menuIcon = find.byIcon(LucideIcons.ellipsis);
    expect(
      tester.widget<Icon>(menuIcon).color,
      Theme.of(tester.element(menuIcon)).colorScheme.onSurfaceVariant,
    );

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expectMuted(tester, loc.tagPickerNoMatch('zzz'));
  });

  testWidgets('tag facts screen mutes the description and empty message', (
    tester,
  ) async {
    final loc = await pump(tester, const TagFactsScreen(tag: _tag));
    expectMuted(tester, 'Action words');
    expectMuted(tester, loc.noFactsInTag);
  });

  testWidgets('tag facts screen mutes the fact reference and field label', (
    tester,
  ) async {
    adapter.refs = [
      {'deck_id': 'd1', 'fact_id': 'f1'},
    ];
    final loc = await pump(tester, const TagFactsScreen(tag: _tag));
    expectMuted(tester, loc.tagFactRefLabel('d1', 'f1'));
    expectMuted(tester, 'Word');
  });
}
