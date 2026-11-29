import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Serves `GET /api/contributions/mine` and `POST /api/contributions/mine/seen`.
class FakeMyContributionsAdapter implements HttpClientAdapter {
  FakeMyContributionsAdapter({this.mine, this.seenFails = false});

  /// `data` for the GET; null answers 500.
  Map<String, dynamic>? mine;
  bool seenFails;

  int gets = 0;

  /// `seen_until` of each POST.
  final List<Object?> seenUntil = [];

  /// `source_deck_id` of each POST (null when the mark covers every deck).
  final List<Object?> seenDeckIds = [];

  /// When set, the seen POST waits for it before answering.
  Future<void>? seenHold;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'GET' &&
        options.path.endsWith('/contributions/mine')) {
      gets++;
      final data = mine;
      return data == null ? _json({'code': -1, 'msg': 'boom'}, 500) : _ok(data);
    }
    if (options.method == 'POST' &&
        options.path.endsWith('/contributions/mine/seen')) {
      final body = options.data is String
          ? jsonDecode(options.data as String)
          : options.data;
      seenUntil.add((body as Map)['seen_until']);
      seenDeckIds.add(body['source_deck_id']);
      if (seenHold != null) await seenHold;
      return seenFails ? _json({'code': -1, 'msg': 'boom'}, 500) : _ok(null);
    }
    return _json({'code': -1, 'msg': 'not found'}, 404);
  }

  ResponseBody _ok(Object? data) =>
      _json({'code': 0, 'msg': 'ok', 'data': data}, 200);

  ResponseBody _json(Map<String, dynamic> body, int status) =>
      ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

/// An outcome as the server returns it.
Map<String, dynamic> outcomeJson({
  required String id,
  String type = 'fact_edit',
  String status = 'accepted',
  String preview = 'りんご',
  String deckName = 'JLPT N5',
  String by = 'admin',
  String at = '2026-11-29T20:00:00.000000001Z',
  bool seen = false,
  String sourceDeckId = 'src-1',
}) => {
  'contribution_id': id,
  'source_deck_id': sourceDeckId,
  'deck_name': deckName,
  'type': type,
  'status': status,
  'fact_preview': preview,
  'by': by,
  'at': at,
  'seen': seen,
};
