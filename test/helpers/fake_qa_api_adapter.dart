import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Serves the endpoints QA mode talks to: fact ids (optionally unverified
/// only), fact detail, fact quality,
/// deck quality stats, and the `fact_edit` contribution POST.
class FakeQaApiAdapter implements HttpClientAdapter {
  FakeQaApiAdapter({
    this.factIds = const ['fact-1', 'fact-2'],
    this.entriesByFactId = const {},
    Map<String, Map<String, dynamic>> qualityByFactId = const {},
    this.mediaVersionsByFactId = const {},
    Map<String, dynamic>? stats,
    this.qualityPutFails = false,
    this.contributionFails = false,
    this.factIdsFails = false,
    Set<String> verifiedFactIds = const {},
  }) : stats = stats == null ? null : Map<String, dynamic>.from(stats),
       qualityByFactId = Map<String, Map<String, dynamic>>.of(qualityByFactId),
       verifiedFactIds = Set<String>.of(verifiedFactIds);

  final List<String> factIds;

  /// Fact id → `entries` payload; missing fact ids answer 404.
  final Map<String, List<Map<String, dynamic>>> entriesByFactId;

  /// Fact id → quality `entries` payload; missing ids answer 404 (no record).
  /// A successful quality PUT stores its entries here, like the server.
  final Map<String, Map<String, dynamic>> qualityByFactId;

  /// When true, `GET …/facts/{id}/quality` answers 500.
  bool qualityGetFails = false;

  /// Fact id → snapshot `media_versions` for that fact's GET response.
  final Map<String, Map<String, int>> mediaVersionsByFactId;

  /// `data` for `/quality/stats`; `null` answers 404. Mutated on quality PUT.
  Map<String, dynamic>? stats;

  bool qualityPutFails;
  bool contributionFails;

  /// When true, `GET …/facts/ids` answers 500.
  bool factIdsFails;

  /// When true, `GET …/facts/ids` answers a body the client cannot parse.
  bool factIdsMalformed = false;

  /// When set, `POST …/contributions/qa-review` answers 400 with this `msg`.
  String? qaReviewError;

  /// How many times `POST …/contributions/qa-review` was hit.
  int qaReviewPosts = 0;

  /// Facts left out of `GET …/facts/ids?unverified_columns=…`, per column
  /// when the fact has a quality record (see [_verifiedIn]). A successful
  /// quality PUT adds its fact, like a server sign-off.
  final Set<String> verifiedFactIds;

  /// `unverified_columns` of each `GET …/facts/ids` (`null` when absent).
  final List<String?> unverifiedColumnsQueries = [];

  /// Facts removed by `DELETE …/facts/{id}`; left out of later id lists.
  final Set<String> deletedFactIds = {};

  /// Optional gate awaited before answering `GET …/facts/ids`.
  Future<void>? factIdsHold;

  /// When set, `DELETE …/facts/{id}` answers 500 with this `msg`.
  String? deleteFactError;

  /// When true, `DELETE …/facts/{id}` answers 200 with a `null` body.
  bool deleteFactNullBody = false;

  /// Facts the importer added; their GET carries `"local": true`.
  final Set<String> localFactIds = {};

  final List<Map<String, dynamic>> qualityPuts = [];
  final List<Map<String, dynamic>> contributionPosts = [];
  final List<String> factPatches = [];

  /// Paths of each `DELETE …/quality/sign-offs`. Fails with [deleteFactError].
  final List<String> signOffDeletes = [];

  /// When true, `DELETE …/quality/sign-offs` answers 200 with a null body.
  bool signOffDeleteAnswersNull = false;

  /// How many times `GET …/facts/ids` was hit.
  int factIdsRequestCount = 0;

  /// How many times `GET …/quality/stats` was hit.
  int statsRequestCount = 0;

  /// Optional gate awaited before answering `GET …/quality/stats`.
  /// Used by tests to assert busy stays true during header refresh.
  Future<void>? statsHold;

  Completer<void>? _statsHoldStarted;

  /// Completes the first time [statsHold] is awaited (if set).
  Future<void> get waitUntilStatsHold {
    final existing = _statsHoldStarted;
    if (existing != null) return existing.future;
    final next = Completer<void>();
    _statsHoldStarted = next;
    return next.future;
  }

  /// Optional gate awaited before answering `GET …/facts/{id}/quality`.
  Future<void>? qualityGetHold;

  final Completer<void> _qualityGetHoldStarted = Completer<void>();

  /// Completes the first time [qualityGetHold] is awaited (if set).
  Future<void> get waitUntilQualityGetHold => _qualityGetHoldStarted.future;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    final method = options.method;

    if (method == 'GET' && path.endsWith('/quality/stats')) {
      statsRequestCount++;
      final hold = statsHold;
      if (hold != null) {
        final started = _statsHoldStarted ??= Completer<void>();
        if (!started.isCompleted) started.complete();
        await hold;
      }
      final data = stats;
      if (data == null) return _error('Quality stats not found', 404);
      return _ok(data);
    }

    if (path.endsWith('/quality')) {
      final factId = _factIdFrom(path, suffix: '/quality');
      if (method == 'PUT') {
        if (qualityPutFails) {
          return _error('fact not in pinned snapshot', 400);
        }
        final body = options.data is Map
            ? Map<String, dynamic>.from(options.data as Map)
            : <String, dynamic>{};
        qualityPuts.add(body);
        verifiedFactIds.add(factId);
        final entries = body['entries'];
        qualityByFactId[factId] = entries is Map
            ? Map<String, dynamic>.from(entries)
            : <String, dynamic>{};
        return _ok({
          'quality': {
            'fact_id': factId,
            'entries': entries is Map
                ? Map<String, dynamic>.from(entries)
                : <String, dynamic>{},
          },
        });
      }
      if (method == 'GET') {
        final hold = qualityGetHold;
        if (hold != null) {
          if (!_qualityGetHoldStarted.isCompleted) {
            _qualityGetHoldStarted.complete();
          }
          await hold;
        }
        if (qualityGetFails) return _error('Error retrieving quality', 500);
        final entries = qualityByFactId[factId];
        if (entries == null) return _error('Quality not found', 404);
        return _ok({
          'quality': {'fact_id': factId, 'entries': entries},
        });
      }
    }

    if (method == 'POST' && path.endsWith('/contributions/qa-review')) {
      qaReviewPosts++;
      final error = qaReviewError;
      if (error != null) return _error(error, 400);
      final aspects = _humanAspectCount();
      if (aspects == 0) return _error('nothing to review', 400);
      return _ok({
        'contribution_id': 'qa-1',
        'type': 'qa_review',
        'status': 'open',
        'qa_review': {'facts': verifiedFactIds.length, 'aspects': aspects},
      }, statusCode: 201);
    }

    if (method == 'POST' && path.endsWith('/edit')) {
      if (contributionFails) {
        return _error('daily contribution limit exceeded', 429);
      }
      contributionPosts.add(
        options.data is Map
            ? Map<String, dynamic>.from(options.data as Map)
            : <String, dynamic>{},
      );
      return _ok({'contribution_id': 'cont-1'}, statusCode: 201);
    }

    if (method == 'GET' && path.endsWith('/facts/ids')) {
      factIdsRequestCount++;
      final idsHold = factIdsHold;
      if (idsHold != null) await idsHold;
      final columns = options.queryParameters['unverified_columns']?.toString();
      unverifiedColumnsQueries.add(columns);
      if (factIdsFails) return _error('Error listing facts', 500);
      if (factIdsMalformed) {
        return ResponseBody.fromString(
          'not json',
          200,
          headers: {
            Headers.contentTypeHeader: ['text/plain'],
          },
        );
      }
      return _ok({
        'fact_ids': [
          for (final id in factIds)
            if (!deletedFactIds.contains(id) &&
                (columns == null || !_verifiedIn(id, columns)))
              id,
        ],
      });
    }

    if (method == 'GET' && path.contains('/facts/')) {
      final factId = path.split('/facts/').last;
      final entries = entriesByFactId[factId];
      if (entries == null) return _error('Fact not found', 404);
      return _ok({
        'fact': {
          'id': factId,
          'entries': entries,
          if (localFactIds.contains(factId)) 'local': true,
        },
        if (mediaVersionsByFactId[factId] != null)
          'media_versions': mediaVersionsByFactId[factId],
      });
    }

    if (method == 'DELETE' && path.endsWith('/quality/sign-offs')) {
      final error = deleteFactError;
      if (error != null) return _error(error, 500);
      signOffDeletes.add(path);
      if (signOffDeleteAnswersNull) {
        return ResponseBody.fromString(
          'null',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      final factId = _factIdFrom(path, suffix: '/quality/sign-offs');
      verifiedFactIds.remove(factId);
      return _ok({'fact_id': 'fact-1'});
    }

    if (method == 'DELETE' && path.contains('/facts/')) {
      final error = deleteFactError;
      if (error != null) return _error(error, 500);
      if (deleteFactNullBody) {
        return ResponseBody.fromString(
          'null',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      final factId = path.split('/facts/').last;
      deletedFactIds.add(factId);
      return _ok({'fact_id': factId});
    }

    if (method == 'PATCH' && path.contains('/facts/')) {
      final factId = path.split('/facts/').last;
      factPatches.add(factId);
      return _ok({'fact_id': factId});
    }

    return _error('not found', 404);
  }

  /// Human sign-offs stored on verified facts (what a qa_review would carry).
  /// Whether [id] needs no sign-off in the comma-separated [columns]. A fact
  /// seeded as verified without a quality record counts for every column;
  /// one with a record (e.g. after a PUT) is judged column by column.
  bool _verifiedIn(String id, String columns) {
    if (!verifiedFactIds.contains(id)) return false;
    final record = qualityByFactId[id];
    if (record == null) return true;
    // Like the server: every text/audio the fact has in the column must be
    // human-signed; a column without any needs no sign-off.
    final entries = entriesByFactId[id] ?? const [];
    return columns.split(',').every((column) {
      final index = int.tryParse(column.trim());
      if (index == null || index < 0 || index >= entries.length) return true;
      final signed = record['$index'];
      return const ['text', 'audio'].every((aspect) {
        final content = entries[index][aspect];
        if (content is! String || content.trim().isEmpty) return true;
        final score = signed is Map ? signed[aspect] : null;
        return score is Map && score['model'] == 'human';
      });
    });
  }

  int _humanAspectCount() {
    var n = 0;
    for (final id in verifiedFactIds) {
      for (final entry in (qualityByFactId[id] ?? const {}).values) {
        if (entry is! Map) continue;
        for (final aspect in entry.values) {
          if (aspect is Map && aspect['model'] == 'human') n++;
        }
      }
    }
    return n;
  }

  String _factIdFrom(String path, {required String suffix}) {
    return path.substring(0, path.length - suffix.length).split('/facts/').last;
  }

  ResponseBody _ok(Map<String, dynamic> data, {int statusCode = 200}) =>
      _json({'code': 0, 'msg': 'ok', 'data': data}, statusCode);

  ResponseBody _error(String msg, int statusCode) =>
      _json({'code': -1, 'msg': msg}, statusCode);

  ResponseBody _json(Map<String, dynamic> body, int statusCode) =>
      ResponseBody.fromString(
        jsonEncode(body),
        statusCode,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}
