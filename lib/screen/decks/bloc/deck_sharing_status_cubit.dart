import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/core/network/connectivity_service.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/services/apis/deck_catalog_service.dart';
import 'package:retentio/services/apis/deck_publish_service.dart';

/// Which list-card affordances should flash for unpublished / unsynced changes,
/// which source decks have open importer contributions, and which import decks
/// have author feedback the contributor has not seen.
class DeckSharingStatusState {
  const DeckSharingStatusState({
    this.flashingDeckIds = const {},
    this.openContributionDeckIds = const {},
    this.contributionFeedbackDeckIds = const {},
    this.openSuggestionDeckIds = const {},
  });

  final Set<String> flashingDeckIds;
  final Set<String> openContributionDeckIds;

  /// Source deck ids with an open shared-suggestions item, which has its own sheet.
  final Set<String> openSuggestionDeckIds;

  /// Import deck ids whose source author acted on the user's contributions.
  final Set<String> contributionFeedbackDeckIds;

  bool shouldFlash(String deckId) => flashingDeckIds.contains(deckId);

  bool hasOpenContributions(String deckId) =>
      openContributionDeckIds.contains(deckId);

  bool hasOpenSuggestions(String deckId) =>
      openSuggestionDeckIds.contains(deckId);

  bool hasContributionFeedback(String deckId) =>
      contributionFeedbackDeckIds.contains(deckId);

  DeckSharingStatusState copyWith({
    Set<String>? flashingDeckIds,
    Set<String>? openContributionDeckIds,
    Set<String>? contributionFeedbackDeckIds,
    Set<String>? openSuggestionDeckIds,
  }) {
    return DeckSharingStatusState(
      flashingDeckIds: flashingDeckIds ?? this.flashingDeckIds,
      openContributionDeckIds:
          openContributionDeckIds ?? this.openContributionDeckIds,
      contributionFeedbackDeckIds:
          contributionFeedbackDeckIds ?? this.contributionFeedbackDeckIds,
      openSuggestionDeckIds:
          openSuggestionDeckIds ?? this.openSuggestionDeckIds,
    );
  }
}

/// Polls publish-preview and open contribution inbox (published sources),
/// and updates summary (imports), every 60s.
/// Offline it neither polls nor shows badges.
class DeckSharingStatusCubit extends Cubit<DeckSharingStatusState> {
  DeckSharingStatusCubit({Future<bool> Function()? isOnline})
    : _isOnline = isOnline ?? hasNetworkConnection,
      super(const DeckSharingStatusState());

  final Future<bool> Function() _isOnline;

  static const _pollInterval = Duration(seconds: 60);

  Timer? _timer;
  List<Deck> _decks = const [];
  bool _disposed = false;
  bool _refreshing = false;

  void setDecks(List<Deck> decks) {
    _decks = List<Deck>.from(decks);
  }

  void startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(_pollInterval, (_) => refresh());
    unawaited(refresh());
  }

  void stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  void markDirty(String deckId) {
    if (_disposed || deckId.isEmpty) return;
    emit(state.copyWith(flashingDeckIds: {...state.flashingDeckIds, deckId}));
  }

  void clear(String deckId) {
    if (_disposed || deckId.isEmpty) return;
    final next = {...state.flashingDeckIds}..remove(deckId);
    emit(state.copyWith(flashingDeckIds: next));
  }

  void markOpenContributions(String deckId) {
    if (_disposed || deckId.isEmpty) return;
    emit(
      state.copyWith(
        openContributionDeckIds: {...state.openContributionDeckIds, deckId},
      ),
    );
  }

  void clearOpenContributions(String deckId) {
    if (_disposed || deckId.isEmpty) return;
    final next = {...state.openContributionDeckIds}..remove(deckId);
    emit(state.copyWith(openContributionDeckIds: next));
  }

  Future<void> refresh() async {
    if (_disposed || _refreshing) return;
    _refreshing = true;
    final previousFlash = state.flashingDeckIds;
    final previousContrib = state.openContributionDeckIds;
    final previousSuggest = state.openSuggestionDeckIds;
    try {
      final nextFlash = <String>{};
      final nextContrib = <String>{};
      final nextSuggest = <String>{};
      if (_decks.isNotEmpty &&
          !await _isOnline().catchError((Object _) => true)) {
        if (!_disposed) {
          emit(
            state.copyWith(
              flashingDeckIds: nextFlash,
              openContributionDeckIds: nextContrib,
              contributionFeedbackDeckIds: const {},
              openSuggestionDeckIds: const {},
            ),
          );
        }
        return;
      }
      final feedbackFuture = _contributionFeedbackDeckIds();
      await Future.wait(
        _decks.map((deck) async {
          if (deck.isImported) {
            try {
              final summary = await DeckCatalogService.of.getDeckUpdatesSummary(
                deck.id,
              );
              if (summary.hasUpdates) nextFlash.add(deck.id);
            } catch (_) {
              if (previousFlash.contains(deck.id)) {
                nextFlash.add(deck.id);
              }
            }
            return;
          }

          if (!deck.isPublishedSource) return;

          try {
            final preview = await DeckPublishService.of.getPublishPreview(
              deck.id,
            );
            if (preview.hasUnpublishedChanges) nextFlash.add(deck.id);
          } catch (_) {
            if (previousFlash.contains(deck.id)) {
              nextFlash.add(deck.id);
            }
          }

          try {
            final open = await _openInbox(deck.id);
            if (open.contributions) nextContrib.add(deck.id);
            if (open.suggestions) nextSuggest.add(deck.id);
          } catch (_) {
            if (previousContrib.contains(deck.id)) {
              nextContrib.add(deck.id);
            }
            if (previousSuggest.contains(deck.id)) {
              nextSuggest.add(deck.id);
            }
          }
        }),
      );
      final feedback = await feedbackFuture;
      if (_disposed) return;
      emit(
        state.copyWith(
          flashingDeckIds: nextFlash,
          openContributionDeckIds: nextContrib,
          contributionFeedbackDeckIds: feedback,
          openSuggestionDeckIds: nextSuggest,
        ),
      );
    } finally {
      _refreshing = false;
    }
  }

  /// What is open on a source deck. A deck has at most one shared-suggestions
  /// item, so two rows settle the inbox badge; the item is looked up by type
  /// only when newer contributions may have pushed it past them.
  Future<({bool contributions, bool suggestions})> _openInbox(
    String deckId,
  ) async {
    const shared = 'shared_suggestion';
    final page = await DeckCatalogService.of.listContributions(
      deckId,
      status: 'open',
      limit: 2,
    );
    final rows = page.contributions;
    var suggestions = rows.any((c) => c.type == shared);
    if (!suggestions && rows.length == 2) {
      final item = await DeckCatalogService.of.listContributions(
        deckId,
        status: 'open',
        type: shared,
        limit: 1,
      );
      suggestions = item.contributions.isNotEmpty;
    }
    return (
      contributions: rows.any((c) => c.type != shared),
      suggestions: suggestions,
    );
  }

  /// Import decks with unseen author feedback: one request covers every deck.
  /// On failure the previous badges stay.
  Future<Set<String>> _contributionFeedbackDeckIds() async {
    final imports = _decks.where((d) => d.isImported).toList();
    if (imports.isEmpty) return const {};
    try {
      final mine = await DeckCatalogService.of.getMyContributions();
      return {
        for (final deck in imports)
          if ((mine.unseenByDeck[deck.sourceDeckId] ?? 0) > 0) deck.id,
      };
    } catch (_) {
      return state.contributionFeedbackDeckIds;
    }
  }

  /// Hides [deckId]'s feedback badge right away (its box was just opened),
  /// and those of other imports of the same source, which share its marks.
  void clearContributionFeedback(String deckId) {
    if (_disposed || deckId.isEmpty) return;
    final source = _decks
        .where((d) => d.id == deckId)
        .map((d) => d.sourceDeckId)
        .firstOrNull;
    final next = {
      for (final id in state.contributionFeedbackDeckIds)
        if (id != deckId &&
            (source == null ||
                _decks.every((d) => d.id != id || d.sourceDeckId != source)))
          id,
    };
    emit(state.copyWith(contributionFeedbackDeckIds: next));
  }

  @override
  Future<void> close() {
    _disposed = true;
    stopPolling();
    return super.close();
  }
}
