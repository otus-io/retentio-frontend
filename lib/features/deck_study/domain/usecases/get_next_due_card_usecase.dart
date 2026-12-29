import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/models/card.dart';

class GetNextDueCardUseCase {
  const GetNextDueCardUseCase(this._repository);

  final DeckStudyRepository _repository;

  Future<DeckStudyLoadResult> call({required String deckId, String? tagId}) {
    return _repository.loadNextDueCard(deckId: deckId, tagId: tagId);
  }

  Future<bool> resyncLocalCopy(String deckId) =>
      _repository.resyncLocalCopy(deckId);

  Future<bool> isCardCurrent(String deckId, Card card) =>
      _repository.isCardCurrent(deckId, card);
}
