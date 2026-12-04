import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/features/discovery/bloc/discovery_list_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/test_wrapper.dart';

/// Answers the catalog detail of two favorited decks; only src-1's author has
/// a display name.
class _CatalogApi extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final id = options.uri.pathSegments.last;
    handler.resolve(
      Response(
        requestOptions: options,
        statusCode: 200,
        data: {
          'code': 0,
          'msg': 'ok',
          'data': {
            'id': id,
            'name': 'Deck $id',
            'owner': id == 'src-1' ? 'alice' : 'bob',
            if (id == 'src-1') 'owner_display_name': 'Sensei Kim',
            'published_version': 1,
            'fact_count': 1,
          },
        },
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await setupTestEnvironment();
    SharedPreferences.setMockInitialValues({
      'discovery_favorite_ids': '["src-1","src-2"]',
    });
    networkDioClient.dio.interceptors.add(_CatalogApi());
  });

  tearDown(() {
    networkDioClient.dio.interceptors.clear();
    tearDownTestEnvironment();
  });

  test('favorites search matches the author display name', () async {
    final cubit = DiscoveryListCubit();
    addTearDown(cubit.close);
    await cubit.setFilter(DiscoveryFilter.favorites);
    expect(cubit.state.decks.map((d) => d.id), ['src-1', 'src-2']);

    cubit.search('sensei');
    await Future<void>.delayed(const Duration(milliseconds: 400));

    expect(cubit.state.decks.map((d) => d.id), ['src-1']);
  });
}
