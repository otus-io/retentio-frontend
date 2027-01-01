import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_fact.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';

/// Account-scoped local storage for offline study. All methods act on the
/// account the store was opened for.
abstract class OfflineLearningStore {
  Future<OfflineDeck?> getDeck(String deckId);
  Future<List<OfflineDeck>> getDecks();
  Future<void> putDeck(OfflineDeck deck);

  /// Replaces the deck row with what [change] makes of the current one, in one
  /// step, so no other write or removal is lost in between. Writes nothing
  /// when [change] returns null. Returns the row written.
  Future<OfflineDeck?> updateDeck(
    String deckId,
    OfflineDeck? Function(OfflineDeck? current) change,
  );

  Future<List<OfflineCard>> getCards(String deckId);
  Future<OfflineCard?> getCard(String deckId, String cardId);

  /// Upserts by card id.
  Future<void> putCards(List<OfflineCard> cards);

  /// Replaces a stored card with what [change] makes of it and the deck's
  /// queued operations, in one step like [updateDeck]. Writes nothing when the
  /// card is gone or [change] returns null.
  Future<void> updateCard(
    String deckId,
    String cardId,
    OfflineCard? Function(OfflineCard card, List<StudySyncOperation> queued)
    change,
  );

  /// Saves and deletes the cards that [change] picks from the deck's cards and
  /// queued operations, in one step like [updateDeck].
  Future<void> changeCards(
    String deckId,
    ({List<OfflineCard> put, List<String> delete}) Function(
      List<OfflineCard> cards,
      List<StudySyncOperation> queued,
    )
    change,
  );
  Future<void> deleteCard(String deckId, String cardId);
  Future<void> deleteCards(String deckId, Iterable<String> cardIds);

  Future<List<OfflineFact>> getFacts(String deckId);

  /// Facts of every deck, also of decks whose first download has not finished
  /// (no deck row yet), and staged facts.
  Future<List<OfflineFact>> getAllFacts();

  /// Upserts by fact id.
  Future<void> putFacts(List<OfflineFact> facts);
  Future<void> deleteFacts(String deckId, Iterable<String> factIds);

  /// Facts fetched by an unfinished refresh of a study-ready deck, kept apart
  /// from [getFacts] so study never reads them.
  Future<List<OfflineFact>> getStagedFacts(String deckId);
  Future<void> putStagedFacts(List<OfflineFact> facts);
  Future<void> deleteStagedFacts(String deckId);

  /// Absolute path of a downloaded media file, or null when not cached.
  Future<String?> getMediaPath(String mediaId);

  /// Every cached media file of the account (media key → absolute path).
  Future<Map<String, String>> getMediaPaths();
  Future<void> putMediaPath(String mediaId, String localPath);
  Future<void> deleteMedia(String mediaId);

  /// Progress of an unfinished download of [deckId], kept across app restarts;
  /// null when none is saved.
  Future<Map<String, dynamic>?> getDownloadCheckpoint(String deckId);
  Future<void> putDownloadCheckpoint(
    String deckId,
    Map<String, dynamic> checkpoint,
  );
  Future<void> deleteDownloadCheckpoint(String deckId);

  /// Deletes the deck with its facts (also staged), cards, queued operations and download
  /// checkpoint.
  Future<void> removeDeck(String deckId);

  /// Writes the updated cards and their queued operation together, so a killed
  /// process never keeps one without the other.
  Future<void> applyLocalChange(List<OfflineCard> cards, StudySyncOperation op);

  /// [applyLocalChange] for the whole deck in one step, so that a review
  /// confirmed meanwhile is not undone. Null from [change] writes nothing, and
  /// without an operation only the cards are written, also all or none.
  Future<void> applyDeckChange(
    String deckId,
    (List<OfflineCard>, StudySyncOperation?)? Function(
      OfflineDeck? deck,
      List<OfflineCard> cards,
    )
    change,
  );

  /// Next value for [StudySyncOperation.sequence].
  Future<int> nextSequence();

  /// All queued operations ordered by [StudySyncOperation.sequence].
  Future<List<StudySyncOperation>> getOperations();
  Future<void> updateOperation(StudySyncOperation op);
  Future<void> removeOperation(String operationId);

  /// Deletes every row of this account, including queued operations.
  Future<void> clear();
}
