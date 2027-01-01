import 'dart:convert';

import 'package:hive_ce/hive.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_fact.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/features/offline_learning/domain/repositories/offline_learning_store.dart';
import 'package:retentio/utils/log.dart';

/// Hive-backed [OfflineLearningStore] storing plain JSON maps, with every key
/// prefixed by `'$accountId:'`.
///
/// Cards and sync operations share the `offline_study` box (instead of
/// separate `offline_cards` / `offline_sync_queue` boxes) because Hive has no
/// cross-box transaction: [applyLocalChange] writes all rows in one `putAll`.
/// A killed process can still tear that write, so a single row holding all of
/// them goes first, and [open] writes the rows again when it finds that one.
class HiveOfflineLearningStore implements OfflineLearningStore {
  HiveOfflineLearningStore({
    required this.accountId,
    required Box<dynamic> decks,
    required Box<dynamic> facts,
    required Box<dynamic> media,
    required Box<dynamic> study,
    required Box<dynamic> meta,
  }) : _decks = decks,
       _facts = facts,
       _media = media,
       _study = study,
       _meta = meta;

  static const decksBox = 'offline_decks';
  static const factsBox = 'offline_facts';
  static const mediaBox = 'offline_media';
  static const studyBox = 'offline_study';
  static const metaBox = 'offline_sync_meta';

  final String accountId;
  final Box<dynamic> _decks;
  final Box<dynamic> _facts;
  final Box<dynamic> _media;
  final Box<dynamic> _study;
  final Box<dynamic> _meta;

  /// An already open box is reused as is, whatever cipher it was opened with,
  /// so production must always pass the cipher on the first open of a process
  /// (only `OfflineLearningSessions` opens these boxes).
  static Future<HiveOfflineLearningStore> open({
    required String accountId,
    HiveCipher? cipher,
  }) async {
    Future<Box<dynamic>> openBox(String name) async => Hive.isBoxOpen(name)
        ? Hive.box<dynamic>(name)
        : Hive.openBox<dynamic>(name, encryptionCipher: cipher);
    final store = HiveOfflineLearningStore(
      accountId: accountId,
      decks: await openBox(decksBox),
      facts: await openBox(factsBox),
      media: await openBox(mediaBox),
      study: await openBox(studyBox),
      meta: await openBox(metaBox),
    );
    await store._finishTornChange();
    return store;
  }

  /// Nothing else was written after the torn change, so its rows are current.
  Future<void> _finishTornChange() async {
    final rows = _study.get(_changeKey);
    if (rows == null) return;
    await _study.putAll(_json(rows));
    await _study.delete(_changeKey);
  }

  String get _changeKey => '$accountId:change';
  String get _seqKey => '$accountId:seq';
  String _deckKey(String deckId) => '$accountId:deck:$deckId';
  String _factPrefix(String deckId) => '$accountId:fact:$deckId:';
  String _stagedFactPrefix(String deckId) => '$accountId:staged_fact:$deckId:';
  String _cardPrefix(String deckId) => '$accountId:card:$deckId:';
  String _cardKey(OfflineCard c) => '${_cardPrefix(c.deckId)}${c.id}';
  String get _syncPrefix => '$accountId:sync:';
  String _syncKey(String operationId) => '$_syncPrefix$operationId';
  String _mediaKey(String mediaId) => '$accountId:media:$mediaId';
  String _checkpointKey(String deckId) =>
      '$accountId:download_checkpoint:$deckId';

  static Map<String, dynamic> _json(dynamic value) =>
      Map<String, dynamic>.from(value as Map);

  static Iterable<Map<String, dynamic>> _rows(
    Box<dynamic> box,
    String prefix,
  ) => box.keys
      .whereType<String>()
      .where((k) => k.startsWith(prefix))
      .map((k) => _json(box.get(k)));

  @override
  Future<OfflineDeck?> getDeck(String deckId) async => _deck(deckId);

  OfflineDeck? _deck(String deckId) {
    final value = _decks.get(_deckKey(deckId));
    return value == null ? null : OfflineDeck.fromJson(_json(value));
  }

  @override
  Future<List<OfflineDeck>> getDecks() async =>
      _rows(_decks, '$accountId:deck:').map(OfflineDeck.fromJson).toList();

  @override
  Future<void> putDeck(OfflineDeck deck) =>
      _decks.put(_deckKey(deck.id), deck.toJson());

  /// Nothing is awaited before the put, which changes the box in memory first.
  @override
  Future<OfflineDeck?> updateDeck(
    String deckId,
    OfflineDeck? Function(OfflineDeck? current) change,
  ) async {
    final deck = change(_deck(deckId));
    if (deck != null) await putDeck(deck);
    return deck;
  }

  @override
  Future<List<OfflineCard>> getCards(String deckId) async => _cards(deckId);

  List<OfflineCard> _cards(String deckId) =>
      _rows(_study, _cardPrefix(deckId)).map(OfflineCard.fromJson).toList()
        ..sort((a, b) => a.id.compareTo(b.id));

  @override
  Future<OfflineCard?> getCard(String deckId, String cardId) async =>
      _card(deckId, cardId);

  OfflineCard? _card(String deckId, String cardId) {
    final value = _study.get('${_cardPrefix(deckId)}$cardId');
    return value == null ? null : OfflineCard.fromJson(_json(value));
  }

  @override
  Future<void> putCards(List<OfflineCard> cards) =>
      _putStudy({for (final c in cards) _cardKey(c): c.toJson()});

  /// Blanks the row of a finished change in the same write, since [open] would
  /// undo these [rows] with it: neither is stored without the other.
  Future<void> _putStudy(Map<String, dynamic> rows) =>
      _study.putAll({_changeKey: null, ...rows});

  /// See [_putStudy].
  Future<void> _deleteStudy(Iterable<String> keys) =>
      _study.deleteAll([_changeKey, ...keys]);

  /// Nothing is awaited before the put, see [updateDeck].
  @override
  Future<void> updateCard(
    String deckId,
    String cardId,
    OfflineCard? Function(OfflineCard card, List<StudySyncOperation> queued)
    change,
  ) async {
    final card = _card(deckId, cardId);
    if (card == null) return;
    final changed = change(card, [
      for (final op in _operations())
        if (op.deckId == deckId) op,
    ]);
    if (changed != null) await putCards([changed]);
  }

  /// Nothing is awaited before both writes, see [updateDeck].
  @override
  Future<void> changeCards(
    String deckId,
    ({List<OfflineCard> put, List<String> delete}) Function(
      List<OfflineCard> cards,
      List<StudySyncOperation> queued,
    )
    change,
  ) async {
    final changed = change(_cards(deckId), [
      for (final op in _operations())
        if (op.deckId == deckId) op,
    ]);
    await Future.wait([
      if (changed.put.isNotEmpty) putCards(changed.put),
      if (changed.delete.isNotEmpty) deleteCards(deckId, changed.delete),
    ]);
  }

  @override
  Future<void> deleteCard(String deckId, String cardId) =>
      deleteCards(deckId, [cardId]);

  @override
  Future<void> deleteCards(String deckId, Iterable<String> cardIds) =>
      _deleteStudy([for (final id in cardIds) '${_cardPrefix(deckId)}$id']);

  @override
  Future<List<OfflineFact>> getFacts(String deckId) async =>
      _rows(_facts, _factPrefix(deckId)).map(OfflineFact.fromJson).toList();

  @override
  Future<List<OfflineFact>> getAllFacts() async => [
    for (final prefix in ['$accountId:fact:', '$accountId:staged_fact:'])
      ..._rows(_facts, prefix).map(OfflineFact.fromJson),
  ];

  @override
  Future<void> putFacts(List<OfflineFact> facts) => _facts.putAll({
    for (final f in facts) '${_factPrefix(f.deckId)}${f.id}': f.toJson(),
  });

  @override
  Future<void> deleteFacts(String deckId, Iterable<String> factIds) =>
      _facts.deleteAll([for (final id in factIds) '${_factPrefix(deckId)}$id']);

  @override
  Future<List<OfflineFact>> getStagedFacts(String deckId) async => _rows(
    _facts,
    _stagedFactPrefix(deckId),
  ).map(OfflineFact.fromJson).toList();

  @override
  Future<void> putStagedFacts(List<OfflineFact> facts) => _facts.putAll({
    for (final f in facts) '${_stagedFactPrefix(f.deckId)}${f.id}': f.toJson(),
  });

  @override
  Future<void> deleteStagedFacts(String deckId) =>
      _facts.deleteAll(_keys(_facts, _stagedFactPrefix(deckId)));

  @override
  Future<String?> getMediaPath(String mediaId) async =>
      _media.get(_mediaKey(mediaId)) as String?;

  @override
  Future<Map<String, String>> getMediaPaths() async {
    final prefix = '$accountId:media:';
    return {
      for (final key in _keys(_media, prefix))
        key.substring(prefix.length): _media.get(key) as String,
    };
  }

  @override
  Future<void> putMediaPath(String mediaId, String localPath) =>
      _media.put(_mediaKey(mediaId), localPath);

  @override
  Future<void> deleteMedia(String mediaId) => _media.delete(_mediaKey(mediaId));

  @override
  Future<Map<String, dynamic>?> getDownloadCheckpoint(String deckId) async {
    final value = _meta.get(_checkpointKey(deckId)) as String?;
    return value == null ? null : _json(jsonDecode(value));
  }

  @override
  Future<void> putDownloadCheckpoint(
    String deckId,
    Map<String, dynamic> checkpoint,
  ) => _meta.put(_checkpointKey(deckId), jsonEncode(checkpoint));

  @override
  Future<void> deleteDownloadCheckpoint(String deckId) =>
      _meta.delete(_checkpointKey(deckId));

  @override
  Future<void> removeDeck(String deckId) async {
    await deleteDownloadCheckpoint(deckId);
    await _decks.delete(_deckKey(deckId));
    await _facts.deleteAll(_keys(_facts, _factPrefix(deckId)));
    await deleteStagedFacts(deckId);
    final ops = [
      for (final op in await getOperations())
        if (op.deckId == deckId) _syncKey(op.operationId),
    ];
    await _deleteStudy([..._keys(_study, _cardPrefix(deckId)), ...ops]);
  }

  static List<String> _keys(Box<dynamic> box, String prefix) =>
      box.keys.whereType<String>().where((k) => k.startsWith(prefix)).toList();

  @override
  Future<void> applyLocalChange(
    List<OfflineCard> cards,
    StudySyncOperation op,
  ) => _applyChange(cards, op);

  /// Writes all rows or none, see [_finishTornChange].
  Future<void> _applyChange(List<OfflineCard> cards, StudySyncOperation? op) {
    final rows = {
      if (op != null) _syncKey(op.operationId): op.toJson(),
      for (final c in cards) _cardKey(c): c.toJson(),
    };
    // The change row is blanked right behind the rows: a later write in between
    // would be undone by writing the rows again. Its key stays in the box, so a
    // delete that follows drops it too, see [_deleteStudy].
    return Future.wait([
      _study.putAll({_changeKey: rows, ...rows}),
      // The change is stored without it, see [_putStudy].
      _study
          .put(_changeKey, null)
          .then<void>(
            (_) {},
            onError: (Object e) => logger.w('Change row not dropped: $e'),
          ),
    ]);
  }

  /// Nothing is awaited before the put, see [updateDeck].
  @override
  Future<void> applyDeckChange(
    String deckId,
    (List<OfflineCard>, StudySyncOperation?)? Function(
      OfflineDeck? deck,
      List<OfflineCard> cards,
    )
    change,
  ) async {
    final changed = change(_deck(deckId), _cards(deckId));
    if (changed == null) return;
    final (cards, op) = changed;
    await _applyChange(cards, op);
  }

  @override
  Future<int> nextSequence() async {
    final next = ((_meta.get(_seqKey) as int?) ?? 0) + 1;
    await _meta.put(_seqKey, next);
    return next;
  }

  @override
  Future<List<StudySyncOperation>> getOperations() async => _operations();

  List<StudySyncOperation> _operations() =>
      _rows(_study, _syncPrefix).map(StudySyncOperation.fromJson).toList()
        ..sort((a, b) => a.sequence.compareTo(b.sequence));

  @override
  Future<void> updateOperation(StudySyncOperation op) =>
      _putStudy({_syncKey(op.operationId): op.toJson()});

  @override
  Future<void> removeOperation(String operationId) =>
      _deleteStudy([_syncKey(operationId)]);

  @override
  Future<void> clear() async {
    for (final box in [_decks, _facts, _media, _study, _meta]) {
      await box.deleteAll(_keys(box, '$accountId:'));
    }
  }
}
