import 'package:retentio/features/deck_study/data/daily_log.dart';
import 'package:retentio/features/deck_study/data/postpone_prompt_log.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/features/deck_study/domain/usecases/delete_study_card_usecase.dart';
import 'package:retentio/features/deck_study/domain/usecases/get_next_due_card_usecase.dart';
import 'package:retentio/features/deck_study/domain/usecases/load_deck_tags_usecase.dart';
import 'package:retentio/features/deck_study/domain/usecases/postpone_reviews_usecase.dart';
import 'package:retentio/features/deck_study/domain/usecases/submit_card_review_usecase.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_bloc.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_event.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/models/tag.dart';

class FakeDeckStudyRepository implements DeckStudyRepository {
  FakeDeckStudyRepository({
    List<DeckStudyLoadResult>? loadResults,
    this.deckTags = const [],
    this.submitShouldSucceed = true,
    this.deleteShouldSucceed = true,
    this.fallbackResult = const DeckStudyLoadResult(cardDetail: null),
  }) : _loadResults = List<DeckStudyLoadResult>.from(loadResults ?? const []);

  final List<DeckStudyLoadResult> _loadResults;
  final List<Tag> deckTags;
  bool submitShouldSucceed;

  /// When set, a submit answers with this instead.
  Future<bool>? submitAnswer;
  final bool deleteShouldSucceed;
  final DeckStudyLoadResult fallbackResult;

  int loadCalls = 0;
  int reviewSubmitCalls = 0;
  int hideSubmitCalls = 0;
  int deleteCalls = 0;
  final List<String> deletedCardIds = [];
  final List<String?> loadTagIds = [];
  final List<StudyMode?> loadModes = [];
  final List<String> resynced = [];
  final List<DeckStudySubmitRequest> submitRequests = [];

  @override
  Future<bool> resyncLocalCopy(String deckId) async {
    resynced.add(deckId);
    if (resyncError != null) throw resyncError!;
    return resyncResult;
  }

  /// Answers [isCardCurrent]; throw here for error cases.
  bool Function(Card card) cardCurrent = (_) => true;

  @override
  Future<bool> isCardCurrent(String deckId, Card card) async =>
      cardCurrent(card);

  Object? loadError;

  /// When set, loads answer with this instead of the load results.
  Future<DeckStudyLoadResult>? loadGate;
  bool resyncResult = false;
  Object? resyncError;

  /// Answers [savedDeckTags] and [loadDeckTags]; the latter defaults to
  /// [deckTags].
  List<Tag> savedTags = const [];
  Object? savedTagsError;
  Future<List<Tag>> Function()? loadTags;

  @override
  Future<List<Tag>> savedDeckTags(String deckId) async {
    if (savedTagsError != null) throw savedTagsError!;
    return savedTags;
  }

  @override
  Future<List<Tag>> loadDeckTags({required String deckId}) async {
    return loadTags == null ? deckTags : loadTags!();
  }

  @override
  Future<DeckStudyLoadResult> loadNextDueCard({
    required String deckId,
    String? tagId,
    StudyMode? mode,
  }) async {
    loadCalls += 1;
    loadTagIds.add(tagId);
    loadModes.add(mode);
    if (loadError != null) throw loadError!;
    if (loadGate != null) return loadGate!;
    if (_loadResults.isEmpty) return fallbackResult;
    final index = loadCalls - 1;
    if (index >= 0 && index < _loadResults.length) {
      return _loadResults[index];
    }
    return _loadResults.last;
  }

  /// Answers [loadCards] after its test; throw here for error cases.
  Future<List<Card>> Function() cards = () async => const [];

  @override
  Future<List<Card>> loadCards(
    String deckId,
    bool Function(Card card) test,
  ) async => (await cards()).where(test).toList();

  @override
  Future<bool> submitCard(DeckStudySubmitRequest request) async {
    submitRequests.add(request);
    if (request.type == DeckStudySubmitType.hide) {
      hideSubmitCalls += 1;
    } else {
      reviewSubmitCalls += 1;
    }
    return submitAnswer ?? submitShouldSucceed;
  }

  @override
  Future<bool> deleteCard({
    required String deckId,
    required String cardId,
  }) async {
    deleteCalls += 1;
    deletedCardIds.add(cardId);
    return deleteShouldSucceed;
  }

  /// Answers [loadPostponePreview]; throw or delay here for error cases.
  Future<PostponePreview?> Function() postponePreview = () async => null;
  Future<PostponeOutcome> Function() postponeOutcome = () async =>
      PostponeOutcome.applied;
  int previewCalls = 0;
  final List<({int steps, int? latestReview, int? queueStart})>
  postponeRequests = [];

  @override
  Future<PostponePreview?> loadPostponePreview(String deckId) {
    previewCalls += 1;
    return postponePreview();
  }

  @override
  Future<PostponeOutcome> postpone({
    required String deckId,
    required int steps,
    required int? latestReview,
    required int? queueStart,
  }) {
    postponeRequests.add((
      steps: steps,
      latestReview: latestReview,
      queueStart: queueStart,
    ));
    return postponeOutcome();
  }
}

class FakeDeckStudyBlocHarness {
  FakeDeckStudyBlocHarness._({required this.repository, required this.bloc});

  final FakeDeckStudyRepository repository;
  final DeckStudyBloc bloc;

  factory FakeDeckStudyBlocHarness({
    required String deckId,
    List<DeckStudyLoadResult>? loadResults,
    List<Tag> deckTags = const [],
    bool submitShouldSucceed = true,
    bool deleteShouldSucceed = true,
    DeckStudyLoadResult fallbackResult = const DeckStudyLoadResult(
      cardDetail: null,
    ),
    bool startImmediately = true,
    DateTime Function()? now,
    PostponePromptLog postponePromptLog = const PostponePromptLog(),
    DailyLog celebrationLog = const DailyLog('study_celebrated'),
  }) {
    final repository = FakeDeckStudyRepository(
      loadResults: loadResults,
      deckTags: deckTags,
      submitShouldSucceed: submitShouldSucceed,
      deleteShouldSucceed: deleteShouldSucceed,
      fallbackResult: fallbackResult,
    );

    final bloc = DeckStudyBloc(
      deckId: deckId,
      getNextDueCardUseCase: GetNextDueCardUseCase(repository),
      submitCardReviewUseCase: SubmitCardReviewUseCase(repository),
      deleteStudyCardUseCase: DeleteStudyCardUseCase(repository),
      loadDeckTagsUseCase: LoadDeckTagsUseCase(repository),
      postponeReviewsUseCase: PostponeReviewsUseCase(repository),
      now: now,
      postponePromptLog: postponePromptLog,
      celebrationLog: celebrationLog,
    );

    if (startImmediately) {
      bloc.add(const DeckStudyStarted());
    }

    return FakeDeckStudyBlocHarness._(repository: repository, bloc: bloc);
  }

  Future<void> dispose() => bloc.close();
}
