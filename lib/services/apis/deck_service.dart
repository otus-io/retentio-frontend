import 'package:retentio/services/index.dart';
import 'package:retentio/utils/utc_offset.dart';

import '../../models/api_response.dart';
import 'api_service.dart';
import '../../models/deck.dart';
import '../../models/fact.dart';

class DeckService {
  static final DeckService of = DeckService._();
  DeckService._();

  /// 获取所有 decks；[throwOnError] 时请求失败抛出异常而不是返回空列表
  Future<List<Deck>> getDecks({bool throwOnError = false}) async {
    try {
      final res = await ApiService.get(
        Api.decks,
        queryParams: {'utc_offset': utcOffsetMinutes()},
      );
      final error = res?.exception;
      if (throwOnError && error != null) throw error;
      final data = res?.data;
      // `res?.data['k']` is parsed as `(res?.data)['k']` — subscript on null throws.
      if (data is Map && data['decks'] is List) {
        final decksList = data['decks'] as List;
        return decksList
            .map((deckJson) => Deck.fromJson(deckJson as Map<String, dynamic>))
            .toList();
      }

      return [];
    } catch (e) {
      rethrow;
    }
  }

  /// 获取单个 deck 的详细信息（包含 facts）
  Future<Deck> getDeckDetail(String deckId) async {
    try {
      final res = await ApiService.get(
        Api.deck,
        pathParams: {'id': deckId},
        queryParams: {'utc_offset': utcOffsetMinutes()},
      );
      final error = res?.exception;
      if (error != null) throw error;
      final raw = res?.data;
      if (raw is! Map) {
        throw StateError(
          'getDeckDetail: response data is missing or not a map',
        );
      }
      return Deck.fromJson(Map<String, dynamic>.from(raw));
    } catch (e) {
      rethrow;
    }
  }

  /// The [limit] oldest facts of a deck; empty when the request fails.
  Future<List<Fact>> getFirstFacts(String deckId, {required int limit}) async {
    final res = await ApiService.get(
      Api.facts,
      pathParams: {'id': deckId},
      // `preview` spares the server from sorting the whole deck; older servers
      // ignore it and use `sort`.
      queryParams: {'limit': limit, 'sort': 'created_at', 'preview': true},
    );
    final data = res?.data;
    final facts = data is Map ? data['facts'] : null;
    if (facts is! List) return const [];
    return [for (final f in facts) Fact.fromJson(f as Map<String, dynamic>)];
  }

  /// 创建 deck
  Future<ApiResponse?> createDeck(dynamic params) async {
    return ApiService.post(Api.decks, body: params);
  }

  /// 删除 deck
  Future<ApiResponse?> deleteDeck(String deckId) async {
    return ApiService.delete(Api.deck, pathParams: {'id': deckId});
  }

  Future<ApiResponse?> updateDeck({
    required String deckId,
    required Map<String, dynamic> params,
  }) async {
    return ApiService.patch(
      Api.deck,
      pathParams: {'id': deckId},
      params: params,
    );
  }
}
