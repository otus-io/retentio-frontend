import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/features/tags/deck_tag_cubit.dart';
import 'package:retentio/features/tags/fact_tag_cubit.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/services/apis/tag_service.dart';

import '../../helpers/fake_deck_study_bloc.dart';
import '../../helpers/test_wrapper.dart';

const _idOrder = [
  Tag(id: 'a', name: 'Lesson 10', description: ''),
  Tag(id: 'b', name: 'Lesson 2', description: ''),
  Tag(id: 'c', name: 'Lesson 1', description: ''),
];
const _displayOrder = ['Lesson 1', 'Lesson 2', 'Lesson 10'];

/// Answers every tag list request in id order, like `GET /api/tags`.
class _TagsById extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) =>
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {
            'code': 0,
            'msg': 'ok',
            'data': {
              'tags': [for (final tag in _idOrder) tag.toJson()],
            },
          },
        ),
      );
}

List<String> _names(List<Tag> tags) => [for (final tag in tags) tag.name];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await setupTestEnvironment();
    final interceptor = _TagsById();
    networkDioClient.dio.interceptors.add(interceptor);
    addTearDown(() {
      networkDioClient.dio.interceptors.remove(interceptor);
      tearDownTestEnvironment();
    });
  });

  test('the tag list for pickers and the tags screen', () async {
    expect(_names(await TagService.of.getTags()), _displayOrder);
  });

  test('the tags of a deck', () async {
    final cubit = DeckTagCubit(deckId: 'd1');
    addTearDown(cubit.close);
    await cubit.loadTags();
    expect(_names(cubit.state.tags), _displayOrder);
  });

  test('the tags of a fact', () async {
    final cubit = FactTagCubit(deckId: 'd1', factId: 'f1');
    addTearDown(cubit.close);
    await cubit.loadTags();
    expect(_names(cubit.state.tags), _displayOrder);
  });

  test('the study filter, also for tags cached by id for offline', () async {
    final harness = FakeDeckStudyBlocHarness(deckId: 'd1', deckTags: _idOrder);
    addTearDown(harness.dispose);
    await pumpEventQueue();
    expect(_names(harness.bloc.state.deckTags), _displayOrder);
  });
}
