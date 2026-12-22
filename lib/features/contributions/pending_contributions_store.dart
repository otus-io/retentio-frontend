import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Client-side contribution outbox for imported decks (pending + sent history).
enum PendingContributionKind {
  edit,
  add,
  deckTags,
  factTags,
  template,
  fieldRename,
  description,
  report,
}

extension PendingContributionKindX on PendingContributionKind {
  String get wireName => switch (this) {
    PendingContributionKind.edit => 'edit',
    PendingContributionKind.add => 'add',
    PendingContributionKind.deckTags => 'deck_tags',
    PendingContributionKind.factTags => 'fact_tags',
    PendingContributionKind.template => 'template',
    PendingContributionKind.fieldRename => 'field_rename',
    PendingContributionKind.description => 'description',
    PendingContributionKind.report => 'report',
  };

  static PendingContributionKind? tryParse(String? raw) {
    return switch (raw) {
      'edit' => PendingContributionKind.edit,
      'add' => PendingContributionKind.add,
      'deck_tags' => PendingContributionKind.deckTags,
      'fact_tags' => PendingContributionKind.factTags,
      'template' => PendingContributionKind.template,
      'field_rename' => PendingContributionKind.fieldRename,
      'description' => PendingContributionKind.description,
      'report' => PendingContributionKind.report,
      _ => null,
    };
  }
}

class PendingContributionItem {
  const PendingContributionItem({
    required this.id,
    required this.kind,
    required this.savedAt,
    this.factId,
    this.preview,
    this.addTags,
    this.removeTags,
    this.proposedFields,
    this.proposedFieldTags,
    this.publishedFields,
    this.publishedFieldTags,
    this.proposedDescription,
    this.message,
  });

  final String id;
  final PendingContributionKind kind;
  final DateTime savedAt;
  final String? factId;
  final String? preview;
  final List<String>? addTags;
  final List<String>? removeTags;
  final List<String>? proposedFields;
  final List<String>? proposedFieldTags;

  /// The columns a field suggestion was made against.
  final List<String>? publishedFields;
  final List<String>? publishedFieldTags;
  final String? proposedDescription;
  final String? message;

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.wireName,
    'savedAt': savedAt.toIso8601String(),
    if (factId != null) 'factId': factId,
    if (preview != null) 'preview': preview,
    if (addTags != null) 'addTags': addTags,
    if (removeTags != null) 'removeTags': removeTags,
    if (proposedFields != null) 'proposedFields': proposedFields,
    if (proposedFieldTags != null) 'proposedFieldTags': proposedFieldTags,
    if (publishedFields != null) 'publishedFields': publishedFields,
    if (publishedFieldTags != null) 'publishedFieldTags': publishedFieldTags,
    if (proposedDescription != null) 'proposedDescription': proposedDescription,
    if (message != null) 'message': message,
  };

  factory PendingContributionItem.fromJson(Map<String, dynamic> json) {
    final kind =
        PendingContributionKindX.tryParse(json['kind']?.toString()) ??
        PendingContributionKind.edit;
    return PendingContributionItem(
      id: json['id']?.toString() ?? '',
      kind: kind,
      savedAt:
          DateTime.tryParse(json['savedAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      factId: json['factId']?.toString(),
      preview: json['preview']?.toString(),
      addTags: _stringList(json['addTags']),
      removeTags: _stringList(json['removeTags']),
      proposedFields: _stringList(json['proposedFields']),
      proposedFieldTags: _stringList(json['proposedFieldTags']),
      publishedFields: _stringList(json['publishedFields']),
      publishedFieldTags: _stringList(json['publishedFieldTags']),
      proposedDescription: json['proposedDescription']?.toString(),
      message: json['message']?.toString(),
    );
  }

  static List<String>? _stringList(dynamic raw) {
    if (raw is! List) return null;
    return raw.map((e) => e.toString()).toList();
  }
}

class SentContributionItem {
  const SentContributionItem({
    required this.id,
    required this.kind,
    required this.sentAt,
    this.factId,
    this.preview,
    this.message,
    this.contributionId,
  });

  final String id;
  final PendingContributionKind kind;
  final DateTime sentAt;
  final String? factId;
  final String? preview;
  final String? message;
  final String? contributionId;

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.wireName,
    'sentAt': sentAt.toIso8601String(),
    if (factId != null) 'factId': factId,
    if (preview != null) 'preview': preview,
    if (message != null) 'message': message,
    if (contributionId != null) 'contributionId': contributionId,
  };

  factory SentContributionItem.fromJson(Map<String, dynamic> json) {
    final kind =
        PendingContributionKindX.tryParse(json['kind']?.toString()) ??
        PendingContributionKind.edit;
    return SentContributionItem(
      id: json['id']?.toString() ?? '',
      kind: kind,
      sentAt:
          DateTime.tryParse(json['sentAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      factId: json['factId']?.toString(),
      preview: json['preview']?.toString(),
      message: json['message']?.toString(),
      contributionId: json['contributionId']?.toString(),
    );
  }
}

class PendingContributionsStore {
  PendingContributionsStore._();
  static final PendingContributionsStore of = PendingContributionsStore._();

  static const _pendingPrefix = 'retentio_pending_contribs_v2:';
  static const _sentPrefix = 'retentio_sent_contribs_v1:';

  String _pendingKey(String deckId) => '$_pendingPrefix$deckId';
  String _sentKey(String deckId) => '$_sentPrefix$deckId';

  /// Tail of each deck's queue of mutations.
  final Map<String, Future<void>> _queues = {};

  /// Runs [body] after every earlier mutation of [deckId] finishes, so each
  /// read-modify-write of the deck's rows sees the previous one's result.
  /// Different decks don't wait on each other.
  Future<T> _serialized<T>(String deckId, Future<T> Function() body) {
    final result = (_queues[deckId] ?? Future<void>.value()).then(
      (_) => body(),
    );
    final tail = result.then<void>((_) {}, onError: (_) {});
    _queues[deckId] = tail;
    tail.whenComplete(() {
      if (identical(_queues[deckId], tail)) _queues.remove(deckId);
    });
    return result;
  }

  String itemId(PendingContributionKind kind, {String? factId}) {
    if (kind == PendingContributionKind.deckTags ||
        kind == PendingContributionKind.fieldRename ||
        kind == PendingContributionKind.description) {
      return kind.wireName;
    }
    if (factId != null && factId.isNotEmpty) {
      return '${kind.wireName}:$factId';
    }
    return kind.wireName;
  }

  Future<List<PendingContributionItem>> listPending(String deckId) async {
    final items = await _readPending(deckId);
    items.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return items;
  }

  Future<int> countPending(String deckId) async {
    return (await _readPending(deckId)).length;
  }

  Future<List<SentContributionItem>> listSent(String deckId) async {
    final items = await _readSent(deckId);
    items.sort((a, b) => b.sentAt.compareTo(a.sentAt));
    return items;
  }

  Future<List<PendingContributionItem>> upsert({
    required String deckId,
    required PendingContributionKind kind,
    String? factId,
    String? preview,
    List<String>? addTags,
    List<String>? removeTags,
    List<String>? proposedFields,
    List<String>? proposedFieldTags,
    List<String>? publishedFields,
    List<String>? publishedFieldTags,
    String? proposedDescription,
    String? message,
    String? id,
  }) => _serialized(deckId, () async {
    final pendingId = id ?? itemId(kind, factId: factId);
    final next = PendingContributionItem(
      id: pendingId,
      kind: kind,
      factId: factId,
      preview: preview,
      addTags: addTags,
      removeTags: removeTags,
      proposedFields: proposedFields,
      proposedFieldTags: proposedFieldTags,
      publishedFields: publishedFields,
      publishedFieldTags: publishedFieldTags,
      proposedDescription: proposedDescription,
      message: message,
      savedAt: DateTime.now().toUtc(),
    );
    final prev = await _readPending(deckId);
    final filtered = prev.where((r) => r.id != pendingId).toList();
    await _writePending(deckId, [next, ...filtered]);
    return listPending(deckId);
  });

  /// Replaces only the note of the stored row [pendingId], keeping its
  /// current fields and saved time. Returns the updated row, or null (and
  /// writes nothing) when the row is gone.
  Future<PendingContributionItem?> updateMessage(
    String deckId,
    String pendingId,
    String message,
  ) => _serialized(deckId, () async {
    final rows = await _readPending(deckId);
    final r = rows.where((row) => row.id == pendingId).firstOrNull;
    if (r == null) return null;
    final updated = PendingContributionItem(
      id: r.id,
      kind: r.kind,
      savedAt: r.savedAt,
      factId: r.factId,
      preview: r.preview,
      addTags: r.addTags,
      removeTags: r.removeTags,
      proposedFields: r.proposedFields,
      proposedFieldTags: r.proposedFieldTags,
      publishedFields: r.publishedFields,
      publishedFieldTags: r.publishedFieldTags,
      proposedDescription: r.proposedDescription,
      message: message,
    );
    await _writePending(deckId, [
      for (final row in rows) row.id == pendingId ? updated : row,
    ]);
    return updated;
  });

  Future<List<PendingContributionItem>> remove(
    String deckId,
    String pendingId,
  ) => _serialized(deckId, () async {
    final next = (await _readPending(
      deckId,
    )).where((r) => r.id != pendingId).toList();
    await _writePending(deckId, next);
    return listPending(deckId);
  });

  Future<void> clearPending(String deckId) =>
      _serialized(deckId, () => _writePending(deckId, []));

  /// Moves a pending row into sent history.
  ///
  /// Not atomic across SharedPreferences keys: read pending → remove pending →
  /// write sent are separate writes. If the process dies between remove and
  /// write-sent, the staged item can be lost.
  ///
  /// With [submitted], the row is removed only while it is still that
  /// version (same [PendingContributionItem.savedAt]); a row re-staged during
  /// the send stays pending, and the history records [submitted].
  Future<void> markAsSent(
    String deckId,
    String pendingId, {
    String? contributionId,
    String? message,
    PendingContributionItem? submitted,
  }) => _serialized(deckId, () async {
    final pendingList = await _readPending(deckId);
    final stored = pendingList.where((r) => r.id == pendingId).firstOrNull;
    final replaced =
        submitted != null &&
        stored != null &&
        !stored.savedAt.isAtSameMomentAs(submitted.savedAt);
    if (stored != null && !replaced) {
      await _writePending(deckId, [
        for (final r in pendingList)
          if (r.id != pendingId) r,
      ]);
    }
    final pending = submitted ?? stored;
    if (pending == null) return;
    final row = SentContributionItem(
      id: '${pending.kind.wireName}:${pending.factId ?? 'deck'}:${DateTime.now().millisecondsSinceEpoch}',
      kind: pending.kind,
      factId: pending.factId,
      preview: pending.preview,
      message: message ?? pending.message,
      contributionId: contributionId,
      sentAt: DateTime.now().toUtc(),
    );
    final sent = [row, ...await _readSent(deckId)].take(200).toList();
    await _writeSent(deckId, sent);
  });

  static String? previewFromEntryTexts(Iterable<String> texts) {
    for (final raw in texts) {
      final t = raw.trim();
      if (t.isEmpty) continue;
      if (t.length <= 80) return t;
      return '${t.substring(0, 77)}…';
    }
    return null;
  }

  Future<List<PendingContributionItem>> _readPending(String deckId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingKey(deckId));
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = json.decode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map(
            (e) =>
                PendingContributionItem.fromJson(Map<String, dynamic>.from(e)),
          )
          .where((e) => e.id.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writePending(
    String deckId,
    List<PendingContributionItem> items,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _pendingKey(deckId);
    if (items.isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(
      key,
      json.encode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<SentContributionItem>> _readSent(String deckId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sentKey(deckId));
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = json.decode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map(
            (e) => SentContributionItem.fromJson(Map<String, dynamic>.from(e)),
          )
          .where((e) => e.id.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeSent(
    String deckId,
    List<SentContributionItem> items,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _sentKey(deckId);
    if (items.isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(
      key,
      json.encode(items.map((e) => e.toJson()).toList()),
    );
  }
}
