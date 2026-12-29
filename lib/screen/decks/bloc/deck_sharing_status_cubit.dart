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
  });

  final Set<String> flashingDeckIds;
  final Set<String> openContributionDeckIds;

  /// Import deck ids whose source author acted on the user's contributions.
  final Set<String> contributionFeedbackDeckIds;

  bool shouldFlash(String deckId) => flashingDeckIds.contains(deckId);

  bool hasOpenContributions(String deckId) =>
      openContributionDeckIds.contains(deckId);

  bool hasContributionFeedback(String deckId) =>
      contributionFeedbackDeckIds.contains(deckId);

  DeckSharingStatusState copyWith({
    Set<String>? flashingDeckIds,
    Set<String>? openContributionDeckIds,
    Set<String>? contributionFeedbackDeckIds,
  }) {
    return DeckSharingStatusState(
      flashingDeckIds: flashingDeckIds ?? this.flashingDeckIds,
      openContributionDeckIds:
          openContributionDeckIds ?? this.openContributionDeckIds,
      contributionFeedbackDeckIds:
          contributionFeedbackDeckIds ?? this.contributionFeedbackDeckIds,
    );
  }
}

/// Polls publish-preview and open contribution inbox (published sources),
/// and updates summary (imports), 5 minutes after the last check.
/// Offline it sends nothing, shows no badges and looks for a network again soon.
class DeckSharingStatusCubit extends Cubit<DeckSharingStatusState> {
  DeckSharingStatusCubit({Future<bool> Function()? isOnline})
    : _isOnline = isOnline ?? hasNetworkConnection,
      super(const DeckSharingStatusState());

  final Future<bool> Function() _isOnline;

  static const _pollInterval = Duration(minutes: 5);
  static const _offlineRetry = Duration(seconds: 10);

  Timer? _timer;
  List<Deck> _decks = const [];
  bool _disposed = false;
  bool _refreshing = false;

  /// Asked to refresh during a check, whose answers may be outdated by now.
  bool _refreshAgain = false;

  void setDecks(List<Deck> decks) {
    _decks = List<Deck>.from(decks);
  }

  /// Without [checkNow], the first check is due after the interval.
  void startPolling({bool checkNow = true}) {
    _restartTimer();
    if (checkNow) unawaited(refresh());
  }

  void _restartTimer([Duration delay = _pollInterval]) {
    _timer?.cancel();
    _timer = Timer(delay, refresh);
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
    if (_disposed) return;
    if (_refreshing) {
      _refreshAgain = true;
      return;
    }
    _refreshing = true;
    try {
      do {
        _refreshAgain = false;
        await _check();
      } while (_refreshAgain && !_disposed);
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _check() async {
    if (_timer != null) _restartTimer();
    final previousFlash = state.flashingDeckIds;
    final previousContrib = state.openContributionDeckIds;
    final nextFlash = <String>{};
    final nextContrib = <String>{};
    if (_decks.isNotEmpty &&
        !await _isOnline().catchError((Object _) => true)) {
      if (_timer != null) _restartTimer(_offlineRetry);
      if (!_disposed) {
        emit(
          state.copyWith(
            flashingDeckIds: nextFlash,
            openContributionDeckIds: nextContrib,
            contributionFeedbackDeckIds: const {},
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

        try {
          // Contributions and shared suggestions share the one inbox.
          final page = await DeckCatalogService.of.listContributions(
            deck.id,
            status: 'open',
            limit: 1,
          );
          if (page.contributions.isNotEmpty) nextContrib.add(deck.id);
        } catch (_) {
          if (previousContrib.contains(deck.id)) {
            nextContrib.add(deck.id);
          }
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
      }),
    );
    final feedback = await feedbackFuture;
    if (_disposed || _refreshAgain) return;
    emit(
      state.copyWith(
        flashingDeckIds: nextFlash,
        openContributionDeckIds: nextContrib,
        contributionFeedbackDeckIds: feedback,
      ),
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
