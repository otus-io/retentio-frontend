import 'package:retentio/core/network/interceptors/response_normalize_interceptor.dart';
import 'package:retentio/features/offline_learning/data/remote_offline_package_data_source.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/models/api_response.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:retentio/services/index.dart';
import 'package:retentio/utils/utc_offset.dart';

typedef StudyPatchFn =
    Future<ApiResponse?> Function(
      String deckId,
      Map<String, dynamic> body,
      Map<String, dynamic> headers,
    );
typedef StudyPostponeFn =
    Future<ApiResponse?> Function(String deckId, Map<String, dynamic> body);
typedef DeckDetailFn = Future<Deck> Function(String deckId);

/// Typed outcome of one upload from the study queue.
class StudyPatchResult {
  const StudyPatchResult({
    this.httpStatus,
    this.data,
    this.message,
    this.isApiError = false,
  });

  /// Null when no response was received (network error).
  final int? httpStatus;

  /// `last_review`/`due_date`/`new_interval` or `hidden_status`.
  final Map<String, dynamic>? data;
  final String? message;

  /// The error body is the API JSON envelope (`msg`/`message`), so the status
  /// came from the API rather than a gateway or proxy.
  final bool isApiError;

  bool get isSuccess =>
      httpStatus != null && httpStatus! >= 200 && httpStatus! < 300;
}

/// A flush read got HTTP 401: the token is no longer valid.
class StudySyncUnauthorizedException implements Exception {
  const StudySyncUnauthorizedException();
}

/// Server review counters from `GET /api/decks/{id}` `stats`.
class OfflineDeckCounts {
  const OfflineDeckCounts({
    required this.totalReviews,
    required this.totalReviewsToday,
  });

  final int totalReviews;
  final int totalReviewsToday;
}

class StudySyncRemoteDataSource {
  StudySyncRemoteDataSource({
    StudyPatchFn? patchFn,
    StudyPostponeFn? postponeFn,
    DeckDetailFn? deckDetailFn,
    FetchCardsFn? fetchCardsFn,
  }) : _patchFn = patchFn ?? _defaultPatch,
       _postponeFn = postponeFn ?? _defaultPostpone,
       _deckDetailFn = deckDetailFn ?? _defaultDeckDetail,
       _fetchCardsFn = fetchCardsFn ?? _defaultFetchCards;

  /// Flush requests run in the background: a stale token must surface as
  /// `needsLogin`, not log the user out via the global 401 handler.
  static const _keepSession = {
    ResponseNormalizeInterceptor.keepSessionOn401: true,
  };

  /// The 401 is kept from the global handler, so report it here.
  static Future<ApiResponse?> _get(
    String endpoint,
    String deckId, {
    Map<String, dynamic>? queryParams,
  }) async {
    final res = await ApiService.get(
      endpoint,
      pathParams: {'id': deckId},
      queryParams: queryParams,
      extra: _keepSession,
    );
    if (res?.exception?.response?.statusCode == 401) {
      throw const StudySyncUnauthorizedException();
    }
    return res;
  }

  static Future<Deck> _defaultDeckDetail(String deckId) async {
    final raw = (await _get(
      Api.deck,
      deckId,
      queryParams: {'utc_offset': utcOffsetMinutes()},
    ))?.data;
    if (raw is! Map) throw StateError('deck response is not a map');
    return Deck.fromJson(Map<String, dynamic>.from(raw));
  }

  static Future<List<OfflineCard>> _defaultFetchCards(String deckId) async =>
      parseOfflineCards(deckId, (await _get(Api.cards, deckId))?.data);

  final StudyPatchFn _patchFn;
  final StudyPostponeFn _postponeFn;
  final DeckDetailFn _deckDetailFn;
  final FetchCardsFn _fetchCardsFn;

  static Future<ApiResponse?> _defaultPatch(
    String deckId,
    Map<String, dynamic> body,
    Map<String, dynamic> headers,
  ) => ApiService.patch(
    Api.card,
    pathParams: {'id': deckId},
    params: body,
    headers: headers,
    extra: _keepSession,
  );

  static Future<ApiResponse?> _defaultPostpone(
    String deckId,
    Map<String, dynamic> body,
  ) => ApiService.post(
    Api.postpone,
    pathParams: {'id': deckId},
    body: body,
    extra: _keepSession,
  );

  Future<StudyPatchResult> patchCard(
    String deckId,
    Map<String, dynamic> body, {
    required String operationId,
  }) async =>
      _result(await _patchFn(deckId, body, {'Idempotency-Key': operationId}));

  /// Sending a postpone the server already applied gets HTTP 409.
  Future<StudyPatchResult> postpone(
    String deckId,
    Map<String, dynamic> body,
  ) async => _result(await _postponeFn(deckId, body));

  static StudyPatchResult _result(ApiResponse? res) {
    final error = res?.exception;
    final data = res?.data;
    final errorBody = error?.response?.data;
    return StudyPatchResult(
      // Dio only resolves (no exception) for 2xx under the default validateStatus.
      httpStatus: error == null ? 200 : error.response?.statusCode,
      data: data is Map ? Map<String, dynamic>.from(data) : null,
      message: res?.msg,
      isApiError:
          errorBody is Map &&
          (errorBody.containsKey('msg') || errorBody.containsKey('message')),
    );
  }

  /// Server schedules of the deck's cards, or null when they cannot be read.
  /// Throws [StudySyncUnauthorizedException] on HTTP 401.
  Future<List<OfflineCard>?> fetchCards(String deckId) async {
    try {
      return await _fetchCardsFn(deckId);
    } on StudySyncUnauthorizedException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  /// Throws [StudySyncUnauthorizedException] on HTTP 401.
  Future<OfflineDeckCounts?> fetchDeckCounts(String deckId) async {
    try {
      final stats = (await _deckDetailFn(deckId)).stats;
      return OfflineDeckCounts(
        totalReviews: stats.totalReviews,
        totalReviewsToday: stats.totalReviewsToday,
      );
    } on StudySyncUnauthorizedException {
      rethrow;
    } catch (_) {
      return null;
    }
  }
}
