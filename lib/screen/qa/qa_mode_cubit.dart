import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/core/error/raw_api_error_message.dart';
import 'package:retentio/core/network/connectivity_service.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/models/fact_quality.dart';
import 'package:retentio/screen/qa/qa_column_prefs.dart';
import 'package:retentio/services/apis/card_service.dart';
import 'package:retentio/services/apis/fact_quality_service.dart';

/// Note attached to `fact_edit` contributions sent from QA mode.
const String kQaEditMessage = 'QA edit';

class QaModeState {
  const QaModeState({
    this.loading = false,
    this.pickingColumns = true,
    this.factIds = const [],
    this.index = 0,
    this.fact,
    this.quality,
    this.mediaVersions = const {},
    this.activeColumnIndexes = const {},
    this.checkedIndexes = const {},
    this.withdrawableIndexes = const {},
    this.withdrawalAllowed = false,
    this.stats,
    this.editedCount = 0,
    this.busy = false,
    this.walkComplete = false,
    this.factIdsLoadFailed = false,
    this.signedOffFactIds = const {},
    this.coveredFactIds = const {},
  });

  final bool loading;

  /// Column picker shown before the walk starts.
  final bool pickingColumns;
  final List<String> factIds;
  final int index;
  final Fact? fact;
  final FactQuality? quality;

  /// Snapshot pin versions for media ids on the current fact (import decks).
  final Map<String, int> mediaVersions;

  /// Deck columns included in this QA walk (entry indexes).
  final Set<int> activeColumnIndexes;

  /// Columns signed off when advancing to the next fact.
  final Set<int> checkedIndexes;

  /// Columns that loaded checked with the signer's own (or an unsigned)
  /// sign-off, which unchecking withdraws.
  final Set<int> withdrawableIndexes;

  /// Set by [QaModeCubit.toggleColumn]: the unchecked columns hold no one
  /// else's sign-off and the PUT would not empty the record (a 400).
  final bool withdrawalAllowed;

  /// Deck-wide human verification counters; `null` when unavailable.
  final FactQualityStats? stats;
  final int editedCount;
  final bool busy;

  /// Set after Verified signs off the last fact of this column set.
  final bool walkComplete;

  /// The walk's fact list could not be fetched (offline or server error).
  final bool factIdsLoadFailed;

  /// Facts of this walk whose active columns were all signed off here.
  final Set<String> signedOffFactIds;

  /// Facts of this walk skipped because someone else covered them meanwhile.
  final Set<String> coveredFactIds;

  /// Facts with anything to verify; the walk's own list when stats lack it.
  int get totalFactCount => max(stats?.totalFacts ?? 0, factIds.length);

  /// Facts with nothing left to verify in the active columns. [factIds] is
  /// what was unverified when the walk started.
  int get verifiedFactCount =>
      totalFactCount -
      factIds.length +
      {...signedOffFactIds, ...coveredFactIds}.length;

  String? get factId =>
      index >= 0 && index < factIds.length ? factIds[index] : null;

  List<FactEntry> get entries => fact?.entries ?? const [];

  bool get hasPrev => index > 0;

  bool get hasNext => index + 1 < factIds.length;

  /// Active columns with something to sign off on (text and/or audio present).
  Set<int> get scoreableIndexes {
    final scoreable = <int>{};
    for (var i = 0; i < entries.length; i++) {
      if (!activeColumnIndexes.contains(i)) continue;
      if (qaScoreableAspects(entries[i]).isNotEmpty) scoreable.add(i);
    }
    return scoreable;
  }

  /// One of [withdrawableIndexes] was unchecked: Next withdraws it.
  bool get withdrawing =>
      withdrawalAllowed &&
      withdrawableIndexes.difference(checkedIndexes).isNotEmpty;

  /// Columns that load checked: already signed off.
  Set<int> get preCheckedIndexes => qaHumanVerifiedIndexes(
    quality: quality,
    entries: entries,
    activeColumnIndexes: activeColumnIndexes,
  );

  /// The checks differ from what the fact loaded with.
  bool get checksChanged => !setEquals(checkedIndexes, preCheckedIndexes);

  bool get canVerify {
    if (fact == null || busy) return false;
    final scoreable = scoreableIndexes;
    return scoreable.isNotEmpty && checkedIndexes.containsAll(scoreable);
  }

  /// Whether the walk may advance: every scoreable column is checked, none
  /// need verification on this fact, or a sign-off is being withdrawn.
  bool get canAdvance {
    if (fact == null || busy) return false;
    final scoreable = scoreableIndexes;
    if (scoreable.isEmpty || withdrawing) return true;
    return checkedIndexes.containsAll(scoreable);
  }

  bool get factLoadFailed =>
      !loading && !pickingColumns && factIds.isNotEmpty && fact == null;

  /// `null` [fact] / [quality] keep the current value; pass [clearFact] /
  /// [clearQuality] to reset them.
  QaModeState copyWith({
    bool? loading,
    bool? pickingColumns,
    List<String>? factIds,
    int? index,
    Fact? fact,
    bool clearFact = false,
    FactQuality? quality,
    bool clearQuality = false,
    Map<String, int>? mediaVersions,
    Set<int>? activeColumnIndexes,
    Set<int>? checkedIndexes,
    Set<int>? withdrawableIndexes,
    bool? withdrawalAllowed,
    FactQualityStats? stats,
    int? editedCount,
    bool? busy,
    bool? walkComplete,
    bool? factIdsLoadFailed,
    Set<String>? signedOffFactIds,
    Set<String>? coveredFactIds,
  }) => QaModeState(
    loading: loading ?? this.loading,
    pickingColumns: pickingColumns ?? this.pickingColumns,
    factIds: factIds ?? this.factIds,
    index: index ?? this.index,
    fact: clearFact ? null : (fact ?? this.fact),
    quality: clearQuality ? null : (quality ?? this.quality),
    mediaVersions: mediaVersions ?? this.mediaVersions,
    activeColumnIndexes: activeColumnIndexes ?? this.activeColumnIndexes,
    checkedIndexes: checkedIndexes ?? this.checkedIndexes,
    withdrawableIndexes: withdrawableIndexes ?? this.withdrawableIndexes,
    withdrawalAllowed: withdrawalAllowed ?? this.withdrawalAllowed,
    stats: stats ?? this.stats,
    editedCount: editedCount ?? this.editedCount,
    busy: busy ?? this.busy,
    walkComplete: walkComplete ?? this.walkComplete,
    factIdsLoadFailed: factIdsLoadFailed ?? this.factIdsLoadFailed,
    signedOffFactIds: signedOffFactIds ?? this.signedOffFactIds,
    coveredFactIds: coveredFactIds ?? this.coveredFactIds,
  );
}

/// Linear QA walk over a deck (source or imported): per-column sign-off; edits
/// save in place on source decks and become `fact_edit` contributions on
/// imports. Kept out of the study bloc so a broken quality API only affects
/// this screen.
class QaModeCubit extends Cubit<QaModeState> {
  QaModeCubit({
    required this.deckId,
    required this.deckFieldCount,
    Future<bool> Function()? isOnline,
    this.onSignedOff,
    this.signer,
  }) : _isOnline = isOnline ?? hasNetworkConnection,
       super(const QaModeState());

  final String deckId;
  final int deckFieldCount;

  /// Who is signing off (the deck owner); unchecking withdraws only their own
  /// sign-offs.
  final String? signer;

  /// Called after each successful sign-off (quality PUT).
  final VoidCallback? onSignedOff;
  final Future<bool> Function() _isOnline;

  /// Bumped when a walk starts or the picker reopens, so a slower load for an
  /// earlier column pick cannot overwrite the current walk.
  int _walkGeneration = 0;

  bool _isStale(int generation) => isClosed || generation != _walkGeneration;

  /// When true, the next [_refreshHeader] throws (cleared after throw).
  @visibleForTesting
  bool debugFailNextRefreshHeader = false;

  /// Loads a saved column pick, or every deck field when none is stored.
  Future<Set<int>> initialColumnSelection() async {
    final saved = await QaColumnPrefs.load(deckId);
    final count = deckFieldCount > 0 ? deckFieldCount : 1;
    final all = {for (var i = 0; i < count; i++) i};
    if (saved == null || saved.isEmpty) return all;
    return saved.where((i) => i >= 0 && i < count).toSet().isEmpty
        ? all
        : saved.where((i) => i >= 0 && i < count).toSet();
  }

  /// Locks the column filter for this walk and loads the facts that still
  /// need a sign-off in those columns.
  ///
  /// The list is fetched once per start (always fresh: another device may
  /// have verified facts since) and kept for the walk, so Prev can revisit a
  /// fact verified here. An empty list opens [QaModeState.walkComplete].
  Future<void> startWalk(Set<int> activeColumnIndexes) async {
    if (activeColumnIndexes.isEmpty || state.busy) return;
    final generation = ++_walkGeneration;
    final columns = Set<int>.of(activeColumnIndexes);
    await QaColumnPrefs.save(deckId, columns);
    if (_isStale(generation)) return;
    emit(
      QaModeState(
        pickingColumns: false,
        loading: true,
        activeColumnIndexes: columns,
        stats: state.stats,
        editedCount: state.editedCount,
      ),
    );
    await _loadFacts(generation);
  }

  /// Re-opens the column picker without losing walk progress counters.
  void reopenColumnPicker() {
    if (state.busy) return;
    _walkGeneration++;
    emit(
      QaModeState(
        pickingColumns: true,
        activeColumnIndexes: state.activeColumnIndexes,
        factIds: state.factIds,
        index: state.index,
        stats: state.stats,
        editedCount: state.editedCount,
        signedOffFactIds: state.signedOffFactIds,
        coveredFactIds: state.coveredFactIds,
      ),
    );
  }

  /// Loads deck quality stats for the column picker and walk header.
  Future<void> refreshStats() async {
    final stats = await FactQualityService.of.getDeckQualityStats(deckId);
    if (isClosed) return;
    emit(
      state.copyWith(
        stats: stats,
        editedCount: stats?.editedCount ?? state.editedCount,
      ),
    );
  }

  Future<void> _loadFacts(int generation) async {
    final ids = await CardService.listFactIds(
      deckId,
      unverifiedColumns: state.activeColumnIndexes,
    );
    if (_isStale(generation)) return;
    if (ids == null) {
      emit(state.copyWith(loading: false, factIdsLoadFailed: true));
      return;
    }
    final stats = await FactQualityService.of.getDeckQualityStats(deckId);
    if (_isStale(generation)) return;
    if (ids.isEmpty && stats == null) {
      // Without stats an empty list could mean "all verified" or "nothing to
      // verify"; say it failed rather than guess.
      emit(state.copyWith(loading: false, factIdsLoadFailed: true));
      return;
    }
    emit(
      state.copyWith(
        loading: ids.isNotEmpty,
        factIds: ids,
        index: 0,
        stats: stats,
        editedCount: stats?.editedCount ?? state.editedCount,
        walkComplete: ids.isEmpty && (stats?.totalAspects ?? 0) > 0,
      ),
    );
    if (ids.isEmpty) return;
    await _loadCurrentFact(generation);
    if (_isStale(generation)) return;
    await _refreshHeader();
  }

  Future<void> goTo(int index) async {
    if (state.busy || index < 0 || index >= state.factIds.length) return;
    emit(
      state.copyWith(
        index: index,
        clearFact: true,
        clearQuality: true,
        mediaVersions: const {},
        checkedIndexes: const {},
        withdrawableIndexes: const {},
        loading: true,
        walkComplete: false,
      ),
    );
    await _loadCurrentFact(_walkGeneration);
  }

  Future<String?> next() async {
    if (!state.canAdvance) return null;
    // A revisit of a fact signed off earlier in this walk (or covered by
    // someone else) needs no second PUT unless a column was newly checked.
    final done = {...state.signedOffFactIds, ...state.coveredFactIds};
    final signs =
        state.canVerify && (!done.contains(state.factId) || _checksNewColumn());
    if (signs || state.withdrawing) {
      final error = await verify();
      if (error != null) return error;
    }
    final target = await _nextOpenIndex(state.index + 1);
    if (target == null) return null;
    if (target >= state.factIds.length) {
      if (!state.walkComplete) emit(state.copyWith(walkComplete: true));
      return null;
    }
    await goTo(target);
    return null;
  }

  Future<void> prev() => goTo(state.index - 1);

  /// Moves on without signing off: the fact stays unverified and is listed
  /// again by the next walk. Does nothing on the last fact.
  Future<void> skip() async {
    if (state.busy || !state.hasNext) return;
    final target = await _nextOpenIndex(state.index + 1);
    if (target == null) return;
    if (target >= state.factIds.length) {
      // Everything after this fact was covered meanwhile.
      emit(state.copyWith(walkComplete: true));
      return;
    }
    await goTo(target);
  }

  /// First index from [from] whose fact still needs verifying. Facts someone
  /// else verified and sent to the author since the walk started are skipped
  /// (and counted as covered). Offline, nothing is skipped. Returns null when
  /// the cubit closed or another walk started meanwhile.
  Future<int?> _nextOpenIndex(int from) async {
    if (from >= state.factIds.length) return from;
    final generation = _walkGeneration;
    emit(state.copyWith(busy: true));
    List<String>? fresh;
    try {
      fresh = await CardService.listFactIds(
        deckId,
        unverifiedColumns: state.activeColumnIndexes,
      );
    } catch (_) {
      fresh = null;
    }
    if (_isStale(generation)) return null;
    if (fresh == null) {
      emit(state.copyWith(busy: false));
      return from;
    }
    final open = fresh.toSet();
    // Rebuilt each time: a fact whose cover was dismissed is open again.
    final covered = {
      for (final id in state.coveredFactIds)
        if (!open.contains(id)) id,
    };
    var target = from;
    while (target < state.factIds.length &&
        !open.contains(state.factIds[target])) {
      covered.add(state.factIds[target]);
      target++;
    }
    emit(state.copyWith(busy: false, coveredFactIds: covered));
    return target;
  }

  void toggleColumn(int entryIndex) {
    if (state.busy || !state.activeColumnIndexes.contains(entryIndex)) return;
    final checked = Set<int>.of(state.checkedIndexes);
    if (!checked.remove(entryIndex)) {
      checked.add(entryIndex);
    }
    final othersUnchecked = state.preCheckedIndexes
        .difference(checked)
        .difference(state.withdrawableIndexes)
        .isNotEmpty;
    final keepsRecord = qaMergedQualityEntries(
      quality: state.quality,
      entries: state.entries,
      checkedIndexes: checked,
      activeColumnIndexes: state.activeColumnIndexes,
      signer: signer,
    ).isNotEmpty;
    emit(
      state.copyWith(
        checkedIndexes: checked,
        withdrawalAllowed: !othersUnchecked && keepsRecord,
      ),
    );
  }

  Map<String, dynamic> pendingPutEntries() => qaMergedQualityEntries(
    quality: state.quality,
    entries: state.entries,
    checkedIndexes: state.checkedIndexes,
    activeColumnIndexes: state.activeColumnIndexes,
    signer: signer,
  );

  Future<String?> verify() async {
    final factId = state.factId;
    if (factId == null ||
        (state.checkedIndexes.isEmpty && !state.withdrawing) ||
        state.busy) {
      return null;
    }
    final withdrawing = state.withdrawing;
    final signsOff =
        _checksNewColumn() || (state.checkedIndexes.isNotEmpty && !withdrawing);
    final signsOffFact = state.checkedIndexes.containsAll(
      state.scoreableIndexes,
    );
    emit(state.copyWith(busy: true));
    final online = await _isOnline().catchError((Object _) => true);
    if (isClosed) return null;
    if (!online || state.factId != factId) {
      emit(state.copyWith(busy: false));
      return online ? null : 'Connect error';
    }
    try {
      await FactQualityService.of.putFactQuality(
        deckId: deckId,
        factId: factId,
        entries: pendingPutEntries(),
      );
    } catch (e) {
      if (!isClosed) emit(state.copyWith(busy: false));
      return rawApiErrorMessage(e);
    }
    if (signsOff) onSignedOff?.call();
    if (signsOffFact) {
      emit(
        state.copyWith(signedOffFactIds: {...state.signedOffFactIds, factId}),
      );
    } else if (withdrawing) {
      emit(
        state.copyWith(
          signedOffFactIds: {...state.signedOffFactIds}..remove(factId),
          coveredFactIds: {...state.coveredFactIds}..remove(factId),
        ),
      );
    }
    FactQuality? quality;
    try {
      quality = await FactQualityService.of.getFactQuality(
        deckId: deckId,
        factId: factId,
      );
      if (isClosed) return null;
      await _refreshHeader();
    } catch (_) {
      // Put already succeeded; busy/checks cleared in finally.
    } finally {
      if (!isClosed) {
        if (quality != null) {
          final signedOff = qaHumanVerifiedIndexes(
            quality: quality,
            entries: state.entries,
            activeColumnIndexes: state.activeColumnIndexes,
          );
          emit(
            state.copyWith(
              busy: false,
              quality: quality,
              checkedIndexes: signedOff,
              withdrawableIndexes: _withdrawable(
                quality,
                state.entries,
                signedOff,
              ),
            ),
          );
        } else {
          emit(
            state.copyWith(
              busy: false,
              checkedIndexes: const {},
              withdrawableIndexes: const {},
            ),
          );
        }
      }
    }
    return null;
  }

  /// Deletes the current fact (hides it on an import), drops it from the walk
  /// and opens the next fact still to verify. Returns an error message on
  /// failure, leaving the fact in place.
  Future<String?> deleteCurrent() async {
    final factId = state.factId;
    if (factId == null || state.busy) return null;
    final generation = _walkGeneration;
    emit(state.copyWith(busy: true));
    try {
      final res = await CardService.deleteFact(deckId, factId);
      if (res == null || !res.isSuccess) {
        throw Exception(res?.msg ?? 'Error deleting fact');
      }
    } catch (e) {
      if (!isClosed) emit(state.copyWith(busy: false));
      return rawApiErrorMessage(e);
    }
    if (_isStale(generation)) return null;
    emit(
      state.copyWith(
        busy: false,
        loading: true,
        factIds: [...state.factIds]..remove(factId),
        clearFact: true,
        clearQuality: true,
        checkedIndexes: const {},
        withdrawableIndexes: const {},
        signedOffFactIds: {...state.signedOffFactIds}..remove(factId),
        coveredFactIds: {...state.coveredFactIds}..remove(factId),
      ),
    );
    final target = await _nextOpenIndex(state.index);
    if (target == null) return null;
    if (target >= state.factIds.length) {
      emit(state.copyWith(loading: false, walkComplete: true));
    } else {
      await goTo(target);
    }
    try {
      await _refreshHeader();
    } catch (_) {
      // The fact is gone; stale counters must not report a failed delete.
    }
    return null;
  }

  /// Reloads the current fact after [FactEdit] auto-submits the contribution.
  ///
  /// Does not use [goTo] — that method no-ops while [QaModeState.busy] is true.
  /// [entryIndex] is kept for call-site compatibility; FactEdit sends it.
  // ignore: avoid_unused_parameter
  Future<String?> submitEdit({int? entryIndex}) async {
    final factId = state.factId;
    if (factId == null) return null;
    if (isClosed) return null;
    emit(state.copyWith(busy: true, loading: true));
    try {
      await _loadCurrentFact(_walkGeneration);
      await _refreshHeader();
    } catch (_) {
      // Reload failed; busy/loading cleared in finally so QA isn't stuck.
    } finally {
      if (!isClosed) {
        emit(state.copyWith(busy: false, loading: false));
      }
    }
    return null;
  }

  /// Editing a source deck's fact clears the sign-off on what changed, so a
  /// fact signed off earlier in this walk may need verifying again.
  void _dropClearedSignOff(String factId) {
    if (state.fact == null || !state.signedOffFactIds.contains(factId)) return;
    final entries = state.entries;
    final intact = state.scoreableIndexes.every((i) {
      final aspects = state.quality?.aspectsAt(i) ?? const {};
      return qaScoreableAspects(
        entries[i],
      ).every((aspect) => aspects[aspect]?.countsAsSignOff ?? false);
    });
    if (intact) return;
    emit(
      state.copyWith(
        signedOffFactIds: {...state.signedOffFactIds}..remove(factId),
        coveredFactIds: {...state.coveredFactIds}..remove(factId),
      ),
    );
  }

  Future<void> _loadCurrentFact(int generation) async {
    final factId = state.factId;
    if (factId == null) {
      emit(state.copyWith(loading: false));
      return;
    }
    final detail = await CardService.getFactDetail(deckId, factId);
    final mediaVersions = detail?.mediaVersions ?? const <String, int>{};
    final read = detail?.fact == null
        ? null
        : await FactQualityService.of.readFactQuality(
            deckId: deckId,
            factId: factId,
          );
    if (_isStale(generation)) return;
    // A quality PUT replaces the whole record, so a fact whose record could
    // not be read is shown as failed rather than signed off blind.
    final fact = read?.known == true ? detail?.fact : null;
    final quality = read?.quality;
    final signedOff = qaHumanVerifiedIndexes(
      quality: quality,
      entries: fact?.entries ?? const [],
      activeColumnIndexes: state.activeColumnIndexes,
    );
    emit(
      state.copyWith(
        loading: false,
        // A missing fact or quality record must not inherit the previous
        // fact's: a stale quality would be merged into this fact's PUT.
        fact: fact,
        clearFact: fact == null,
        quality: quality,
        clearQuality: quality == null,
        mediaVersions: mediaVersions,
        // Columns someone already signed off start checked; unchecking one
        // withdraws the caller's own sign-off on Next.
        checkedIndexes: signedOff,
        withdrawableIndexes: quality == null
            ? const {}
            : _withdrawable(quality, fact?.entries ?? const [], signedOff),
      ),
    );
    // Edited elsewhere since it was signed off here: it needs a new PUT.
    _dropClearedSignOff(factId);
  }

  /// A column is checked that did not load signed off.
  bool _checksNewColumn() =>
      state.checkedIndexes.difference(state.preCheckedIndexes).isNotEmpty;

  /// Columns of [signedOff] whose every scoreable aspect is signed by [signer]
  /// or by no one.
  Set<int> _withdrawable(
    FactQuality quality,
    List<FactEntry> entries,
    Set<int> signedOff,
  ) => {
    for (final i in signedOff)
      if (qaScoreableAspects(entries[i]).every((name) {
        // [signedOff] guarantees a counting sign-off on every scoreable aspect.
        final by = quality.aspectsAt(i)[name]!.by;
        return by == null || by == signer;
      }))
        i,
  };

  Future<void> _refreshHeader() async {
    if (debugFailNextRefreshHeader) {
      debugFailNextRefreshHeader = false;
      throw StateError('qa header refresh failed');
    }
    final stats = await FactQualityService.of.getDeckQualityStats(deckId);
    if (isClosed) return;
    emit(
      state.copyWith(
        stats: stats,
        editedCount: stats?.editedCount ?? state.editedCount,
      ),
    );
  }
}
