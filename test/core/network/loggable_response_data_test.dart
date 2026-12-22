import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/dio_error_log.dart';

void main() {
  test('cuts long lists at any depth and keeps the rest', () {
    final data = {
      'meta': {'msg': 'ok'},
      'data': {
        'cards': [
          for (var i = 0; i < 100; i++)
            {
              'id': i,
              'template': [1, 2, 3, 4],
            },
        ],
      },
    };

    final logged = loggableResponseData(data) as Map;

    expect(logged['meta'], {'msg': 'ok'});
    final cards = (logged['data'] as Map)['cards'] as List;
    expect(cards.length, 4);
    expect(cards.first, {
      'id': 0,
      'template': [1, 2, 3, '... 1 more'],
    });
    expect(cards.last, '... 97 more');
    // The response the app reads is left whole.
    expect((data['data'] as Map)['cards'], hasLength(100));
  });

  test('leaves short lists and scalars alone', () {
    expect(loggableResponseData([1, 2, 3]), [1, 2, 3]);
    expect(loggableResponseData({'n': null}), {'n': null});
  });
}
