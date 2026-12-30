import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';

enum StudySyncType { review, hide, postpone }

enum StudySyncStatus { pending, failed }

/// One queued `PATCH /api/decks/{id}/card`, or `POST /api/decks/{id}/postpone`
/// for a postpone, flushed FIFO by [sequence].
class StudySyncOperation {
  const StudySyncOperation({
    required this.operationId,
    required this.sequence,
    required this.deckId,
    this.cardId = '',
    required this.type,
    required this.createdAt,
    this.interval,
    this.lastReview,
    this.hidden,
    this.steps,
    this.queueStart,
    this.attempts = 0,
    this.httpAttempts = 0,
    this.nextRetryAt = 0,
    this.status = StudySyncStatus.pending,
    this.lastError,
    this.maybeApplied = false,
  });

  final String operationId;
  final int sequence;
  final String deckId;

  /// Empty for a postpone, which moves the whole deck.
  final String cardId;
  final StudySyncType type;
  final int createdAt;
  final int? interval;

  /// For a postpone, the deck's latest review it was made at, null when the
  /// deck was never reviewed.
  final int? lastReview;
  final bool? hidden;

  /// Steps of an hour a postpone skips.
  final int? steps;

  /// For a postpone, the deck's earliest unseen due date it was made at.
  final int? queueStart;
  final int attempts;

  /// Attempts answered with a non-2xx HTTP status; network errors excluded.
  final int httpAttempts;
  final int nextRetryAt;
  final StudySyncStatus status;
  final String? lastError;

  /// A send got no response, so the server may have applied it already.
  final bool maybeApplied;

  /// Request body; review and hide never mix.
  Map<String, dynamic> toBody() => switch (type) {
    StudySyncType.review => {
      'card_id': cardId,
      'interval': interval,
      'last_review': lastReview,
    },
    StudySyncType.hide => {'card_id': cardId, 'hidden': hidden ?? true},
    StudySyncType.postpone => {
      'steps': steps,
      'latest_review': ?lastReview,
      'queue_start': ?queueStart,
      'postponed_at': createdAt,
    },
  };

  StudySyncOperation copyWith({
    int? attempts,
    int? httpAttempts,
    int? nextRetryAt,
    StudySyncStatus? status,
    String? lastError,
    bool clearLastError = false,
    bool? maybeApplied,
  }) => StudySyncOperation(
    operationId: operationId,
    sequence: sequence,
    deckId: deckId,
    cardId: cardId,
    type: type,
    createdAt: createdAt,
    interval: interval,
    lastReview: lastReview,
    hidden: hidden,
    steps: steps,
    queueStart: queueStart,
    attempts: attempts ?? this.attempts,
    httpAttempts: httpAttempts ?? this.httpAttempts,
    nextRetryAt: nextRetryAt ?? this.nextRetryAt,
    status: status ?? this.status,
    lastError: clearLastError ? null : (lastError ?? this.lastError),
    maybeApplied: maybeApplied ?? this.maybeApplied,
  );

  factory StudySyncOperation.fromJson(Map<String, dynamic> json) =>
      StudySyncOperation(
        operationId: '${json['operation_id'] ?? ''}',
        sequence: (json['sequence'] as num?)?.toInt() ?? 0,
        deckId: '${json['deck_id'] ?? ''}',
        cardId: '${json['card_id'] ?? ''}',
        type: switch (json['type']) {
          'hide' => StudySyncType.hide,
          'postpone' => StudySyncType.postpone,
          _ => StudySyncType.review,
        },
        createdAt: (json['created_at'] as num?)?.toInt() ?? 0,
        interval: (json['interval'] as num?)?.toInt(),
        lastReview: (json['last_review'] as num?)?.toInt(),
        hidden: json['hidden'] as bool?,
        steps: _stepsFromJson(json),
        queueStart: (json['queue_start'] as num?)?.toInt(),
        attempts: (json['attempts'] as num?)?.toInt() ?? 0,
        httpAttempts: (json['http_attempts'] as num?)?.toInt() ?? 0,
        nextRetryAt: (json['next_retry_at'] as num?)?.toInt() ?? 0,
        status: json['status'] == 'failed'
            ? StudySyncStatus.failed
            : StudySyncStatus.pending,
        lastError: json['last_error'] as String?,
        maybeApplied: json['maybe_applied'] == true,
      );

  /// Entries queued without `step_hours` counted steps of 12 hours.
  static int? _stepsFromJson(Map<String, dynamic> json) {
    final steps = (json['steps'] as num?)?.toInt();
    if (steps == null) return null;
    final stepHours = (json['step_hours'] as num?)?.toInt() ?? 12;
    return steps * stepHours ~/ postponeStepHours;
  }

  Map<String, dynamic> toJson() => {
    'operation_id': operationId,
    'sequence': sequence,
    'deck_id': deckId,
    'card_id': cardId,
    'type': type.name,
    'created_at': createdAt,
    'interval': interval,
    'last_review': lastReview,
    'hidden': hidden,
    'steps': steps,
    'step_hours': postponeStepHours,
    'queue_start': queueStart,
    'attempts': attempts,
    'http_attempts': httpAttempts,
    'next_retry_at': nextRetryAt,
    'status': status.name,
    'last_error': lastError,
    'maybe_applied': maybeApplied,
  };
}
