import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/screen/qa/qa_share_with_author.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_qa_api_adapter.dart';

void main() {
  late FakeQaApiAdapter adapter;

  Future<List<String>> pending() async =>
      (await SharedPreferences.getInstance()).getStringList(
        'qa_share_pending_decks',
      ) ??
      const [];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ApiService.clearToken();
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
    adapter = FakeQaApiAdapter(
      factIds: const ['fact-1'],
      qualityByFactId: {
        'fact-1': {
          '0': {
            'text': {'score': 10, 'model': 'human'},
          },
        },
      },
      verifiedFactIds: const {'fact-1'},
    );
    networkDioClient.dio.httpClientAdapter = adapter;
  });

  test('marking twice keeps one pending entry per deck', () async {
    await markQaSharePending('imp-1');
    await markQaSharePending('imp-1');
    await markQaSharePending('imp-2');
    expect(await pending(), ['imp-1', 'imp-2']);
  });

  test(
    'a successful send clears the pending mark, even without a context',
    () async {
      await markQaSharePending('imp-1');
      await shareQaSignOffsWithAuthor(null, 'imp-1', announce: true);
      expect(adapter.qaReviewPosts, 1);
      expect(await pending(), isEmpty);
    },
  );

  test(
    'nothing to review clears it; other failures keep it for a retry',
    () async {
      await markQaSharePending('imp-1');
      adapter.qaReviewError = 'boom';
      await shareQaSignOffsWithAuthor(null, 'imp-1', announce: false);
      expect(await pending(), ['imp-1']);

      adapter.qaReviewError = 'nothing to review';
      await shareQaSignOffsWithAuthor(null, 'imp-1', announce: false);
      expect(await pending(), isEmpty);
    },
  );

  test('a pending send happens only for a pending deck', () async {
    await sharePendingQaSignOffs('imp-1');
    expect(adapter.qaReviewPosts, 0);

    await markQaSharePending('imp-1');
    await sharePendingQaSignOffs('imp-1');
    expect(adapter.qaReviewPosts, 1);
    expect(await pending(), isEmpty);
  });

  test('a launch retry sends every pending deck', () async {
    await markQaSharePending('imp-1');
    await markQaSharePending('imp-2');
    await shareAllPendingQaSignOffs();
    expect(adapter.qaReviewPosts, 2);
    expect(await pending(), isEmpty);
  });
}
