import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/screen/qa/qa_column_prefs.dart';
import 'package:retentio/screen/qa/qa_mode_cubit.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_qa_api_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeQaApiAdapter adapter;

  FakeQaApiAdapter buildAdapter({
    List<String> factIds = const ['fact-1', 'fact-2'],
    Map<String, Map<String, dynamic>> qualityByFactId = const {},
    Map<String, Map<String, int>> mediaVersionsByFactId = const {},
    Map<String, dynamic>? stats,
    bool qualityPutFails = false,
    bool contributionFails = false,
    bool factIdsFails = false,
    Set<String> verifiedFactIds = const {},
  }) {
    adapter = FakeQaApiAdapter(
      factIds: factIds,
      entriesByFactId: {
        'fact-1': [
          {'text': 'headword', 'audio': 'aud-1'},
          {'text': 'meaning'},
        ],
        'fact-2': [
          {'text': 'second'},
        ],
        'fact-3': [
          {'text': 'third'},
        ],
      },
      qualityByFactId: qualityByFactId,
      mediaVersionsByFactId: mediaVersionsByFactId,
      stats: stats,
      qualityPutFails: qualityPutFails,
      contributionFails: contributionFails,
      factIdsFails: factIdsFails,
      verifiedFactIds: verifiedFactIds,
    );
    networkDioClient.dio.httpClientAdapter = adapter;
    return adapter;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ApiService.clearToken();
    networkDioClient.configure(
      baseUrl: 'http://localhost',
      options: BaseOptions(),
    );
    buildAdapter();
  });

  Future<void> startWalk(
    QaModeCubit cubit, {
    Set<int> columns = const {0, 1},
  }) => cubit.startWalk(columns);

  group('facts covered by someone else meanwhile', () {
    QaModeCubit threeFacts() {
      buildAdapter(factIds: const ['fact-1', 'fact-2', 'fact-3']);
      return QaModeCubit(
        deckId: 'deck-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
    }

    test('skip jumps past them and counts them as verified', () async {
      final cubit = threeFacts();
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      final before = cubit.state.verifiedFactCount;

      adapter.verifiedFactIds.add('fact-2');
      await cubit.skip();

      expect(cubit.state.factId, 'fact-3');
      expect(cubit.state.coveredFactIds, {'fact-2'});
      expect(cubit.state.verifiedFactCount, before + 1);
      expect(cubit.state.busy, isFalse);
    });

    test('next finishes the walk when the rest is covered', () async {
      final cubit = threeFacts();
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      adapter.verifiedFactIds.addAll({'fact-2', 'fact-3'});

      cubit.toggleColumn(0);
      expect(await cubit.next(), isNull);

      expect(cubit.state.walkComplete, isTrue);
      expect(cubit.state.coveredFactIds, {'fact-2', 'fact-3'});
      expect(cubit.state.signedOffFactIds, {'fact-1'});
    });

    test('nothing is skipped when the fresh list cannot load', () async {
      final cubit = threeFacts();
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      adapter
        ..verifiedFactIds.add('fact-2')
        ..factIdsFails = true;

      await cubit.skip();
      expect(cubit.state.factId, 'fact-2');
      expect(cubit.state.coveredFactIds, isEmpty);
    });

    test('skip finishes the walk when the rest is covered', () async {
      final cubit = threeFacts();
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      adapter.verifiedFactIds.addAll({'fact-2', 'fact-3'});

      await cubit.skip();
      expect(cubit.state.walkComplete, isTrue);
      expect(cubit.state.factId, 'fact-1');
    });

    test('a covered fact signed off later counts once', () async {
      final cubit = threeFacts();
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      final before = cubit.state.verifiedFactCount;
      adapter.verifiedFactIds.add('fact-2');
      await cubit.skip();
      await cubit.prev();
      await cubit.goTo(1);

      cubit.toggleColumn(0);
      await cubit.verify();
      expect(cubit.state.verifiedFactCount, before + 1);
    });

    test('a dismissed cover makes the fact open again', () async {
      final cubit = threeFacts();
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      adapter.verifiedFactIds.add('fact-2');
      await cubit.skip();
      expect(cubit.state.coveredFactIds, {'fact-2'});

      adapter.verifiedFactIds.remove('fact-2');
      await cubit.goTo(0);
      await cubit.skip();
      expect(cubit.state.factId, 'fact-2');
      expect(cubit.state.coveredFactIds, isEmpty);
    });

    test('an unreadable fresh list skips nothing and frees the walk', () async {
      final cubit = threeFacts();
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      adapter
        ..verifiedFactIds.add('fact-2')
        ..factIdsMalformed = true;

      await cubit.skip();
      expect(cubit.state.factId, 'fact-2');
      expect(cubit.state.busy, isFalse);
    });

    test('closing during the fresh list read stops quietly', () async {
      final cubit = threeFacts();
      await startWalk(cubit, columns: {0});
      final skipping = cubit.skip();
      await cubit.close();
      await skipping;
      expect(cubit.isClosed, isTrue);
    });

    test('skip on the last fact does nothing', () async {
      final cubit = threeFacts();
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      await cubit.goTo(2);
      final requests = adapter.factIdsRequestCount;

      await cubit.skip();
      expect(cubit.state.factId, 'fact-3');
      expect(adapter.factIdsRequestCount, requests);
    });
  });

  group('startWalk', () {
    test('a fact signed off in one column stays queued for another', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit, columns: {0});
      final first = cubit.state.factId;
      cubit.toggleColumn(0);
      expect(await cubit.verify(), isNull);

      await startWalk(cubit, columns: {0});
      expect(cubit.state.factIds, isNot(contains(first)));
      await startWalk(cubit, columns: {1});
      expect(cubit.state.factIds, contains(first));
      await cubit.close();
    });

    test('loads the first fact and deck counters', () async {
      buildAdapter(stats: {'verified_aspects': 2, 'total_aspects': 6});
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );

      await startWalk(cubit);

      expect(cubit.state.loading, isFalse);
      expect(cubit.state.factIds, ['fact-1', 'fact-2']);
      expect(cubit.state.entries, hasLength(2));
      expect(cubit.state.stats?.verifiedAspects, 2);
      expect(cubit.state.hasPrev, isFalse);
      expect(cubit.state.hasNext, isTrue);
      expect(cubit.state.factLoadFailed, isFalse);
      await cubit.close();
    });

    test('walks only facts still unverified in the selected columns', () async {
      buildAdapter(verifiedFactIds: {'fact-1'});
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );

      await cubit.startWalk({1, 0});

      expect(adapter.unverifiedColumnsQueries, ['0,1']);
      expect(cubit.state.factIds, ['fact-2']);
      expect(cubit.state.index, 0);
      expect(cubit.state.entries.first.text, 'second');
      expect(cubit.state.hasPrev, isFalse);
      await cubit.close();
    });

    test('shows walk complete when nothing is left to verify', () async {
      buildAdapter(
        verifiedFactIds: {'fact-1', 'fact-2'},
        stats: {'verified_aspects': 4, 'total_aspects': 4},
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );

      await startWalk(cubit);

      expect(cubit.state.walkComplete, isTrue);
      expect(cubit.state.pickingColumns, isFalse);
      expect(cubit.state.loading, isFalse);
      expect(cubit.state.fact, isNull);
      await cubit.close();
    });

    test('a deck with nothing to verify is empty, not complete', () async {
      buildAdapter(
        factIds: const [],
        stats: {'verified_aspects': 0, 'total_aspects': 0},
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );

      await startWalk(cubit);

      expect(cubit.state.walkComplete, isFalse);
      expect(cubit.state.factIds, isEmpty);
      await cubit.close();
    });

    test('pre-checks columns already signed off', () async {
      buildAdapter(
        qualityByFactId: {
          'fact-1': {
            '0': {
              'text': {'score': 10, 'model': 'human', 'by': 'alice'},
              'audio': {'score': 10, 'model': 'human', 'by': 'bob'},
            },
            '1': {
              'text': {'score': 3, 'model': 'claude'},
            },
          },
        },
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
        signer: 'bob',
      );

      await startWalk(cubit);

      expect(cubit.state.checkedIndexes, <int>{0});
      expect(cubit.state.canVerify, isFalse);

      // Unchecking withdraws only the caller's own sign-off; alice keeps hers.
      cubit.toggleColumn(0);
      cubit.toggleColumn(1);
      expect(cubit.pendingPutEntries(), {
        '0': {
          'text': {'score': 10, 'model': 'human', 'by': 'alice'},
        },
        '1': {
          'text': {'score': 10, 'model': 'human'},
        },
      });
      await cubit.close();
    });

    test('loads every id before painting the first fact', () async {
      final ids = [for (var i = 0; i < 450; i++) 'fact-$i'];
      adapter = FakeQaApiAdapter(
        factIds: ids,
        entriesByFactId: {
          for (final id in ids)
            id: [
              {'text': id},
            ],
        },
      );
      networkDioClient.dio.httpClientAdapter = adapter;
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );

      await startWalk(cubit);

      expect(cubit.state.factIds, hasLength(450));
      expect(adapter.factIdsRequestCount, 1);
      expect(cubit.state.entries.first.text, 'fact-0');
      await cubit.close();
    });

    test('loads snapshot media_versions for the current fact', () async {
      buildAdapter(
        mediaVersionsByFactId: {
          'fact-1': {'aud-1': 1},
        },
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );

      await startWalk(cubit);

      expect(cubit.state.mediaVersions, {'aud-1': 1});
      await cubit.close();
    });

    test('stays empty when the deck has no facts', () async {
      buildAdapter(factIds: const []);
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );

      await startWalk(cubit);

      expect(cubit.state.loading, isFalse);
      expect(cubit.state.factIds, isEmpty);
      expect(cubit.state.factLoadFailed, isFalse);
      await cubit.close();
    });

    test('flags a fact list that cannot be loaded, not complete', () async {
      buildAdapter(factIdsFails: true);
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );

      await startWalk(cubit);

      expect(cubit.state.factIdsLoadFailed, isTrue);
      expect(cubit.state.walkComplete, isFalse);
      expect(cubit.state.loading, isFalse);
      expect(cubit.state.factIds, isEmpty);
      expect(adapter.statsRequestCount, 0);
      await cubit.close();
    });

    test('a new walk clears an earlier fact list failure', () async {
      buildAdapter(factIdsFails: true);
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      adapter.factIdsFails = false;

      cubit.reopenColumnPicker();
      await startWalk(cubit);

      expect(cubit.state.factIdsLoadFailed, isFalse);
      expect(cubit.state.factIds, ['fact-1', 'fact-2']);
      await cubit.close();
    });

    test(
      'a load for an abandoned walk does not overwrite the picker',
      () async {
        final cubit = QaModeCubit(
          deckId: 'imp-1',
          deckFieldCount: 2,
          isOnline: () async => true,
        );
        final hold = Completer<void>();
        adapter.statsHold = hold.future;
        final walk = startWalk(cubit);
        await adapter.waitUntilStatsHold;

        cubit.reopenColumnPicker();
        hold.complete();
        await walk;

        expect(cubit.state.pickingColumns, isTrue);
        expect(cubit.state.fact, isNull, reason: 'stale walk loaded no fact');
        await cubit.close();
      },
    );

    test('a fact load for an abandoned walk is not emitted', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      final hold = Completer<void>();
      adapter.qualityGetHold = hold.future;
      final walk = startWalk(cubit);
      await adapter.waitUntilQualityGetHold;

      cubit.reopenColumnPicker();
      hold.complete();
      await walk;

      expect(cubit.state.pickingColumns, isTrue);
      expect(cubit.state.fact, isNull, reason: 'stale fact load dropped');
      await cubit.close();
    });

    test('an empty list without stats is a load failure, not done', () async {
      buildAdapter(factIds: const []);
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );

      await startWalk(cubit);

      expect(cubit.state.factIdsLoadFailed, isTrue);
      expect(cubit.state.walkComplete, isFalse);
      expect(cubit.state.loading, isFalse);
      await cubit.close();
    });

    test('a fact without quality does not inherit the previous one', () async {
      buildAdapter(
        qualityByFactId: {
          'fact-1': {
            '0': {
              'text': {'score': 10, 'model': 'human', 'by': 'bob'},
            },
          },
        },
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit, columns: const {1});
      expect(cubit.state.quality, isNotNull);

      await cubit.goTo(1);

      expect(cubit.state.factId, 'fact-2');
      expect(cubit.state.quality, isNull);
      expect(
        cubit.pendingPutEntries(),
        isEmpty,
        reason: "fact-1's sign-off must not be merged into fact-2",
      );
      await cubit.close();
    });

    test('a failed load after moving on shows the error', () async {
      buildAdapter(factIds: const ['fact-1', 'missing']);
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      expect(cubit.state.fact, isNotNull);

      await cubit.goTo(1);

      expect(cubit.state.fact, isNull, reason: 'no stale fact-1 under missing');
      expect(cubit.state.factLoadFailed, isTrue);
      await cubit.close();
    });

    test('reports each successful sign-off, not failed ones', () async {
      var signOffs = 0;
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
        onSignedOff: () => signOffs++,
      );
      await startWalk(cubit);
      cubit.toggleColumn(0);
      adapter.qualityPutFails = true;
      expect(await cubit.verify(), isNotNull);
      expect(signOffs, 0);

      adapter.qualityPutFails = false;
      expect(await cubit.verify(), isNull, reason: 'column stays checked');
      expect(signOffs, 1);
      await cubit.close();
    });

    test('flags a fact that cannot be loaded', () async {
      buildAdapter(factIds: const ['missing']);
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );

      await startWalk(cubit);

      expect(cubit.state.factLoadFailed, isTrue);
      expect(cubit.state.canVerify, isFalse);
      await cubit.close();
    });
  });

  group('columns already signed off', () {
    Map<String, dynamic> signedBy(String user) => {
      'text': {'score': 10, 'model': 'human', 'by': user},
    };

    test('next re-signs a sign-off the walk still lists', () async {
      buildAdapter(
        factIds: const ['fact-2', 'fact-3'],
        qualityByFactId: {
          'fact-2': {'0': signedBy('alice')},
        },
      );
      var signOffs = 0;
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 1,
        isOnline: () async => true,
        onSignedOff: () => signOffs++,
        signer: 'bob',
      );
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      expect(cubit.state.checkedIndexes, {0});

      expect(await cubit.next(), isNull);

      expect(adapter.qualityPuts, hasLength(1));
      expect(signOffs, 1);
      expect(cubit.state.signedOffFactIds, {'fact-2'});
      expect(cubit.state.factId, 'fact-3');
    });

    test('a revisit of a fact signed off here sends no second PUT', () async {
      var signOffs = 0;
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
        onSignedOff: () => signOffs++,
      );
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      cubit.toggleColumn(0);
      expect(await cubit.next(), isNull);
      await cubit.prev();
      expect(cubit.state.checkedIndexes, {0});

      expect(await cubit.next(), isNull);

      expect(adapter.qualityPuts, hasLength(1));
      expect(signOffs, 1);
      expect(cubit.state.factId, 'fact-2');
    });

    test('unchecking someone else\'s sign-off does not allow Next', () async {
      buildAdapter(
        factIds: const ['fact-2', 'fact-3'],
        qualityByFactId: {
          'fact-2': {'0': signedBy('alice')},
        },
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 1,
        isOnline: () async => true,
        signer: 'bob',
      );
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});

      cubit.toggleColumn(0);

      expect(cubit.state.withdrawing, isFalse);
      expect(cubit.state.canAdvance, isFalse);
    });

    test(
      'a revisit after the sign-off was cleared elsewhere re-signs',
      () async {
        final cubit = QaModeCubit(
          deckId: 'imp-1',
          deckFieldCount: 2,
          isOnline: () async => true,
        );
        addTearDown(cubit.close);
        await startWalk(cubit, columns: {0});
        cubit.toggleColumn(0);
        expect(await cubit.next(), isNull);
        adapter.qualityByFactId['fact-1'] = {};

        await cubit.prev();
        expect(cubit.state.signedOffFactIds, isEmpty);
        cubit.toggleColumn(0);
        expect(await cubit.next(), isNull);

        expect(adapter.qualityPuts, hasLength(2));
        expect(cubit.state.signedOffFactIds, {'fact-1'});
      },
    );

    test('a revisit after a re-score below 10 elsewhere re-signs', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {1});
      cubit.toggleColumn(1);
      expect(await cubit.next(), isNull);
      adapter.qualityByFactId['fact-1'] = {
        '1': {
          'text': {'score': 5, 'model': 'human'},
        },
      };

      await cubit.prev();

      expect(cubit.state.signedOffFactIds, isEmpty);
      expect(cubit.state.checkedIndexes, isEmpty);
    });

    test(
      'a column signed partly by someone else is not withdrawable',
      () async {
        buildAdapter(
          qualityByFactId: {
            'fact-1': {
              '0': {
                'text': {'score': 10, 'model': 'human', 'by': 'bob'},
                'audio': {'score': 10, 'model': 'human', 'by': 'alice'},
              },
              '1': {
                'text': {'score': 3, 'model': 'claude'},
              },
            },
          },
        );
        final cubit = QaModeCubit(
          deckId: 'imp-1',
          deckFieldCount: 2,
          isOnline: () async => true,
          signer: 'bob',
        );
        addTearDown(cubit.close);
        await startWalk(cubit, columns: {0});

        cubit.toggleColumn(0);

        expect(cubit.state.withdrawableIndexes, isEmpty);
        expect(cubit.state.canAdvance, isFalse);
      },
    );

    test('a leftover non-counting score is not withdrawable', () async {
      buildAdapter(
        qualityByFactId: {
          'fact-1': {
            '1': {
              'text': {'score': 10, 'model': 'human', 'by': 'alice'},
              'audio': {'score': 3, 'model': 'human', 'by': 'bob'},
            },
          },
        },
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
        signer: 'bob',
      );
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {1});
      expect(cubit.state.checkedIndexes, {1});

      cubit.toggleColumn(1);

      expect(cubit.state.withdrawableIndexes, isEmpty);
      expect(cubit.state.withdrawing, isFalse);
    });

    test('a revisit of a fact covered by someone else sends no PUT', () async {
      buildAdapter(
        factIds: const ['fact-1', 'fact-2', 'fact-3'],
        qualityByFactId: {
          'fact-2': {'0': signedBy('alice')},
        },
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
        signer: 'bob',
      );
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      adapter.verifiedFactIds.add('fact-2');
      await cubit.skip();
      await cubit.prev();
      expect(cubit.state.factId, 'fact-2');

      expect(await cubit.next(), isNull);

      expect(adapter.qualityPuts, isEmpty);
      expect(cubit.state.signedOffFactIds, isEmpty);
    });

    test('a withdrawal is not reported as a sign-off', () async {
      buildAdapter(
        qualityByFactId: {
          'fact-1': {
            '0': {
              'text': {'score': 10, 'model': 'human', 'by': 'alice'},
              'audio': {'score': 10, 'model': 'human', 'by': 'alice'},
            },
            '1': signedBy('bob'),
          },
        },
      );
      var signOffs = 0;
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
        onSignedOff: () => signOffs++,
        signer: 'bob',
      );
      addTearDown(cubit.close);
      await startWalk(cubit);

      cubit.toggleColumn(1);
      expect(await cubit.next(), isNull);

      expect(adapter.qualityPuts, hasLength(1));
      expect(signOffs, 0);
      expect(cubit.state.factId, 'fact-2');
    });

    test('a new sign-off is reported alongside a withdrawal', () async {
      buildAdapter(
        qualityByFactId: {
          'fact-1': {'1': signedBy('bob')},
        },
      );
      var signOffs = 0;
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
        onSignedOff: () => signOffs++,
        signer: 'bob',
      );
      addTearDown(cubit.close);
      await startWalk(cubit);

      cubit
        ..toggleColumn(0)
        ..toggleColumn(1);
      expect(await cubit.next(), isNull);

      expect(adapter.qualityPuts, hasLength(1));
      expect(signOffs, 1);
    });

    test('withdrawing a sign-off made here uncounts the fact', () async {
      buildAdapter(
        qualityByFactId: {
          'fact-1': {
            '1': {
              'text': {'score': 3, 'model': 'claude'},
            },
          },
        },
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      cubit.toggleColumn(0);
      expect(await cubit.next(), isNull);
      await cubit.prev();
      expect(cubit.state.signedOffFactIds, {'fact-1'});

      cubit.toggleColumn(0);
      expect(await cubit.next(), isNull);

      expect(adapter.qualityPuts, hasLength(2));
      expect(cubit.state.signedOffFactIds, isEmpty);
    });

    test('unchecking one lets next withdraw the caller\'s sign-off', () async {
      buildAdapter(
        qualityByFactId: {
          'fact-1': {
            '0': {
              'text': {'score': 10, 'model': 'human', 'by': 'bob'},
              'audio': {'score': 10, 'model': 'human', 'by': 'bob'},
            },
            '1': {
              'text': {'score': 3, 'model': 'claude'},
            },
          },
        },
      );
      var signOffs = 0;
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
        onSignedOff: () => signOffs++,
        signer: 'bob',
      );
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});

      cubit.toggleColumn(0);
      expect(cubit.state.withdrawing, isTrue);
      expect(cubit.state.canAdvance, isTrue);
      expect(await cubit.next(), isNull);

      expect(adapter.qualityPuts.single['entries'], {
        '1': {
          'text': {'score': 3, 'model': 'claude'},
        },
      });
      expect(signOffs, 0);
      expect(cubit.state.signedOffFactIds, isEmpty);
      expect(cubit.state.factId, 'fact-2');
    });

    test('a withdrawal that would empty the record is blocked', () async {
      buildAdapter(
        factIds: const ['fact-2', 'fact-3'],
        qualityByFactId: {
          'fact-2': {'0': signedBy('bob')},
        },
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 1,
        isOnline: () async => true,
        signer: 'bob',
      );
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});

      cubit.toggleColumn(0);

      expect(cubit.state.withdrawing, isFalse);
      expect(cubit.state.canAdvance, isFalse);
    });

    test('no withdrawal while someone else\'s sign-off is unchecked', () async {
      buildAdapter(
        qualityByFactId: {
          'fact-1': {
            '0': {
              'text': {'score': 10, 'model': 'human', 'by': 'alice'},
              'audio': {'score': 10, 'model': 'human', 'by': 'alice'},
            },
            '1': signedBy('bob'),
          },
        },
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
        signer: 'bob',
      );
      addTearDown(cubit.close);
      await startWalk(cubit);

      cubit.toggleColumn(1);
      expect(cubit.state.withdrawing, isTrue);
      cubit.toggleColumn(0);

      expect(cubit.state.withdrawing, isFalse);
      expect(cubit.state.canAdvance, isFalse);
    });

    test('checking the rest signs off the fact and reports it', () async {
      buildAdapter(
        qualityByFactId: {
          'fact-1': {
            '0': {
              'text': {'score': 10, 'model': 'human', 'by': 'alice'},
              'audio': {'score': 10, 'model': 'human', 'by': 'alice'},
            },
          },
        },
      );
      var signOffs = 0;
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
        onSignedOff: () => signOffs++,
        signer: 'bob',
      );
      addTearDown(cubit.close);
      await startWalk(cubit);

      cubit.toggleColumn(1);
      expect(await cubit.next(), isNull);

      expect(adapter.qualityPuts, hasLength(1));
      expect(signOffs, 1);
      expect(cubit.state.signedOffFactIds, {'fact-1'});
      expect(cubit.state.factId, 'fact-2');
    });
  });

  group('navigation', () {
    test('skip moves on without signing off', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);

      await cubit.skip();

      expect(cubit.state.index, 1);
      expect(cubit.state.entries.first.text, 'second');
      expect(adapter.qualityPuts, isEmpty);
      expect(cubit.state.signedOffFactIds, isEmpty);

      // Last fact: nowhere to skip to, and the walk is not complete.
      await cubit.skip();
      expect(cubit.state.index, 1);
      expect(cubit.state.walkComplete, isFalse);
      await cubit.close();
    });

    test('next and prev walk the fact list', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      cubit.toggleColumn(0);
      cubit.toggleColumn(1);

      await cubit.next();
      expect(cubit.state.index, 1);
      expect(cubit.state.walkComplete, isFalse);
      expect(cubit.state.entries.first.text, 'second');
      expect(cubit.state.hasNext, isFalse);

      await cubit.prev();
      expect(cubit.state.index, 0);
      await cubit.close();
    });

    test(
      'next does not advance until every scoreable column is checked',
      () async {
        final cubit = QaModeCubit(
          deckId: 'imp-1',
          deckFieldCount: 2,
          isOnline: () async => true,
        );
        await startWalk(cubit);
        expect(cubit.state.canAdvance, isFalse);

        expect(await cubit.next(), isNull);
        expect(cubit.state.index, 0);
        expect(adapter.qualityPuts, isEmpty);

        cubit.toggleColumn(0);
        expect(cubit.state.canAdvance, isFalse);
        expect(await cubit.next(), isNull);
        expect(cubit.state.index, 0);
        expect(adapter.qualityPuts, isEmpty);

        cubit.toggleColumn(1);
        expect(cubit.state.canAdvance, isTrue);
        await cubit.next();
        expect(cubit.state.index, 1);
        await cubit.close();
      },
    );

    test('auto-signs the checked columns before advancing', () async {
      buildAdapter(stats: {'verified_aspects': 0, 'total_aspects': 3});
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      cubit.toggleColumn(0);
      cubit.toggleColumn(1);

      expect(await cubit.next(), isNull);

      expect(adapter.qualityPuts, hasLength(1));
      expect(adapter.qualityPuts.single.containsKey('columns'), isFalse);
      expect(adapter.verifiedFactIds, {'fact-1'});
      expect(cubit.state.index, 1);
      expect(cubit.state.checkedIndexes, isEmpty);
      await cubit.close();
    });

    test('next verifies the last fact without advancing', () async {
      buildAdapter(factIds: const ['fact-1']);
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      cubit.toggleColumn(0);
      cubit.toggleColumn(1);

      expect(cubit.state.hasNext, isFalse);

      final hold = Completer<void>();
      adapter.statsHold = hold.future;
      final pending = cubit.next();
      await adapter.waitUntilStatsHold;
      expect(cubit.state.busy, isTrue);
      hold.complete();
      expect(await pending, isNull);

      expect(adapter.qualityPuts, hasLength(1));
      expect(cubit.state.index, 0);
      expect(cubit.state.checkedIndexes, <int>{0, 1});
      expect(cubit.state.busy, isFalse);
      expect(cubit.state.walkComplete, isTrue);
      await cubit.close();
    });

    test('next returns the API message when verify fails', () async {
      buildAdapter(qualityPutFails: true);
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      cubit.toggleColumn(0);
      cubit.toggleColumn(1);

      expect(await cubit.next(), 'fact not in pinned snapshot');
      expect(cubit.state.index, 0);
      expect(cubit.state.busy, isFalse);
      expect(cubit.state.walkComplete, isFalse);
      expect(adapter.verifiedFactIds, isEmpty);
      await cubit.close();
    });

    test('next signs off a single column and finishes the walk', () async {
      buildAdapter(stats: {'verified_aspects': 0, 'total_aspects': 3});
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await cubit.startWalk({1});
      cubit.toggleColumn(1);

      await cubit.next();
      expect(cubit.state.index, 1);
      expect(cubit.state.walkComplete, isFalse);
      expect(adapter.qualityPuts.single['entries'], contains('1'));
      expect(adapter.verifiedFactIds, {'fact-1'});

      expect(cubit.state.canAdvance, isTrue);
      await cubit.next();
      expect(cubit.state.index, 1);
      expect(cubit.state.walkComplete, isTrue);
      // Fact 2 has nothing scoreable in column 1, so no second quality PUT.
      expect(adapter.qualityPuts, hasLength(1));

      await cubit.prev();
      expect(cubit.state.walkComplete, isFalse);
      await cubit.close();
    });

    test('a new walk skips facts verified in an earlier one', () async {
      buildAdapter(
        factIds: const ['fact-1', 'fact-2', 'fact-3'],
        stats: {'verified_aspects': 0, 'total_aspects': 3},
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      cubit.toggleColumn(0);
      cubit.toggleColumn(1);
      await cubit.next();
      await cubit.prev();
      expect(cubit.state.factIds, ['fact-1', 'fact-2', 'fact-3']);
      expect(cubit.state.index, 0, reason: 'Prev revisits a verified fact');
      await cubit.close();

      final again = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(again);
      expect(again.state.factIds, ['fact-2', 'fact-3']);
      expect(again.state.entries.first.text, 'second');
      await again.close();
    });

    test('ignores out-of-range targets', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);

      await cubit.prev();
      expect(cubit.state.index, 0);

      await cubit.goTo(9);
      expect(cubit.state.index, 0);
      await cubit.close();
    });
  });

  group('toggleColumn', () {
    test('adds and removes a column', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);

      cubit.toggleColumn(1);
      expect(cubit.state.checkedIndexes, <int>{1});
      expect(cubit.state.canVerify, isFalse);

      cubit.toggleColumn(0);
      expect(cubit.state.checkedIndexes, <int>{0, 1});
      expect(cubit.state.canVerify, isTrue);

      cubit.toggleColumn(1);
      expect(cubit.state.checkedIndexes, <int>{0});
      expect(cubit.state.canVerify, isFalse);
      await cubit.close();
    });
  });

  group('verify', () {
    test('PUTs only checked columns and keeps them checked', () async {
      buildAdapter(stats: {'verified_aspects': 0, 'total_aspects': 3});
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      cubit.toggleColumn(0);

      expect(cubit.pendingPutEntries().keys, ['0']);
      final error = await cubit.verify();

      expect(error, isNull);
      expect(adapter.qualityPuts, hasLength(1));
      expect(adapter.qualityPuts.first, {
        'entries': {
          '0': {
            'text': {'score': 10, 'model': 'human'},
            'audio': {'score': 10, 'model': 'human'},
          },
        },
      });
      expect(cubit.state.busy, isFalse);
      await cubit.close();
    });

    test(
      'signs off only the checked column when others are empty or out of range',
      () async {
        adapter = FakeQaApiAdapter(
          factIds: const ['fact-1', 'fact-2'],
          entriesByFactId: {
            'fact-1': [
              {'text': 'headword', 'audio': 'aud-1'},
              {},
              {'text': 'extra'},
            ],
            'fact-2': [
              {'text': 'second'},
            ],
          },
          stats: {'verified_aspects': 0, 'total_aspects': 3},
        );
        networkDioClient.dio.httpClientAdapter = adapter;
        final cubit = QaModeCubit(
          deckId: 'imp-1',
          deckFieldCount: 4,
          isOnline: () async => true,
        );
        await cubit.startWalk({0, 1, 3});
        cubit.toggleColumn(0);

        expect(await cubit.verify(), isNull);

        // Only the checked column is signed off; no cursor columns are sent.
        expect(adapter.qualityPuts.single.containsKey('columns'), isFalse);
        expect(adapter.qualityPuts.single['entries'], {
          '0': {
            'text': {'score': 10, 'model': 'human'},
            'audio': {'score': 10, 'model': 'human'},
          },
        });
        await cubit.close();
      },
    );

    test('re-reads the record and checks what is now signed off', () async {
      buildAdapter(
        qualityByFactId: {
          'fact-1': {
            '1': {
              'text': {'score': 10, 'model': 'human'},
            },
          },
        },
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      expect(cubit.state.checkedIndexes, <int>{1});
      cubit.toggleColumn(0);

      expect(await cubit.verify(), isNull);

      expect(cubit.state.quality, isNotNull);
      expect(cubit.state.checkedIndexes, <int>{0, 1});
      await cubit.close();
    });

    test('a fact whose record cannot be read is not signed off', () async {
      adapter.qualityGetFails = true;
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);

      expect(cubit.state.factLoadFailed, isTrue);
      expect(cubit.state.quality, isNull);
      cubit.toggleColumn(1);
      expect(cubit.state.canVerify, isFalse);
      expect(await cubit.next(), isNull);
      expect(adapter.qualityPuts, isEmpty, reason: 'would replace the record');
      await cubit.close();
    });

    test('clears checkboxes when the record cannot be re-read', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      cubit.toggleColumn(1);
      adapter.qualityGetFails = true;

      expect(await cubit.verify(), isNull);

      expect(cubit.state.quality, isNull);
      expect(cubit.state.checkedIndexes, isEmpty);
      expect(cubit.state.busy, isFalse);
      await cubit.close();
    });

    test(
      'clears busy when header refresh fails after a successful PUT',
      () async {
        buildAdapter(
          qualityByFactId: {
            'fact-1': {
              '0': {
                'text': {'score': 10, 'model': 'human'},
              },
            },
          },
        );
        final cubit = QaModeCubit(
          deckId: 'imp-1',
          deckFieldCount: 2,
          isOnline: () async => true,
        );
        await startWalk(cubit);
        cubit.toggleColumn(0);
        cubit.debugFailNextRefreshHeader = true;

        expect(await cubit.verify(), isNull);

        expect(adapter.qualityPuts, hasLength(1));
        expect(cubit.state.busy, isFalse);
        expect(cubit.state.checkedIndexes, <int>{0});
        expect(cubit.state.quality, isNotNull);
        await cubit.close();
      },
    );

    test('returns the API message and clears busy on failure', () async {
      buildAdapter(qualityPutFails: true);
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      cubit.toggleColumn(0);

      expect(await cubit.verify(), 'fact not in pinned snapshot');
      expect(cubit.state.busy, isFalse);
      expect(cubit.state.checkedIndexes, <int>{0});
      await cubit.close();
    });

    test('returns a network error offline without calling the API', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => false,
      );
      await startWalk(cubit);
      cubit.toggleColumn(0);

      expect(await cubit.verify(), 'Connect error');
      expect(adapter.qualityPuts, isEmpty);
      expect(cubit.state.busy, isFalse);
      expect(cubit.state.checkedIndexes, <int>{0});
      await cubit.close();
    });

    test('a failing connectivity check does not block verify', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () => Future<bool>.error(StateError('plugin')),
      );
      await startWalk(cubit);
      cubit.toggleColumn(0);

      expect(await cubit.verify(), isNull);
      expect(adapter.qualityPuts, hasLength(1));
      await cubit.close();
    });

    test(
      'is busy during the connectivity check and rejects re-entry',
      () async {
        final gate = Completer<bool>();
        final cubit = QaModeCubit(
          deckId: 'imp-1',
          deckFieldCount: 2,
          isOnline: () => gate.future,
        );
        await startWalk(cubit);
        cubit.toggleColumn(0);

        final first = cubit.verify();
        expect(cubit.state.busy, isTrue);
        expect(await cubit.verify(), isNull);

        gate.complete(true);
        expect(await first, isNull);
        expect(adapter.qualityPuts, hasLength(1));
        await cubit.close();
      },
    );

    test('stops when closed during the connectivity check', () async {
      final gate = Completer<bool>();
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () => gate.future,
      );
      await startWalk(cubit);
      cubit.toggleColumn(0);

      final pending = cubit.verify();
      await cubit.close();
      gate.complete(true);

      expect(await pending, isNull);
      expect(adapter.qualityPuts, isEmpty);
    });

    test(
      'abandons when the fact changes during the connectivity check',
      () async {
        buildAdapter(
          factIds: const ['fact-1', 'fact-2', 'fact-3'],
          stats: {'verified_aspects': 0, 'total_aspects': 3},
        );
        final gate = Completer<bool>();
        final cubit = QaModeCubit(
          deckId: 'imp-1',
          deckFieldCount: 2,
          isOnline: () => gate.future,
        );
        await startWalk(cubit);
        expect(cubit.state.factId, 'fact-1');
        cubit.toggleColumn(0);
        adapter.verifiedFactIds.add('fact-1'); // verified on another device

        final walk = cubit.startWalk({0});
        final pending = cubit.verify();
        await walk;
        expect(cubit.state.factId, 'fact-2');
        gate.complete(true);

        expect(await pending, isNull);
        expect(adapter.qualityPuts, isEmpty);
        expect(cubit.state.busy, isFalse);
        await cubit.close();
      },
    );

    test('does nothing without checked columns', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);

      expect(await cubit.verify(), isNull);
      expect(adapter.qualityPuts, isEmpty);
      await cubit.close();
    });

    test('does nothing before facts are loaded', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );

      expect(await cubit.verify(), isNull);
      expect(await cubit.submitEdit(), isNull);
      expect(adapter.qualityPuts, isEmpty);
      await cubit.close();
    });
  });

  group('fact progress', () {
    QaModeCubit newCubit() => QaModeCubit(
      deckId: 'imp-1',
      deckFieldCount: 2,
      isOnline: () async => true,
    );

    Future<void> signOffCurrent(QaModeCubit cubit) async {
      for (final i in cubit.state.scoreableIndexes) {
        cubit.toggleColumn(i);
      }
      expect(await cubit.next(), isNull);
    }

    test('counts verified facts against the deck total', () async {
      buildAdapter(
        stats: {'verified_aspects': 0, 'total_aspects': 20, 'total_facts': 10},
      );
      final cubit = newCubit();
      await startWalk(cubit);

      // Two of ten facts are still unverified in these columns.
      expect(cubit.state.totalFactCount, 10);
      expect(cubit.state.verifiedFactCount, 8);

      await signOffCurrent(cubit);

      expect(cubit.state.signedOffFactIds, {'fact-1'});
      expect(cubit.state.verifiedFactCount, 9);
      await cubit.close();
    });

    test('paging without signing off does not count', () async {
      final cubit = newCubit();
      await startWalk(cubit);

      await cubit.goTo(1);
      await cubit.prev();

      expect(cubit.state.verifiedFactCount, 0);
      await cubit.close();
    });

    test('uses the walk list when stats carry no fact total', () async {
      final cubit = newCubit();
      await startWalk(cubit);

      expect(cubit.state.totalFactCount, 2);
      expect(cubit.state.verifiedFactCount, 0);

      await signOffCurrent(cubit);

      expect(cubit.state.verifiedFactCount, 1);
      await cubit.close();
    });

    test('a sign-off of only some columns does not count the fact', () async {
      final cubit = newCubit();
      await startWalk(cubit);

      cubit.toggleColumn(0);
      expect(await cubit.verify(), isNull);

      expect(adapter.qualityPuts, hasLength(1));
      expect(cubit.state.signedOffFactIds, isEmpty);
      await cubit.close();
    });

    test('a failed sign-off does not count', () async {
      buildAdapter(qualityPutFails: true);
      final cubit = newCubit();
      await startWalk(cubit);

      for (final i in cubit.state.scoreableIndexes) {
        cubit.toggleColumn(i);
      }
      expect(await cubit.next(), isNotNull);

      expect(cubit.state.verifiedFactCount, 0);
      await cubit.close();
    });

    test('survives the column picker and resets on a new walk', () async {
      buildAdapter(
        stats: {'verified_aspects': 0, 'total_aspects': 20, 'total_facts': 10},
      );
      final cubit = newCubit();
      await startWalk(cubit);
      await signOffCurrent(cubit);

      cubit.reopenColumnPicker();
      expect(cubit.state.verifiedFactCount, 9);

      // The fresh list no longer holds the fact signed off above.
      await startWalk(cubit);
      expect(cubit.state.factIds, ['fact-2']);
      expect(cubit.state.signedOffFactIds, isEmpty);
      expect(cubit.state.verifiedFactCount, 9);
      await cubit.close();
    });

    test('an edit that clears the sign-off uncounts the fact', () async {
      final cubit = newCubit();
      await startWalk(cubit);
      await signOffCurrent(cubit);
      await cubit.prev();

      // An untouched record keeps the sign-off.
      expect(await cubit.submitEdit(), isNull);
      expect(cubit.state.verifiedFactCount, 1);

      // A source-deck edit cleared the changed text's sign-off.
      adapter.qualityByFactId['fact-1'] = {
        '1': {
          'text': {'score': 10, 'model': 'human'},
        },
      };
      expect(await cubit.submitEdit(), isNull);

      expect(cubit.state.signedOffFactIds, isEmpty);
      expect(cubit.state.verifiedFactCount, 0);
      await cubit.close();
    });

    test(
      'an edit that clears the sign-off uncounts a covered fact too',
      () async {
        final cubit = newCubit();
        await startWalk(cubit);
        final before = cubit.state.verifiedFactCount;
        // Someone else covers fact-2; the walker revisits and signs it too.
        adapter.verifiedFactIds.add('fact-2');
        await cubit.skip();
        await cubit.goTo(1);
        await signOffCurrent(cubit);
        expect(cubit.state.coveredFactIds, {'fact-2'});
        expect(cubit.state.verifiedFactCount, before + 1);

        adapter.qualityByFactId['fact-2'] = {};
        expect(await cubit.submitEdit(), isNull);

        expect(cubit.state.signedOffFactIds, isEmpty);
        expect(cubit.state.coveredFactIds, isEmpty);
        expect(cubit.state.verifiedFactCount, before);
        await cubit.close();
      },
    );
  });

  group('submitEdit', () {
    test('reloads overlay text and counters after FactEdit', () async {
      final entries = <String, List<Map<String, dynamic>>>{
        'fact-1': [
          {'text': 'headword', 'audio': 'aud-1'},
          {'text': 'meaning'},
        ],
        'fact-2': [
          {'text': 'second'},
        ],
      };
      adapter = FakeQaApiAdapter(
        factIds: const ['fact-1', 'fact-2'],
        entriesByFactId: entries,
        stats: {'verified_aspects': 0, 'total_aspects': 3, 'edited_count': 0},
      );
      networkDioClient.dio.httpClientAdapter = adapter;

      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      expect(cubit.state.entries.first.text, 'headword');
      expect(cubit.state.editedCount, 0);

      // Simulate overlay already saved by FactEdit before onSaved refresh.
      entries['fact-1'] = [
        {'text': 'updated headword', 'audio': 'aud-1'},
        {'text': 'meaning'},
      ];
      adapter.stats = {
        'verified_aspects': 0,
        'total_aspects': 3,
        'edited_count': 1,
      };

      final error = await cubit.submitEdit(entryIndex: 0);

      expect(error, isNull);
      expect(adapter.contributionPosts, isEmpty);
      expect(cubit.state.entries.first.text, 'updated headword');
      expect(cubit.state.editedCount, 1);
      expect(cubit.state.busy, isFalse);
      expect(cubit.state.loading, isFalse);
      await cubit.close();
    });

    test('clears busy and loading when header refresh fails', () async {
      buildAdapter();
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      cubit.debugFailNextRefreshHeader = true;

      expect(await cubit.submitEdit(entryIndex: 0), isNull);

      expect(cubit.state.busy, isFalse);
      expect(cubit.state.loading, isFalse);
      await cubit.close();
    });
  });

  group('refreshStats', () {
    test('loads column stats into state', () async {
      buildAdapter(
        stats: {
          'columns': {
            '0': {'verified_aspects': 1, 'total_aspects': 4},
          },
        },
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );

      await cubit.refreshStats();

      expect(cubit.state.stats?.columnAt(0)?.completionPercent, 25);
      await cubit.close();
    });

    test('keeps the last edited count when stats cannot be loaded', () async {
      buildAdapter(
        stats: {'verified_aspects': 1, 'total_aspects': 4, 'edited_count': 2},
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await cubit.refreshStats();
      expect(cubit.state.editedCount, 2);

      adapter.stats = null;
      await cubit.refreshStats();

      expect(cubit.state.stats?.verifiedAspects, 1);
      expect(cubit.state.editedCount, 2);
      await cubit.close();
    });
  });

  group('column filter', () {
    test('initialColumnSelection restores saved indexes', () async {
      await QaColumnPrefs.save('imp-1', {1});
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      expect(await cubit.initialColumnSelection(), {1});
      await cubit.close();
    });

    test('only active columns are required for verify', () async {
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await cubit.startWalk({0});

      cubit.toggleColumn(0);
      expect(cubit.state.canVerify, isTrue);

      cubit.toggleColumn(1);
      expect(cubit.state.checkedIndexes, <int>{0});
      await cubit.close();
    });

    test('verify preserves quality on inactive columns', () async {
      buildAdapter(
        qualityByFactId: {
          'fact-1': {
            '1': {
              'text': {'score': 10, 'model': 'human'},
            },
          },
        },
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await cubit.startWalk({0});
      cubit.toggleColumn(0);

      await cubit.verify();

      expect(adapter.qualityPuts.single['entries'], {
        '0': {
          'text': {'score': 10, 'model': 'human'},
          'audio': {'score': 10, 'model': 'human'},
        },
        '1': {
          'text': {'score': 10, 'model': 'human'},
        },
      });
      await cubit.close();
    });

    test('reopening the picker refetches only unverified facts', () async {
      buildAdapter(factIds: const ['fact-1', 'fact-2', 'fact-3']);
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      cubit.toggleColumn(0);
      cubit.toggleColumn(1);
      await cubit.next();

      cubit.reopenColumnPicker();
      expect(cubit.state.pickingColumns, isTrue);
      expect(cubit.state.index, 1);

      await cubit.startWalk({0, 1});
      expect(cubit.state.pickingColumns, isFalse);
      expect(cubit.state.factIds, ['fact-2', 'fact-3']);
      expect(cubit.state.index, 0);
      expect(cubit.state.entries.first.text, 'second');
      await cubit.close();
    });

    test('a restart picks up facts verified on another device', () async {
      buildAdapter(factIds: const ['fact-1', 'fact-2', 'fact-3']);
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      expect(cubit.state.factIds, hasLength(3));

      adapter.verifiedFactIds.addAll({'fact-1', 'fact-2'});
      cubit.reopenColumnPicker();
      await cubit.startWalk({0});

      expect(adapter.unverifiedColumnsQueries.last, '0');
      expect(cubit.state.factIds, ['fact-3']);
      expect(cubit.state.entries.first.text, 'third');
      await cubit.close();
    });

    test('keeps loaded stats when a column-switch refetch fails', () async {
      buildAdapter(
        factIds: const ['fact-1', 'fact-2', 'fact-3'],
        stats: {'verified_aspects': 2, 'total_aspects': 4, 'edited_count': 3},
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      expect(cubit.state.editedCount, 3);

      adapter.stats = null;
      cubit.reopenColumnPicker();
      await cubit.startWalk({0});

      expect(cubit.state.stats?.verifiedAspects, 2);
      expect(cubit.state.stats?.totalAspects, 4);
      expect(cubit.state.editedCount, 3);
      expect(cubit.state.index, 0);
      expect(cubit.state.entries.first.text, 'headword');
      await cubit.close();
    });

    test('column switch to a finished set opens walk complete', () async {
      buildAdapter(
        factIds: const ['fact-1', 'fact-2'],
        stats: {'verified_aspects': 0, 'total_aspects': 3},
      );
      final cubit = QaModeCubit(
        deckId: 'imp-1',
        deckFieldCount: 2,
        isOnline: () async => true,
      );
      await startWalk(cubit);
      expect(cubit.state.walkComplete, isFalse);

      adapter.stats = {
        'verified_aspects': 3,
        'total_aspects': 3,
        'edited_count': 1,
      };
      adapter.verifiedFactIds.addAll({'fact-1', 'fact-2'});
      cubit.reopenColumnPicker();
      await cubit.startWalk({0, 1});

      expect(cubit.state.walkComplete, isTrue);
      expect(cubit.state.editedCount, 1);
      expect(cubit.state.fact, isNull);
      await cubit.close();
    });

    test(
      'startWalk stops when the cubit is closed while saving columns',
      () async {
        final cubit = QaModeCubit(
          deckId: 'imp-1',
          deckFieldCount: 2,
          isOnline: () async => true,
        );
        final pending = cubit.startWalk({0, 1});
        await cubit.close();
        await pending;

        expect(cubit.state.factIds, isEmpty);
        expect(cubit.state.pickingColumns, isTrue);
      },
    );
  });

  group('deleteCurrent', () {
    QaModeCubit newCubit() => QaModeCubit(
      deckId: 'deck-1',
      deckFieldCount: 2,
      isOnline: () async => true,
    );

    test('deletes the fact and opens the next one', () async {
      buildAdapter(
        factIds: const ['fact-1', 'fact-2', 'fact-3'],
        stats: {'verified_aspects': 0, 'total_aspects': 4, 'total_facts': 3},
      );
      final cubit = newCubit();
      addTearDown(cubit.close);
      await startWalk(cubit);
      cubit.toggleColumn(0);
      final statsBefore = adapter.statsRequestCount;

      expect(await cubit.deleteCurrent(), isNull);

      expect(adapter.deletedFactIds, {'fact-1'});
      expect(cubit.state.factIds, ['fact-2', 'fact-3']);
      expect(cubit.state.factId, 'fact-2');
      expect(cubit.state.fact?.id, 'fact-2');
      expect(cubit.state.checkedIndexes, isEmpty);
      expect(cubit.state.busy, isFalse);
      expect(cubit.state.loading, isFalse);
      expect(adapter.statsRequestCount, greaterThan(statsBefore));
    });

    test('deleting the last fact completes the walk', () async {
      final cubit = newCubit();
      addTearDown(cubit.close);
      await startWalk(cubit);
      await cubit.goTo(1);

      expect(await cubit.deleteCurrent(), isNull);

      expect(cubit.state.factIds, ['fact-1']);
      expect(cubit.state.walkComplete, isTrue);
      expect(cubit.state.loading, isFalse);
    });

    test('a fact signed off earlier no longer counts as verified', () async {
      buildAdapter(factIds: const ['fact-1', 'fact-2', 'fact-3']);
      final cubit = newCubit();
      addTearDown(cubit.close);
      await startWalk(cubit, columns: {0});
      cubit.toggleColumn(0);
      expect(await cubit.next(), isNull);
      expect(cubit.state.signedOffFactIds, {'fact-1'});
      await cubit.prev();

      await cubit.deleteCurrent();

      expect(cubit.state.signedOffFactIds, isEmpty);
      expect(cubit.state.factId, 'fact-2');
    });

    test('keeps the fact and returns the API message on failure', () async {
      final cubit = newCubit();
      addTearDown(cubit.close);
      await startWalk(cubit);
      adapter.deleteFactError = 'Error deleting fact';

      expect(await cubit.deleteCurrent(), 'Error deleting fact');

      expect(cubit.state.factIds, ['fact-1', 'fact-2']);
      expect(cubit.state.fact?.id, 'fact-1');
      expect(cubit.state.busy, isFalse);
    });

    test('an empty response reads as a failed delete', () async {
      final cubit = newCubit();
      addTearDown(cubit.close);
      await startWalk(cubit);
      adapter.deleteFactNullBody = true;

      expect(await cubit.deleteCurrent(), 'Error deleting fact');
      expect(cubit.state.fact?.id, 'fact-1');
    });

    test('does nothing without a current fact', () async {
      final cubit = newCubit();
      addTearDown(cubit.close);

      expect(await cubit.deleteCurrent(), isNull);
      expect(adapter.deletedFactIds, isEmpty);
    });

    test('does nothing while busy', () async {
      final cubit = newCubit();
      addTearDown(cubit.close);
      await startWalk(cubit);
      final first = cubit.deleteCurrent();

      expect(await cubit.deleteCurrent(), isNull);
      await first;
      expect(adapter.deletedFactIds, {'fact-1'});
    });

    test('a failed header refresh still reports success', () async {
      final cubit = newCubit();
      addTearDown(cubit.close);
      await startWalk(cubit);
      cubit.debugFailNextRefreshHeader = true;

      expect(await cubit.deleteCurrent(), isNull);
      expect(cubit.state.factId, 'fact-2');
    });

    test('stops when closed while the delete is in flight', () async {
      final cubit = newCubit();
      await startWalk(cubit);
      final pending = cubit.deleteCurrent();
      await cubit.close();

      expect(await pending, isNull);
    });

    test('a failure after close returns the message quietly', () async {
      final cubit = newCubit();
      await startWalk(cubit);
      adapter.deleteFactError = 'Error deleting fact';
      final pending = cubit.deleteCurrent();
      await cubit.close();

      expect(await pending, 'Error deleting fact');
    });

    test('stops when closed while finding the next fact', () async {
      final cubit = newCubit();
      await startWalk(cubit);
      final hold = Completer<void>();
      adapter.factIdsHold = hold.future;
      final pending = cubit.deleteCurrent();
      while (!adapter.deletedFactIds.contains('fact-1')) {
        await Future<void>.delayed(Duration.zero);
      }
      await pumpEventQueue();
      await cubit.close();
      hold.complete();

      expect(await pending, isNull);
      expect(cubit.state.walkComplete, isFalse);
    });
  });
}
