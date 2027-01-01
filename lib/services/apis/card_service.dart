import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/models/api_response.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:retentio/services/apis/deck_service.dart';
import 'package:retentio/services/index.dart';
import 'package:retentio/utils/log.dart';

class DeckCardsStats {
  const DeckCardsStats({this.totalCards, this.dueCards});

  final int? totalCards;
  final int? dueCards;
}

/// Most urgent card plus the server's second-most urgent card (`next_card`),
/// used as a one-card lookahead so the next review needs no extra round trip.
class NextDueCardResult {
  const NextDueCardResult({
    this.cardDetail,
    this.nextCardDetail,
    this.latestReview,
    this.postponeSuggested = false,
    this.more,
  });

  final CardDetail? cardDetail;
  final CardDetail? nextCardDetail;

  /// Latest review of the whole deck (Unix seconds); null when never reviewed.
  final int? latestReview;

  /// The user is back after a break and can skip some of it.
  final bool postponeSuggested;

  /// What can be studied next; only with [StudyMode.due] and no due card.
  final StudyMore? more;
}

/// Parses GET `/api/decks/{id}/cards` payload (`data` object).
/// Current API: `{ "stats": { "cards_count", "due_cards", ... }, "cards": [...] }`.
DeckCardsStats? parseDeckCardsStatsData(dynamic data, {int? nowSec}) {
  if (data is! Map) return null;
  final map = Map<String, dynamic>.from(data);

  int? totalCards;
  int? dueCards;

  final statsRaw = map['stats'];
  if (statsRaw is Map) {
    final stats = Map<String, dynamic>.from(statsRaw);
    totalCards = _readInt(stats['cards_count']);
    dueCards = _readInt(stats['due_cards']);
  }

  // Legacy top-level fields (older API docs / clients).
  totalCards ??= _readInt(map['total_cards']);
  dueCards ??= _readInt(map['due_cards']);

  // Fallback: derive from cards list when stats omit counts.
  final cardsRaw = map['cards'];
  if (cardsRaw is List) {
    totalCards ??= cardsRaw.length;
    if (dueCards == null) {
      final now = nowSec ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
      var due = 0;
      for (final item in cardsRaw) {
        if (item is! Map) continue;
        final card = Map<String, dynamic>.from(item);
        if (card['hidden'] == true) continue;
        final dueDate = _readInt(card['due_date']) ?? 0;
        if (dueDate > 0 && dueDate <= now) due++;
      }
      dueCards = due;
    }
  }

  if (totalCards == null && dueCards == null) return null;
  return DeckCardsStats(totalCards: totalCards, dueCards: dueCards);
}

int? _readInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

class CardService {
  /// Deck-wide stats use GET /decks/{id} (stats only). Tag-scoped stats still
  /// need GET /decks/{id}/cards?tag_id=…&stats_only=true (omit the card list).
  static Future<DeckCardsStats?> getCardsStats(
    String deckId, {
    String? tagId,
  }) async {
    try {
      if (tagId != null && tagId.isNotEmpty) {
        final res = await ApiService.get(
          Api.cards,
          pathParams: {'id': deckId},
          queryParams: {'tag_id': tagId, 'stats_only': true},
        );
        return parseDeckCardsStatsData(res?.data);
      }
      final deck = await DeckService.of.getDeckDetail(deckId);
      return DeckCardsStats(
        totalCards: deck.stats.cardsCount,
        dueCards: deck.stats.dueCards,
      );
    } catch (e) {
      logger.e(e);
      return null;
    }
  }

  /// 获取卡组卡片总数，可选 [tagId] 限定到带该标签的词条对应卡片。
  static Future<int?> getCardsCount(String deckId, {String? tagId}) async {
    final stats = await getCardsStats(deckId, tagId: tagId);
    return stats?.totalCards;
  }

  /// 获取下一张需要学习的卡片（含服务端返回的次紧急卡片 `next_card`），可选 tagId 筛选；请求或解析失败时抛出异常
  static Future<NextDueCardResult> getNextDueCard(
    String deckId, {
    String? tagId,
    StudyMode? mode,
  }) async {
    final res = await ApiService.get(
      Api.card,
      pathParams: {'id': deckId},
      queryParams: {'tag_id': ?tagId, 'mode': ?mode?.name},
    );
    final error = res?.exception;
    if (error != null) throw error;

    final data = res?.data;
    if (data == null) {
      return const NextDueCardResult();
    }
    final meta = res?.meta;

    return NextDueCardResult(
      cardDetail: CardDetail.tryFromApiData(data),
      nextCardDetail: data is Map
          ? CardDetail.tryFromNextCardData(data['next_card'])
          : null,
      latestReview: meta is Map ? _readInt(meta['latest_review']) : null,
      postponeSuggested: meta is Map && meta['postpone_suggested'] == true,
      more: StudyMore.tryFromMeta(meta),
    );
  }

  /// Every card of the deck without its text. Throws when they cannot be read.
  static Future<List<Card>> listCards(String deckId) async {
    final res = await ApiService.get(Api.cards, pathParams: {'id': deckId});
    final error = res?.exception;
    if (error != null) throw error;
    final data = res?.data;
    if (data is! Map || data['cards'] is! List) {
      throw StateError('cards response has no list');
    }
    return [
      for (final c in data['cards'] as List)
        Card.fromJson(Map<String, dynamic>.from(c as Map)),
    ];
  }

  /// Null when the preview cannot be read or there is nothing to skip.
  static Future<PostponePreview?> getPostponePreview(String deckId) async {
    final res = await ApiService.get(Api.postpone, pathParams: {'id': deckId});
    return res?.isSuccess == true
        ? PostponePreview.tryFromApiData(res!.data)
        : null;
  }

  /// [latestReview] and [queueStart] are the preview's, so the server can
  /// refuse a request made from an outdated preview.
  static Future<PostponeOutcome> postpone(
    String deckId, {
    required int steps,
    required int? latestReview,
    required int? queueStart,
  }) async {
    final res = await ApiService.post(
      Api.postpone,
      pathParams: {'id': deckId},
      body: {
        'steps': steps,
        'latest_review': ?latestReview,
        'queue_start': ?queueStart,
      },
    );
    if (res?.isSuccess == true) return PostponeOutcome.applied;
    return switch (res?.exception?.response?.statusCode) {
      400 || 409 => PostponeOutcome.conflict,
      _ => PostponeOutcome.failed,
    };
  }

  /// Loads a single fact (entries + fields) for editing.
  static Future<Fact?> getFact(String deckId, String factId) async {
    final detail = await getFactDetail(deckId, factId);
    return detail?.fact;
  }

  /// Null when the fact is gone. Unlike [getFact], throws when it cannot be
  /// read.
  static Future<Fact?> readFact(String deckId, String factId) async {
    final res = await ApiService.get(
      Api.fact,
      pathParams: {'id': deckId, 'factId': factId},
    );
    final error = res?.exception;
    if (error?.response?.statusCode == 404) return null;
    if (error != null) throw error;
    final data = res?.data;
    if (data is! Map || data['fact'] is! Map) {
      throw StateError('fact response has no fact');
    }
    return Fact.fromJson(Map<String, dynamic>.from(data['fact'] as Map));
  }

  /// Fact plus optional snapshot `media_versions` (import decks).
  static Future<({Fact fact, Map<String, int> mediaVersions})?> getFactDetail(
    String deckId,
    String factId,
  ) async {
    try {
      final res = await ApiService.get(
        Api.fact,
        pathParams: {'id': deckId, 'factId': factId},
      );
      if (res?.data == null) return null;
      final data = res!.data;
      if (data is! Map) return null;
      final factRaw = data['fact'];
      if (factRaw is! Map) return null;
      final mediaVersions = _parseMediaVersions(data['media_versions']);
      return (
        fact: Fact.fromJson(Map<String, dynamic>.from(factRaw)),
        mediaVersions: mediaVersions,
      );
    } catch (e) {
      logger.e(e);
      return null;
    }
  }

  static Map<String, int> _parseMediaVersions(dynamic raw) {
    if (raw is! Map) return const {};
    final out = <String, int>{};
    raw.forEach((key, value) {
      final id = key.toString();
      if (id.isEmpty) return;
      final n = value is int
          ? value
          : value is num
          ? value.toInt()
          : int.tryParse('$value');
      if (n != null && n > 0) out[id] = n;
    });
    return out;
  }

  static Future<bool?> updateCard(String deckId, dynamic params) async {
    try {
      final res = await ApiService.patch(
        Api.card,
        pathParams: {'id': deckId},
        params: params,
      );

      final data = res?.data;
      final isEmptyData =
          data == null ||
          (data is Map && data.isEmpty) ||
          (data is List && data.isEmpty) ||
          (data is String && data.isEmpty);
      if (isEmptyData) {
        return null; // 没有需要学习的卡片
      }

      return res?.isSuccess == true;
    } catch (e) {
      logger.e(e);
      return null;
    }
  }

  /// Permanently removes one card; fact and sibling cards are unchanged (API contract).
  static Future<ApiResponse?> deleteCard(String deckId, String cardId) async {
    try {
      return await ApiService.delete(
        Api.cardById,
        pathParams: {'id': deckId, 'cardId': cardId},
      );
    } catch (e) {
      logger.e(e);
      return null;
    }
  }

  /// Deletes a fact and its cards; on an import, hides a snapshot fact from
  /// this copy only (API contract).
  static Future<ApiResponse?> deleteFact(String deckId, String factId) {
    return ApiService.delete(
      Api.fact,
      pathParams: {'id': deckId, 'factId': factId},
    );
  }

  /// Updates a fact (`entries`, optional `fields` per API contract).
  static Future<ApiResponse?> updateFact(
    String deckId,
    String factId,
    Map<String, dynamic> body,
  ) async {
    final res = await ApiService.patch(
      Api.fact,
      pathParams: {'id': deckId, 'factId': factId},
      params: body,
    );
    return res;
  }

  /// Fact ids via `GET …/facts/ids`; `null` when the list cannot be read, so
  /// callers can tell a failure from a deck with no matching facts.
  ///
  /// With [unverifiedColumns], only facts still needing a human sign-off in
  /// those columns (`unverified_columns`).
  static Future<List<String>?> listFactIds(
    String deckId, {
    Set<int>? unverifiedColumns,
  }) async {
    final columns = unverifiedColumns?.toList()?..sort();
    final res = await ApiService.get(
      Api.factIds,
      pathParams: {'id': deckId},
      queryParams: columns == null || columns.isEmpty
          ? null
          : {'unverified_columns': columns.join(',')},
    );
    final data = res?.data;
    if (res?.isSuccess != true || data is! Map || data['fact_ids'] is! List) {
      return null;
    }
    return [
      for (final id in data['fact_ids'] as List)
        if (id != null) id.toString(),
    ];
  }

  /// Adds one or more facts (`facts`, optional `template` per API contract).
  static Future<ApiResponse?> addFacts(
    String deckId,
    String operation,
    Map<String, dynamic> body,
  ) async {
    try {
      return await ApiService.post(
        Api.factsWithOperation,
        pathParams: {'id': deckId, 'operation': operation},
        body: body,
      );
    } catch (e) {
      logger.e(e);
      return null;
    }
  }
}
