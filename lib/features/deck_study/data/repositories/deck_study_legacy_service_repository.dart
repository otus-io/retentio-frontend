import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/services/apis/card_service.dart';
import 'package:retentio/services/apis/deck_service.dart';
import 'package:retentio/services/apis/tag_service.dart';
import 'package:retentio/utils/log.dart';

typedef LoadNextDueCardFn =
    Future<NextDueCardResult> Function(
      String deckId, {
      String? tagId,
      StudyMode? mode,
    });
typedef LoadDeckTagsFn = Future<List<Tag>> Function({required String deckId});
typedef GetDeckDetailFn = Future<Deck> Function(String deckId);
typedef GetCardsStatsFn =
    Future<DeckCardsStats?> Function(String deckId, {String? tagId});
typedef ListCardsFn = Future<List<Card>> Function(String deckId);
typedef GetFactFn = Future<Fact?> Function(String deckId, String factId);

Future<List<Tag>> _defaultLoadDeckTags({required String deckId}) => TagService
    .of
    .getTags(usedOn: 'fact', deckId: deckId, unused: 'exclude', strict: true);

/// Adapter repository that bridges DeckStudy domain to existing legacy services.
/// Keeps old provider stack untouched while enabling feature-level BLoC wiring.
class DeckStudyLegacyServiceRepository implements DeckStudyRepository {
  DeckStudyLegacyServiceRepository({
    DeckService? deckService,
    LoadNextDueCardFn? loadNextDueCardFn,
    LoadDeckTagsFn? loadDeckTagsFn,
    GetDeckDetailFn? getDeckDetailFn,
    GetCardsStatsFn? getCardsStatsFn,
    ListCardsFn? listCardsFn,
    GetFactFn? getFactFn,
  }) : _deckService = deckService ?? DeckService.of,
       _loadNextDueCardFn = loadNextDueCardFn ?? CardService.getNextDueCard,
       _loadDeckTagsFn = loadDeckTagsFn ?? _defaultLoadDeckTags,
       _getDeckDetailFn = getDeckDetailFn,
       _getCardsStatsFn = getCardsStatsFn ?? CardService.getCardsStats,
       _listCardsFn = listCardsFn ?? CardService.listCards,
       _getFactFn = getFactFn ?? CardService.getFact;

  final DeckService _deckService;
  final LoadNextDueCardFn _loadNextDueCardFn;
  final LoadDeckTagsFn _loadDeckTagsFn;
  final GetDeckDetailFn? _getDeckDetailFn;
  final GetCardsStatsFn _getCardsStatsFn;
  final ListCardsFn _listCardsFn;
  final GetFactFn _getFactFn;

  /// Facts requested at the same time by [loadCards].
  static const _factBatch = 10;

  @override
  Future<bool> resyncLocalCopy(String deckId) async => false;

  @override
  Future<bool> isCardCurrent(String deckId, Card card) async => true;

  @override
  Future<DeckStudyLoadResult> loadNextDueCard({
    required String deckId,
    String? tagId,
    StudyMode? mode,
  }) async {
    NextDueCardResult response;
    try {
      response = await _loadNextDueCardFn(deckId, tagId: tagId, mode: mode);
    } catch (e, s) {
      logger.e(
        'loadNextDueCard failed for deck=$deckId, error=$e',
        stackTrace: s,
      );
      return const DeckStudyLoadResult(cardDetail: null, loadFailed: true);
    }
    final sinceResponse = Stopwatch()..start();

    var cardDetail = response.cardDetail;
    if (_shouldIgnoreCardDetailForStudy(cardDetail)) {
      logger.w('Ignoring hidden card in deck study: ${cardDetail!.card.id}');
      cardDetail = null;
    }

    var nextCardDetail = response.nextCardDetail;
    if (cardDetail == null ||
        _shouldIgnoreCardDetailForStudy(nextCardDetail) ||
        nextCardDetail?.card.id == cardDetail.card.id) {
      nextCardDetail = null;
    }

    // Always load stats so study UI can track live due (deck-wide or tag-scoped).
    final cardsStats = await _loadCardsStats(deckId, tagId);

    if (cardDetail != null) {
      return DeckStudyLoadResult(
        cardDetail: cardDetail,
        nextCardDetail: nextCardDetail,
        refreshedCardsCount: tagId != null ? cardsStats?.totalCards : null,
        refreshedDueCardsCount: cardsStats?.dueCards,
        latestReview: response.latestReview,
        postponeSuggested: response.postponeSuggested,
      );
    }

    if (tagId != null) {
      return DeckStudyLoadResult(
        cardDetail: null,
        refreshedCardsCount: cardsStats?.totalCards,
        refreshedDueCardsCount: cardsStats?.dueCards,
        latestReview: response.latestReview,
        postponeSuggested: response.postponeSuggested,
        more: response.more,
        sinceResponse: sinceResponse,
      );
    }

    return _emptyDeckWideResult(deckId, cardsStats, response, sinceResponse);
  }

  /// Deck-wide empty state: fills the counts card stats could not provide from
  /// deck detail so the study screen still shows real numbers.
  Future<DeckStudyLoadResult> _emptyDeckWideResult(
    String deckId,
    DeckCardsStats? cardsStats,
    NextDueCardResult response,
    Stopwatch sinceResponse,
  ) async {
    int? refreshedCardsCount = cardsStats?.totalCards;
    int? refreshedDueCardsCount = cardsStats?.dueCards;
    if (refreshedCardsCount == null || refreshedDueCardsCount == null) {
      try {
        final deck = await (_getDeckDetailFn ?? _deckService.getDeckDetail)(
          deckId,
        );
        refreshedCardsCount ??= deck.stats.cardsCount;
        refreshedDueCardsCount ??= deck.stats.dueCards;
      } catch (e, s) {
        logger.w(
          'Failed to refresh deck detail for empty-study state, deck=$deckId',
        );
        logger.e('deck detail refresh error: $e', stackTrace: s);
      }
    }

    return DeckStudyLoadResult(
      cardDetail: null,
      refreshedCardsCount: refreshedCardsCount,
      refreshedDueCardsCount: refreshedDueCardsCount,
      latestReview: response.latestReview,
      postponeSuggested: response.postponeSuggested,
      more: response.more,
      sinceResponse: sinceResponse,
    );
  }

  Future<DeckCardsStats?> _loadCardsStats(String deckId, String? tagId) async {
    try {
      return await _getCardsStatsFn(deckId, tagId: tagId);
    } catch (e, s) {
      logger.w(
        'Failed to load card stats deck=$deckId tag=${tagId ?? '(none)'}',
      );
      logger.e('card stats error: $e', stackTrace: s);
      return null;
    }
  }

  @override
  Future<List<Tag>> savedDeckTags(String deckId) async => const [];

  @override
  Future<List<Tag>> loadDeckTags({required String deckId}) async {
    try {
      return await _loadDeckTagsFn(deckId: deckId);
    } catch (e, s) {
      logger.e('loadDeckTags failed for deck=$deckId', stackTrace: s);
      rethrow;
    }
  }

  @override
  Future<List<Card>> loadCards(
    String deckId,
    bool Function(Card card) test,
  ) async {
    final cards = (await _listCardsFn(deckId)).where(test).toList();
    final factIds = {for (final c in cards) c.factId}.toList();
    final facts = <String, Fact>{};
    for (var i = 0; i < factIds.length; i += _factBatch) {
      final batch = factIds.skip(i).take(_factBatch);
      for (final fact in await Future.wait(
        batch.map((id) => _getFactFn(deckId, id)),
      )) {
        if (fact != null) facts[fact.id] = fact;
      }
    }
    if (cards.isNotEmpty && facts.isEmpty) throw StateError('no fact loaded');
    // A card stays listed without its content, so that it can still be unhidden.
    return [
      for (final c in cards)
        if (facts[c.factId] case final fact?) _withContent(c, fact) else c,
    ];
  }

  static Card _withContent(Card card, Fact fact) {
    List<CardSlot> side(int index) => [
      if (index < card.template.length)
        for (final i in card.template[index])
          if (i < fact.entries.length)
            CardSlot.fromJson({
              'text': fact.entries[i].text,
              'audio': fact.entries[i].audio,
              'image': fact.entries[i].image,
              'video': fact.entries[i].video,
            }),
    ];
    return card.copyWith(front: side(0), back: side(1));
  }

  /// The server takes any correction, so look at the card right before.
  Future<bool> _isCorrectable(DeckStudySubmitRequest request) async {
    try {
      return (await _listCardsFn(request.deckId)).any(
        (c) =>
            c.id == request.cardId && request.corrects(c.lastReview, c.dueDate),
      );
    } catch (e) {
      logger.w('card to correct not checked: $e');
      return false;
    }
  }

  @override
  Future<bool> submitCard(DeckStudySubmitRequest request) async {
    if (request.expectedDueDate != null && !await _isCorrectable(request)) {
      return false;
    }
    final body = <String, dynamic>{'card_id': request.cardId};
    if (request.type == DeckStudySubmitType.hide) {
      body['hidden'] = request.hidden ?? true;
    } else {
      body['interval'] = request.intervalSeconds;
      body['last_review'] = request.lastReviewSeconds;
    }

    final result = await CardService.updateCard(request.deckId, body);
    return result == true;
  }

  @override
  Future<bool> deleteCard({
    required String deckId,
    required String cardId,
  }) async {
    final response = await CardService.deleteCard(deckId, cardId);
    return response?.isSuccess == true;
  }

  @override
  Future<PostponePreview?> loadPostponePreview(String deckId) =>
      CardService.getPostponePreview(deckId);

  @override
  Future<PostponeOutcome> postpone({
    required String deckId,
    required int steps,
    required int? latestReview,
    required int? queueStart,
  }) => CardService.postpone(
    deckId,
    steps: steps,
    latestReview: latestReview,
    queueStart: queueStart,
  );
}

bool _shouldIgnoreCardDetailForStudy(CardDetail? response) =>
    response != null && response.card.hidden;
