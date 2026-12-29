import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/features/deck_study/data/repositories/deck_study_legacy_service_repository.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/services/apis/card_service.dart';

import '../helpers/card_test_samples.dart';

class _Adapter implements HttpClientAdapter {
  int status = 200;
  Map<String, dynamic> body = {};
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Adapter adapter;
  final repository = DeckStudyLegacyServiceRepository(
    getCardsStatsFn: (_, {tagId}) async =>
        const DeckCardsStats(totalCards: 9, dueCards: 5),
  );

  setUp(() {
    networkDioClient.configure(baseUrl: 'http://localhost');
    networkDioClient.dio.httpClientAdapter = adapter = _Adapter();
  });

  final card = sampleCardDetail().toJson();
  final suggestedMeta = {
    'msg': 'ok',
    'latest_review': 1765360800,
    'postpone_suggested': true,
    'days_away': 10,
  };

  for (final (name, data, tagId) in [
    ('with a card', card, null),
    ('without a card', {'card': <dynamic>[]}, null),
    ('without a card for a tag', {'card': <dynamic>[]}, 't1'),
  ]) {
    test('the next card $name carries the postpone fields', () async {
      adapter.body = {'data': data, 'meta': suggestedMeta};

      final result = await repository.loadNextDueCard(
        deckId: 'd1',
        tagId: tagId,
      );

      expect(result.latestReview, 1765360800);
      expect(result.postponeSuggested, isTrue);
    });
  }

  test('a card response without postpone fields suggests nothing', () async {
    for (final meta in [
      null,
      {'msg': 'ok'},
    ]) {
      adapter.body = {'data': card, 'meta': ?meta};

      final result = await repository.loadNextDueCard(deckId: 'd1');

      expect(result.cardDetail, isNotNull);
      expect(result.latestReview, isNull);
      expect(result.postponeSuggested, isFalse);
    }
  });

  test('asks for a study mode and reads what is left', () async {
    adapter.body = {
      'data': {'card': <dynamic>[]},
      'meta': {
        'msg': 'No cards due',
        'more': {
          'unseen': 34,
          'ahead': 12,
          'seen': 30,
          'deck_due': 45,
          'deck_unseen': 84,
          'next_due_in': 480,
        },
      },
    };
    const more = StudyMore(
      unseen: 34,
      ahead: 12,
      seen: 30,
      deckDue: 45,
      deckUnseen: 84,
      nextDueIn: 480,
    );

    final tagged = await repository.loadNextDueCard(
      deckId: 'd1',
      tagId: 't1',
      mode: StudyMode.due,
    );
    expect(adapter.last!.queryParameters, {'tag_id': 't1', 'mode': 'due'});
    expect(tagged.more, more);

    final deck = await repository.loadNextDueCard(
      deckId: 'd1',
      mode: StudyMode.unseen,
    );
    expect(adapter.last!.queryParameters, {'mode': 'unseen'});
    expect(deck.more, more);
    expect(await repository.savedDeckTags('d1'), isEmpty);

    adapter.body = {
      'data': {'card': <dynamic>[]},
      'meta': {'msg': 'No cards found', 'more': <String, dynamic>{}},
    };
    final partial = await repository.loadNextDueCard(deckId: 'd1');
    expect(partial.more!.unseen, 0);
  });

  test('loads the preview, or null on an error', () async {
    adapter.body = {
      'data': {
        'latest_review': 1765360800,
        'step_hours': 12,
        'break_steps': 1,
        'max_steps': 1,
        'options': [
          {'due_reviews': 30, 'due_new': 0, 'oldest_due_days': 4},
          {'due_reviews': 10, 'due_new': 0, 'oldest_due_days': 3},
        ],
      },
      'meta': {'msg': 'ok'},
    };
    final preview = await repository.loadPostponePreview('d1');
    expect(adapter.last!.method, 'GET');
    expect(adapter.last!.path, '/api/decks/d1/postpone');
    expect(preview!.maxSteps, 1);

    adapter
      ..status = 500
      ..body = {
        'meta': {'msg': 'Error retrieving cards'},
      };
    expect(await repository.loadPostponePreview('d1'), isNull);
  });

  test('sends steps with the latest review and maps the answer', () async {
    Future<PostponeOutcome> send(int status) {
      adapter
        ..status = status
        ..body = status == 200
            ? {
                'data': {'steps': 4, 'now': 1765540800},
                'meta': {'msg': 'Reviews postponed successfully'},
              }
            : {
                'meta': {'msg': 'error'},
              };
      return repository.postpone(
        deckId: 'd1',
        steps: 4,
        latestReview: 1765360800,
        queueStart: 1765368000,
      );
    }

    expect(await send(200), PostponeOutcome.applied);
    expect(adapter.last!.method, 'POST');
    expect(adapter.last!.path, '/api/decks/d1/postpone');
    expect(adapter.last!.data, {
      'steps': 4,
      'latest_review': 1765360800,
      'queue_start': 1765368000,
    });
    await repository.postpone(
      deckId: 'd1',
      steps: 4,
      latestReview: null,
      queueStart: 1765368000,
    );
    expect(adapter.last!.data, {'steps': 4, 'queue_start': 1765368000});
    expect(await send(409), PostponeOutcome.conflict);
    expect(await send(400), PostponeOutcome.conflict);
    expect(await send(500), PostponeOutcome.failed);
  });

  test('a failed tag request is not a deck without tags', () async {
    Future<Object?> load() => repository.loadDeckTags(deckId: 'd1');
    // The API sends no tags as null.
    adapter.body = {
      'data': {'tags': null},
      'meta': {'msg': 'ok'},
    };
    expect(await load(), isEmpty);

    adapter.body = {'data': null};
    await expectLater(load(), throwsStateError);

    adapter
      ..status = 500
      ..body = {
        'meta': {'msg': 'Error retrieving tags'},
      };
    await expectLater(load(), throwsA(isA<DioException>()));
  });
}
