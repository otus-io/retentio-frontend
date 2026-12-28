import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';

class PostponeReviewsUseCase {
  const PostponeReviewsUseCase(this._repository);

  final DeckStudyRepository _repository;

  Future<PostponePreview?> preview(String deckId) =>
      _repository.loadPostponePreview(deckId);

  Future<PostponeOutcome> call({
    required String deckId,
    required int steps,
    required int latestReview,
  }) async {
    final result = await _repository.postpone(
      deckId: deckId,
      steps: steps,
      latestReview: latestReview,
    );
    return result.outcome;
  }
}
