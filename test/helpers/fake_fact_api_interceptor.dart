import 'dart:async';
import 'package:dio/dio.dart';
import 'package:retentio/core/network/network.dart';

/// Intercepts fact load/update/add API calls for [FactEdit] / [FactAdd] tests.
class FakeFactApiInterceptor extends Interceptor {
  FakeFactApiInterceptor({
    List<Map<String, dynamic>>? factEntries,
    this.mediaVersions,
    this.factTags = const [],
    this.contributionEditFails = false,
    this.contributionTagsFails = false,
  }) : factEntries = factEntries ?? _defaultFactEntries;

  static const _defaultFactEntries = <Map<String, dynamic>>[
    {'text': 'Alpha'},
    {'text': 'Beta'},
  ];

  final List<Map<String, dynamic>> factEntries;

  /// Snapshot `media_versions` for the GET fact response (omitted when null).
  final Map<String, int>? mediaVersions;

  /// Tags returned by `GET …/facts/{factId}/tags`.
  final List<Map<String, dynamic>> factTags;

  int getFactCount = 0;
  int patchFactCount = 0;
  int addFactsCount = 0;

  /// Body of the last `POST …/facts/append`.
  dynamic lastAddFactsBody;
  int contributionEditCount = 0;
  int contributionAddCount = 0;
  int contributionDeckTagsCount = 0;

  /// Body of each `POST …/contributions/deck-tags`, in order.
  final List<dynamic> contributionDeckTagsBodies = [];

  /// When true, `POST …/contributions/deck-tags` answers 429.
  bool contributionDeckTagsFails = false;

  /// Body of each `POST …/contributions/fields/rename`, in order.
  final List<dynamic> contributionFieldRenameBodies = [];

  /// When true, `POST …/contributions/fields/rename` answers 429.
  bool contributionFieldRenameFails = false;

  /// Body of each `POST …/contributions/description`, in order.
  final List<dynamic> contributionDescriptionBodies = [];

  /// When true, `POST …/contributions/description` answers 429.
  bool contributionDescriptionFails = false;

  /// When true, `POST …/contributions/facts/{id}/add` answers 429.
  bool contributionAddFails = false;

  /// Body of the last `POST …/contributions/facts/{id}/add`.
  dynamic lastContributionAddBody;

  /// When true, the GET fact response marks the fact `local` (importer-added).
  bool factLocal = false;

  /// In order: `tag-removed` once a fact tag DELETE is answered, `contribution-add` when a fact_add is posted.
  final List<String> events = [];

  /// How long a fact tag DELETE takes to answer.
  Duration tagRemoveDelay = Duration.zero;

  /// When true, a fact tag DELETE answers 500.
  bool tagRemoveFails = false;
  int contributionTagsCount = 0;

  /// Paths of each `DELETE …/quality/sign-offs`, in order.
  final List<String> signOffDeletes = [];

  /// When true, `DELETE …/quality/sign-offs` answers 500.
  bool signOffDeleteFails = false;

  /// When set, `DELETE …/quality/sign-offs` answers only once it completes.
  Completer<void>? signOffDeleteGate;
  dynamic lastPatchData;
  dynamic lastContributionEditBody;
  bool contributionEditFails;
  bool contributionTagsFails;

  /// Completes a test wait when the fact PATCH is handled.
  void Function()? onPatch;

  /// Answers for successive `GET …/facts/ids` calls; `null` answers 500.
  final List<List<String>?> factIdsResponses = [];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final uri = options.uri.toString();

    if (options.method == 'POST' && uri.contains('/facts/append')) {
      addFactsCount++;
      lastAddFactsBody = options.data;
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {
            'code': 0,
            'msg': 'ok',
            'data': {'facts_added': 1},
          },
        ),
      );
      return;
    }

    if (options.method == 'POST' &&
        uri.endsWith('/contributions/fields/rename')) {
      contributionFieldRenameBodies.add(options.data);
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: contributionFieldRenameFails ? 429 : 201,
          data: contributionFieldRenameFails
              ? {'code': 429, 'msg': 'daily contribution limit exceeded'}
              : {
                  'code': 0,
                  'msg': 'contribution submitted',
                  'data': {
                    'contribution_id': 'cont-fields-1',
                    'type': 'field_rename',
                    'status': 'open',
                  },
                },
        ),
      );
      return;
    }

    if (options.method == 'POST' &&
        uri.endsWith('/contributions/description')) {
      contributionDescriptionBodies.add(options.data);
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: contributionDescriptionFails ? 429 : 201,
          data: contributionDescriptionFails
              ? {'code': 429, 'msg': 'daily contribution limit exceeded'}
              : {
                  'code': 0,
                  'msg': 'contribution submitted',
                  'data': {
                    'contribution_id': 'cont-desc-1',
                    'type': 'description_edit',
                    'status': 'open',
                  },
                },
        ),
      );
      return;
    }

    if (options.method == 'POST' && uri.endsWith('/contributions/deck-tags')) {
      contributionDeckTagsCount++;
      contributionDeckTagsBodies.add(options.data);
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: contributionDeckTagsFails ? 429 : 201,
          data: contributionDeckTagsFails
              ? {'code': 429, 'msg': 'daily contribution limit exceeded'}
              : {
                  'code': 0,
                  'msg': 'contribution submitted',
                  'data': {
                    'contribution_id': 'cont-tags-1',
                    'type': 'deck_tag_update',
                    'status': 'open',
                  },
                },
        ),
      );
      return;
    }

    if (options.method == 'POST' &&
        uri.contains('/contributions/facts/') &&
        uri.endsWith('/add')) {
      contributionAddCount++;
      events.add('contribution-add');
      lastContributionAddBody = options.data;
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: contributionAddFails ? 429 : 201,
          data: contributionAddFails
              ? {'code': 429, 'msg': 'daily contribution limit exceeded'}
              : {
                  'code': 0,
                  'msg': 'contribution submitted',
                  'data': {
                    'contribution_id': 'cont-add-1',
                    'type': 'fact_add',
                    'status': 'open',
                  },
                },
        ),
      );
      return;
    }

    if (options.method == 'POST' &&
        uri.contains('/contributions/facts/') &&
        uri.endsWith('/edit')) {
      contributionEditCount++;
      lastContributionEditBody = options.data;
      if (contributionEditFails) {
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 429,
            data: {'code': 429, 'msg': 'daily contribution limit exceeded'},
          ),
        );
        return;
      }
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 201,
          data: {
            'code': 0,
            'msg': 'contribution submitted',
            'data': {
              'contribution_id': 'cont-edit-1',
              'type': 'fact_edit',
              'status': 'open',
            },
          },
        ),
      );
      return;
    }

    if (options.method == 'POST' &&
        uri.contains('/contributions/facts/') &&
        uri.endsWith('/tags')) {
      contributionTagsCount++;
      if (contributionTagsFails) {
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 429,
            data: {'code': 429, 'msg': 'daily contribution limit exceeded'},
          ),
        );
        return;
      }
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 201,
          data: {
            'code': 0,
            'msg': 'contribution submitted',
            'data': {
              'contribution_id': 'cont-tags-1',
              'type': 'fact_tag_update',
              'status': 'open',
            },
          },
        ),
      );
      return;
    }

    if (options.method == 'DELETE' && uri.endsWith('/quality/sign-offs')) {
      signOffDeletes.add(options.uri.path);
      void answer() => handler.resolve(
        Response(
          requestOptions: options,
          statusCode: signOffDeleteFails ? 500 : 200,
          data: signOffDeleteFails
              ? {'code': 500, 'msg': 'Error removing sign-offs'}
              : {
                  'code': 0,
                  'data': {'fact_id': 'fact-1'},
                },
        ),
      );
      final gate = signOffDeleteGate;
      gate == null ? answer() : gate.future.then((_) => answer());
      return;
    }

    if (options.method == 'DELETE' &&
        uri.contains('/facts/') &&
        uri.contains('/tags/')) {
      Future.delayed(tagRemoveDelay, () {
        events.add('tag-removed');
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: tagRemoveFails ? 500 : 200,
            data: tagRemoveFails
                ? {'code': 500, 'msg': 'Error removing tag'}
                : {
                    'code': 0,
                    'data': {'tags': <dynamic>[]},
                  },
          ),
        );
      });
      return;
    }

    if (options.method == 'GET' &&
        uri.contains('/facts/') &&
        uri.endsWith('/tags')) {
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {
            'code': 0,
            'data': {'tags': factTags},
          },
        ),
      );
      return;
    }

    if (options.method == 'GET' &&
        options.uri.path.endsWith('/facts/ids') &&
        factIdsResponses.isNotEmpty) {
      final ids = factIdsResponses.removeAt(0);
      if (ids == null) {
        handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.badResponse,
            response: Response(
              requestOptions: options,
              statusCode: 500,
              data: {'msg': 'Error listing facts'},
            ),
          ),
        );
        return;
      }
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {
            'code': 0,
            'data': {'fact_ids': ids},
          },
        ),
      );
      return;
    }

    if (options.method == 'GET' && uri.contains('/facts/')) {
      getFactCount++;
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {
            'code': 0,
            'data': {
              'fact': {
                'id': 'fact-test-1',
                'entries': factEntries,
                if (factLocal) 'local': true,
              },
              'media_versions': ?mediaVersions,
            },
          },
        ),
      );
      return;
    }

    if (options.method == 'PATCH' && uri.contains('/facts/')) {
      patchFactCount++;
      lastPatchData = options.data;
      onPatch?.call();
      handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {
            'code': 0,
            'data': {'fact_id': 'fact-test-1'},
          },
        ),
      );
      return;
    }

    handler.next(options);
  }
}

FakeFactApiInterceptor attachFakeFactApiInterceptor({
  List<Map<String, dynamic>>? factEntries,
  Map<String, int>? mediaVersions,
  List<Map<String, dynamic>> factTags = const [],
  bool contributionEditFails = false,
  bool contributionTagsFails = false,
}) {
  final interceptor = FakeFactApiInterceptor(
    factEntries: factEntries,
    mediaVersions: mediaVersions,
    factTags: factTags,
    contributionEditFails: contributionEditFails,
    contributionTagsFails: contributionTagsFails,
  );
  networkDioClient.dio.interceptors.add(interceptor);
  return interceptor;
}

void detachFakeFactApiInterceptor(FakeFactApiInterceptor interceptor) {
  networkDioClient.dio.interceptors.remove(interceptor);
}
