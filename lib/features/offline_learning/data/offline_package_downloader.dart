import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:retentio/core/network/connectivity_service.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/features/offline_learning/data/remote_offline_package_data_source.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_card.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_deck.dart';
import 'package:retentio/features/offline_learning/domain/entities/offline_fact.dart';
import 'package:retentio/features/offline_learning/domain/entities/study_sync_operation.dart';
import 'package:retentio/features/offline_learning/domain/repositories/offline_learning_store.dart';
import 'package:retentio/features/offline_learning/domain/services/deck_turns.dart';
import 'package:retentio/features/offline_learning/domain/services/slots.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/services/index.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:retentio/services/apis/deck_service.dart';
import 'package:retentio/utils/log.dart';

int _defaultNowSec() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

/// Thrown inside a download whose deck is being removed.
class _DownloadHalted implements Exception {}

/// Thrown when a download stopped because the app left the foreground.
class _DownloadInterrupted implements Exception {
  const _DownloadInterrupted();
}

/// The deck and the fact pages a download fetched so far. Saved in the store
/// after each page, so a run resumed after a pause or an app restart
/// continues from there.
class _Checkpoint {
  _Checkpoint(this.remote, this.before, this.fetchedAt);

  final Deck remote;
  final OfflineDeck? before;
  final int fetchedAt;
  final List<OfflineFact> facts = [];
  final Map<String, Tag> tags = {};

  /// Fact count the pages were fetched against; null when unknown.
  int? factTotal;
  bool factsDone = false;

  /// Fact ids the server lists; null when they could not be read.
  List<String>? liveIds;

  /// A study-ready deck keeps serving its old copy until everything is
  /// fetched, so its new facts are staged.
  bool get staged => before?.isReady ?? false;

  /// The facts themselves are in the store; only their ids are saved here.
  Map<String, dynamic> toJson() => {
    'sourceVersion': remote.sourceVersion,
    'updatedAt': OfflinePackageDownloader._updatedAtOf(remote),
    'factTotal': factTotal,
    'factIds': [for (final f in facts) f.id],
    'tags': [for (final t in tags.values) t.toJson()],
    'factsDone': factsDone,
  };
}

/// Assembles a deck's offline study package (deck, facts, cards, media) into
/// [OfflineLearningStore]. Server card schedules replace local ones unless the
/// card has unsynced local changes. A study-ready deck keeps its old copy until
/// the new facts, media and cards are all fetched.
class OfflinePackageDownloader {
  OfflinePackageDownloader({
    required OfflineLearningStore store,
    required String mediaRootDir,
    FetchDeckFn? fetchDeck,
    FetchFactsPageFn? fetchFactsPage,
    FetchFactIdsFn? fetchFactIds,
    FetchCardsFn? fetchCards,
    DownloadMediaFn? downloadMedia,
    DownloadMediaBatchFn? downloadMediaBatch,
    CancellableMediaBatchFn? backgroundMediaBatch,
    FetchMediaVersionsFn? fetchMediaVersions,
    int Function()? nowSec,
    Future<bool> Function()? isOnline,
    ValueListenable<bool>? foreground,
    Stream<void> Function()? connectivityChanged,
    Future<void> Function(Duration delay)? wait,
    void Function(bool downloading)? onDownloading,
  }) : _store = store,
       _mediaRootDir = mediaRootDir,
       _fetchDeck = fetchDeck ?? DeckService.of.getDeckDetail,
       _fetchFactsPage = fetchFactsPage ?? fetchOfflineFactsPage,
       _fetchFactIds = fetchFactIds ?? fetchOfflineFactIds,
       _fetchCards = fetchCards ?? fetchOfflineCards,
       _fetchCardsInSync =
           fetchCards ?? ((id) => fetchOfflineCards(id, keepSession: true)),
       _downloadMedia = downloadMedia ?? ApiService.downloadFile,
       _downloadMediaBatch =
           backgroundMediaBatch ??
           _uncancellable(downloadMediaBatch ?? downloadOfflineMediaBatch),
       _batchesInBackground = backgroundMediaBatch != null,
       _fetchMediaVersions = fetchMediaVersions ?? fetchOfflineMediaVersions,
       _nowSec = nowSec ?? _defaultNowSec,
       _isOnline = isOnline ?? hasNetworkConnection,
       _foreground = foreground,
       _connectivityChanged = connectivityChanged,
       _wait = wait ?? Future<void>.delayed,
       _onDownloading = onDownloading {
    _foreground?.addListener(_onForeground);
  }

  static const int factsPageSize = 200;

  /// Decks that fetch their facts at once. Facts are small and need the app
  /// open, so every deck gets them early and its media can go to the OS.
  static const int factsDeckConcurrency = 16;

  /// Version lookups at once, per deck and of all decks together.
  static const int versionLookupConcurrency = 4;
  static const int versionLookupTotal = 16;

  /// Single media files at once, of all decks together.
  static const int mediaDownloadConcurrency = 64;
  static const int mediaBatchSize = 200;

  /// Bytes the body of a background batch may take once escaped into the
  /// task, which Android WorkManager refuses (crashing the app) past 10 KB,
  /// URL and headers included.
  static const int backgroundBatchBodyBytes = 6000;

  /// Media batches at once, of all decks together. For background batches
  /// the queue of the OS downloader applies it, on Android only.
  static const int mediaBatchConcurrency = 6;

  /// Failures in a row, without a file saved in between, after which a deck
  /// goes on file by file. Batches cut off together count as one failure.
  static const int mediaBatchRetries = 8;

  /// The wait before batches go on after a failure doubles up to this.
  static const Duration mediaBatchMaxBackoff = Duration(seconds: 30);

  // Share of the progress each stage fills; media takes the rest.
  static const double _deckShare = 0.05;
  static const double _factsShare = 0.30;
  static const double _cardsShare = 0.05;

  final OfflineLearningStore _store;
  final String _mediaRootDir;
  final FetchDeckFn _fetchDeck;
  final FetchFactsPageFn _fetchFactsPage;
  final FetchFactIdsFn _fetchFactIds;
  final FetchCardsFn _fetchCards;
  final FetchCardsFn _fetchCardsInSync;
  final DownloadMediaFn _downloadMedia;
  final CancellableMediaBatchFn _downloadMediaBatch;

  static CancellableMediaBatchFn _uncancellable(DownloadMediaBatchFn batch) =>
      (keys, onPart, _) => batch(keys, onPart);

  /// Batches run by the OS, so they keep starting after the app leaves the
  /// foreground instead of pausing the download.
  final bool _batchesInBackground;
  final FetchMediaVersionsFn _fetchMediaVersions;
  final int Function() _nowSec;
  final Future<bool> Function() _isOnline;
  final ValueListenable<bool>? _foreground;
  final Stream<void> Function()? _connectivityChanged;
  final Future<void> Function(Duration delay) _wait;

  /// Told true when a first download starts and false when none is left.
  final void Function(bool downloading)? _onDownloading;
  StreamSubscription<void>? _offlineWait;
  var _disposed = false;
  final Map<String, Future<bool>> _inFlight = {};
  final Map<String, Future<void>> _postponeRefreshes = {};

  /// Decks whose refresh was asked for again while it ran.
  final Set<String> _refreshAgain = {};
  final Map<String, int> _halts = {};

  /// Per deck, the [downloadCards] and [writeCards] runs that are writing.
  final Map<String, Set<Future<void>>> _cardWrites = {};

  /// Commits of downloaded cards and [writeCards] runs, so that neither
  /// overwrites what the other wrote after it read the cards.
  final DeckTurns _cardTurns = DeckTurns();

  final Slots _factSlots = Slots(factsDeckConcurrency);
  final Slots _lookupSlots = Slots(versionLookupTotal);
  final Slots _batchSlots = Slots(mediaBatchConcurrency);
  final Slots _fileSlots = Slots(mediaDownloadConcurrency);

  /// Halt starts and ends so far, of one deck (or of all under null). They
  /// tell a card request or postpone made before a removal from one after it.
  /// Shared by all accounts, as a postpone may still wait for its session.
  static final Map<String?, int> _haltCounts = {};

  /// Online postpones sent so far per deck.
  static final Map<String, int> _postpones = {};

  /// Per deck, until when (Unix seconds) the server may still apply an online
  /// postpone; null while its request runs.
  static final Map<String, int?> _openPostpones = {};

  /// How long the server may still apply a postpone that got no clear answer.
  static const int postponeSettleSec = 120;
  final Map<String, ValueNotifier<double?>> _progress = {};
  final Map<String, ValueNotifier<bool>> _failed = {};
  final Set<String> _resumed = {};

  /// Decks whose run was in the background at some point, so that a failure
  /// may come from there also when it shows only after the return.
  final Set<String> _leftForeground = {};
  final Set<String> _resumeWhenForeground = {};

  bool get _inBackground => _foreground?.value == false;

  /// Per deck, one completer per media batch in flight or wait before the next
  /// one; completed to cancel it.
  final Map<String, Set<Completer<void>>> _batchCancels = {};
  var _haltsAll = 0;

  /// Stops listening to the app and the network. Used once the account logs
  /// out; the downloader is not used afterwards. The foreground listenable is
  /// not disposed here: OfflineLearningSession owns and disposes it.
  void dispose() {
    _disposed = true;
    _foreground?.removeListener(_onForeground);
    unawaited(_offlineWait?.cancel());
    _offlineWait = null;
  }

  /// Download progress of [deckId] from 0 to 1, or null when none is running.
  /// Never decreases during a run; concurrent callers share one run.
  ValueListenable<double?> progressOf(String deckId) => _notifier(deckId);

  ValueNotifier<double?> _notifier(String deckId) =>
      _progress[deckId] ??= ValueNotifier(null);

  /// True once the last download of [deckId] failed (not when it was stopped
  /// for removal); reset when the next one starts.
  ValueListenable<bool> failedOf(String deckId) => _failedNotifier(deckId);

  ValueNotifier<bool> _failedNotifier(String deckId) =>
      _failed[deckId] ??= ValueNotifier(false);

  void _report(String deckId, double fraction) {
    final progress = _notifier(deckId);
    if (fraction > (progress.value ?? 0)) progress.value = fraction.clamp(0, 1);
  }

  /// Changes when [whileHalted] starts or ends for [deckId] or for all decks.
  static (int, int) haltCount(String deckId) =>
      (_haltCounts[null] ?? 0, _haltCounts[deckId] ?? 0);

  bool _isHalted(String deckId) => _haltsAll > 0 || _halts.containsKey(deckId);

  void _checkHalted(String deckId) {
    if (_isHalted(deckId)) throw _DownloadHalted();
  }

  /// Stops the download of [deckId] (every deck when null) at its next step,
  /// waits for it, then runs [action] before any new download can start.
  /// Used before deleting offline data, which a running download would
  /// otherwise write back.
  Future<T> whileHalted<T>(String? deckId, Future<T> Function() action) async {
    _haltCounts.update(deckId, (n) => n + 1, ifAbsent: () => 1);
    if (deckId == null) {
      _haltsAll++;
    } else {
      _halts.update(deckId, (n) => n + 1, ifAbsent: () => 1);
    }
    // A batch the OS downloads is saved only once all of it is in, so it is
    // cancelled instead of waited for.
    for (final MapEntry(:key, :value) in _batchCancels.entries) {
      if (deckId != null && key != deckId) continue;
      for (final cancel in value) {
        if (!cancel.isCompleted) cancel.complete();
      }
    }
    await _dropPaused(deckId);
    try {
      while (true) {
        final running = <Future<void>>[
          if (deckId == null) ..._inFlight.values,
          if (deckId == null) ..._cardWrites.values.expand((w) => w),
          if (deckId != null) ?_inFlight[deckId],
          if (deckId != null) ...?_cardWrites[deckId],
        ];
        if (running.isEmpty) break;
        await Future.wait(running);
      }
      return await action();
    } finally {
      _haltCounts.update(deckId, (n) => n + 1);
      if (deckId == null) {
        _haltsAll--;
      } else if (_halts.update(deckId, (n) => n - 1) == 0) {
        _halts.remove(deckId);
      }
    }
  }

  /// Study-page refresh: downloads only when online. A ready deck whose
  /// snapshot did not change re-reads only its cards.
  Future<void> refreshIfStale(String deckId) async {
    if (!await _isOnline()) return;
    await download(deckId);
  }

  /// Downloads the decks of [deckIds] that are not study-ready yet, picking up
  /// downloads cut short by closing the app. Only when online, and each deck
  /// at most once per app run, so a deck that keeps failing is not retried on
  /// every list refresh (its retry button still works). A deck being downloaded
  /// already is joined, not repeated.
  Future<void> resumeMissing(Iterable<String> deckIds) async {
    try {
      if (!await _isOnline()) return;
      final ready = {
        for (final d in await _store.getDecks())
          if (d.isReady) d.id,
      };
      final pending = [
        for (final id in deckIds)
          if (!ready.contains(id) && _resumed.add(id)) id,
      ];
      await Future.wait(pending.map(download));
    } catch (e) {
      logger.w('Offline download resume failed: $e');
    }
  }

  /// Returns true when the deck is study-ready offline. Concurrent calls for
  /// one deck share a single download (they would write the same files).
  /// [fresh] skips a download already running, which may have listed the
  /// deck before a just-made edit, and runs a new one after it.
  Future<bool> download(String deckId, {bool fresh = false}) {
    if (_disposed || _isHalted(deckId)) return Future.value(false);
    final running = _inFlight[deckId];
    if (running != null && !fresh) return running;
    final started = running == null
        ? _download(deckId, resume: !fresh)
        : running.then(
            (_) => _disposed
                ? Future.value(false)
                : _download(deckId, resume: !fresh),
          );
    return _trackInFlight(deckId, started);
  }

  /// Re-reads only the cards of a ready deck after their schedule changed on
  /// the server. Runs beside a download, whose media can take long; that one
  /// keeps the cards written here. Without [overwrite], cards reviewed while
  /// this runs are kept. False when the server's schedule was not taken over,
  /// also because a postpone is still queued.
  Future<bool> downloadCards(
    String deckId, {
    bool overwrite = true,
    bool inSync = false,
  }) async {
    if (_disposed || _isHalted(deckId)) return false;
    final halts = haltCount(deckId);
    final written = Completer<void>();
    final writes = _cardWrites[deckId] ??= {};
    try {
      return await _seedCards(
        deckId,
        overwrite: overwrite,
        fetchCards: inSync ? _fetchCardsInSync : null,
        commitFacts: () async {
          // A removal waits for the writes only, not for the request.
          writes.add(written.future);
          if (_disposed ||
              haltCount(deckId) != halts ||
              await _store.getDeck(deckId) == null) {
            throw _DownloadHalted();
          }
        },
      );
    } catch (e) {
      logger.w('Offline cards of deck=$deckId not updated: $e');
      return false;
    } finally {
      writes.remove(written.future);
      written.complete();
    }
  }

  /// Takes over the server's schedule once it answered a queued postpone. Also
  /// needed when it applied it: a device clock that is off moves the cards
  /// differently. Cards reviewed since are kept.
  /// Calls made while one runs share it.
  Future<void> refreshPostponedCards(String deckId) {
    final running = _postponeRefreshes[deckId];
    if (running != null) {
      _refreshAgain.add(deckId);
      return running;
    }
    return _postponeRefreshes[deckId] = _refreshPostponedCards(deckId)
        .whenComplete(() {
          _postponeRefreshes.remove(deckId);
          _refreshAgain.remove(deckId);
        });
  }

  /// Runs again when asked to meanwhile and still due: the cards requested
  /// before do not have the schedule of a postpone answered since.
  Future<void> _refreshPostponedCards(String deckId) async {
    Future<int> due() async =>
        (await _store.getDeck(deckId))?.cardsRefreshDue ?? 0;
    do {
      _refreshAgain.remove(deckId);
      final current = await due();
      if (await downloadCards(deckId, overwrite: false, inSync: true)) {
        await _store.updateDeck(
          deckId,
          (d) => d?.cardsRefreshDue == current
              ? d?.copyWith(cardsOutdated: false, cardsRefreshDue: 0)
              : null,
        );
      }
    } while (await due() != 0 && _refreshAgain.contains(deckId));
  }

  /// Runs [send], which postpones [deckId] on the server. Cards a download
  /// requested before the server answered may have the old schedule. When
  /// [send] throws [PostponeNotSent], an earlier postpone stays open.
  static Future<PostponeOutcome> whilePostponing(
    String deckId,
    Future<PostponeOutcome> Function() send, {
    int Function() nowSec = _defaultNowSec,
  }) async {
    _postpones.update(deckId, (n) => n + 1, ifAbsent: () => 1);
    final openBefore = _openPostpones[deckId];
    _openPostpones[deckId] = null;
    var outcome = PostponeOutcome.failed;
    var isSent = true;
    try {
      return outcome = await send();
    } on PostponeNotSent {
      isSent = false;
      rethrow;
    } finally {
      if (!isSent && openBefore != null) {
        _openPostpones[deckId] = openBefore;
      } else if (isSent && outcome == PostponeOutcome.failed) {
        _openPostpones[deckId] = nowSec() + postponeSettleSec;
      } else {
        _openPostpones.remove(deckId);
      }
    }
  }

  /// Whether the server may still apply an online postpone of [deckId], so
  /// that cards listed now may have the old schedule.
  static bool mayStillPostpone(
    String deckId, {
    int Function() nowSec = _defaultNowSec,
  }) {
    if (!_openPostpones.containsKey(deckId)) return false;
    final until = _openPostpones[deckId];
    return until == null || nowSec() < until;
  }

  /// Runs [write], which changes the cards of [deckId], so that [whileHalted]
  /// waits for it. Does nothing once a removal has started.
  Future<void> writeCards(String deckId, Future<void> Function() write) async {
    if (_disposed || _isHalted(deckId)) return;
    final written = Completer<void>();
    final writes = _cardWrites[deckId] ??= {};
    writes.add(written.future);
    try {
      await _cardTurns.run(deckId, write);
    } finally {
      writes.remove(written.future);
      written.complete();
    }
  }

  /// A later [download] with `fresh: true` replaces the map entry; only that
  /// one may clear it when it finishes.
  Future<bool> _trackInFlight(String deckId, Future<bool> started) {
    late final Future<bool> tracked;
    tracked = started.whenComplete(() {
      if (identical(_inFlight[deckId], tracked)) {
        _inFlight.remove(deckId);
        if (_inFlight.isEmpty) _onDownloading?.call(false);
      }
      unawaited(_kickPaused());
    });
    if (_inFlight.isEmpty) _onDownloading?.call(true);
    return _inFlight[deckId] = tracked;
  }

  void _onForeground() {
    if (_foreground?.value == true) unawaited(_kickPaused());
  }

  /// A download cut off by leaving the app waits here instead of failing.
  void _pauseForForeground(String deckId) {
    if (_isHalted(deckId)) return;
    _resumeWhenForeground.add(deckId);
    unawaited(_kickPaused());
  }

  Future<void> _dropPaused(String? deckId) async {
    final ids = deckId == null ? _resumeWhenForeground.toList() : [deckId];
    for (final id in ids) {
      if (!_resumeWhenForeground.remove(id)) continue;
      _notifier(id).value = null;
      await _forgetCheckpoint(id);
    }
  }

  /// Offline, the paused downloads stay paused with their checkpoints instead
  /// of failing at once; the network coming back or the next return to the
  /// app resumes them.
  Future<void> _kickPaused() async {
    if (_foreground?.value == false || _resumeWhenForeground.isEmpty) return;
    final online = await _probeOnline();
    if (_disposed) return;
    if (!online) {
      _waitForNetwork();
      return;
    }
    if (_foreground?.value == false) return;
    for (final id in _resumeWhenForeground.toList()) {
      if (_inFlight.containsKey(id)) continue;
      _resumeWhenForeground.remove(id);
      unawaited(download(id));
    }
  }

  /// A failing connectivity check counts as offline.
  Future<bool> _probeOnline() async {
    try {
      return await _isOnline();
    } catch (e) {
      logger.w('Offline download connectivity check failed: $e');
      return false;
    }
  }

  /// A failing connectivity check does not count: it must not pause a download
  /// that could go on.
  Future<bool> _isKnownOffline() async {
    try {
      return !await _isOnline();
    } catch (e) {
      logger.w('Offline download connectivity check failed: $e');
      return false;
    }
  }

  /// Kicks the paused downloads again on the next connectivity change, which
  /// waits once more if the device is still offline.
  void _waitForNetwork() {
    _offlineWait ??= _connectivityChanged?.call().listen((_) {
      unawaited(_offlineWait?.cancel());
      _offlineWait = null;
      unawaited(_kickPaused());
    });
  }

  /// [resume]: continue from the checkpoint a paused run saved.
  Future<bool> _download(String deckId, {required bool resume}) async {
    final progress = _notifier(deckId)..value ??= 0;
    _failedNotifier(deckId).value = false;
    // This run replaces a paused one, which must not start again after it.
    _resumeWhenForeground.remove(deckId);
    void noteLeft() {
      if (_inBackground) _leftForeground.add(deckId);
    }

    noteLeft();
    _foreground?.addListener(noteLeft);
    try {
      return await _writePackage(deckId, resume: resume);
    } on _DownloadHalted {
      logger.i('Offline download of deck=$deckId stopped for removal');
      return false;
    } on _DownloadInterrupted catch (e) {
      return _pauseDownload(deckId, e);
    } catch (e, s) {
      if (_leftForeground.contains(deckId)) return _pauseDownload(deckId, e);
      logger.e('Offline download failed for deck=$deckId: $e', stackTrace: s);
      _failedNotifier(deckId).value = true;
      return false;
    } finally {
      _foreground?.removeListener(noteLeft);
      _leftForeground.remove(deckId);
      if (!_resumeWhenForeground.contains(deckId)) {
        progress.value = null;
        await _forgetCheckpoint(deckId);
      }
    }
  }

  bool _pauseDownload(String deckId, Object error) {
    logger.w('Offline download of deck=$deckId paused with the app: $error');
    _pauseForForeground(deckId);
    return false;
  }

  /// Fetches the deck and its facts. `complete` is null when nothing but the
  /// cards may have changed, else whether every listed fact was saved.
  Future<({_Checkpoint checkpoint, bool? complete})> _fetchFacts(
    String deckId, {
    required bool resume,
  }) async {
    _checkHalted(deckId);
    final checkpoint = await _startCheckpoint(deckId, resume: resume);
    if (resume && _factsUnchanged(checkpoint)) {
      return (checkpoint: checkpoint, complete: null);
    }
    // Facts finished before a pause are kept only while the deck lists the
    // very same facts.
    if (checkpoint.factsDone && !await _listsSameFacts(deckId, checkpoint)) {
      _restartFacts(checkpoint, null);
    }
    // Restored facts left done were just checked against the listed ids.
    var factsComplete = checkpoint.factsDone;
    await _pinRestoredFacts(deckId, checkpoint);
    if (!checkpoint.factsDone) {
      factsComplete = await _syncFacts(deckId, checkpoint);
    }
    return (checkpoint: checkpoint, complete: factsComplete);
  }

  Future<bool> _writePackage(String deckId, {required bool resume}) async {
    // The slot is free again before the media, which can take long.
    final (:checkpoint, complete: factsComplete) = await _inSlot(
      _factSlots,
      deckId,
      () => _fetchFacts(deckId, resume: resume),
    );
    if (factsComplete == null) return _refreshCards(deckId, checkpoint);
    _report(deckId, _deckShare + _factsShare);
    final facts = checkpoint.facts;
    final tags = checkpoint.tags.values.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    final mediaComplete = await _downloadFactMedia(deckId, facts);
    // Last, so reviews made online while the deck was downloading (the
    // study screen serves it remotely until it is ready) are not lost.
    final tookOver = await _seedDownload(
      deckId,
      commitFacts: () => _commitFacts(deckId, checkpoint),
    );
    await _putDeck(
      deckId,
      checkpoint,
      tags,
      complete: mediaComplete && factsComplete,
      tookOver: tookOver,
    );
    try {
      // Staged rows count as media users, also of facts deleted meanwhile.
      await _store.deleteStagedFacts(deckId);
      await pruneUnusedMedia(_store);
    } catch (e) {
      logger.w('Offline media cleanup of deck=$deckId failed: $e');
    }
    _report(deckId, 1);
    return true;
  }

  /// A ready deck whose snapshot version and `updated_at` are those its facts
  /// and media were stored at: no fact, tag or media changed since.
  bool _factsUnchanged(_Checkpoint cp) {
    final local = cp.before;
    return local != null &&
        local.isReady &&
        local.remoteUpdatedAt.isNotEmpty &&
        local.sourceVersion == cp.remote.sourceVersion &&
        local.remoteUpdatedAt == _updatedAtOf(cp.remote);
  }

  static String _updatedAtOf(Deck deck) =>
      deck.updatedAt?.toUtc().toIso8601String() ?? '';

  /// Re-reads only the cards: a first download's card snapshot predates the
  /// online session it runs beside, so reviews the server took meanwhile are
  /// picked up.
  Future<bool> _refreshCards(String deckId, _Checkpoint cp) async {
    final tookOver = await _seedDownload(deckId);
    await _putDeck(deckId, cp, null, complete: true, tookOver: tookOver);
    _report(deckId, 1);
    return true;
  }

  /// Seeds the cards of a download. The result tells whether they replaced
  /// the outdated ones: the mark was set before they were requested, no
  /// postpone could still be applied then and none was sent since.
  Future<bool Function()> _seedDownload(
    String deckId, {
    Future<void> Function()? commitFacts,
  }) async {
    final marked = (await _store.getDeck(deckId))?.cardsOutdated == true;
    final settled = !mayStillPostpone(deckId, nowSec: _nowSec);
    final postpones = _postpones[deckId];
    final seeded = await _seedCards(deckId, commitFacts: commitFacts);
    return () => marked && seeded && settled && postpones == _postpones[deckId];
  }

  /// Writes the deck row; null [tags] keeps the stored ones. Not stopped by a
  /// halt, which waits for this run: the new facts and cards are already in.
  Future<void> _putDeck(
    String deckId,
    _Checkpoint cp,
    List<Tag>? tags, {
    required bool complete,
    required bool Function() tookOver,
  }) async {
    // The current row: sync flushes, tag loads and postpones may have written
    // it meanwhile.
    await _store.updateDeck(
      deckId,
      (local) => _buildDeck(
        deckId,
        cp.remote,
        local,
        tags ?? local?.tags ?? const [],
        // A flush that refreshed the counters during the download has
        // newer ones than the deck fetched before it.
        countsAt: local?.lastSyncedAt == cp.before?.lastSyncedAt
            ? cp.fetchedAt
            : null,
        complete: complete,
      ).copyWith(cardsOutdated: tookOver() ? false : null),
    );
  }

  /// Fetches the deck, then takes over the fact pages a paused run of the same
  /// snapshot saved. Only such a run keeps the paused bar; any other starts it
  /// over and replaces the saved checkpoint.
  Future<_Checkpoint> _startCheckpoint(
    String deckId, {
    required bool resume,
  }) async {
    final fetchedAt = _nowSec();
    final remote = await _fetchDeck(deckId);
    _checkHalted(deckId);
    final cp = _Checkpoint(remote, await _store.getDeck(deckId), fetchedAt);
    final saved = resume ? await _store.getDownloadCheckpoint(deckId) : null;
    if (saved == null || !await _restore(deckId, cp, saved)) {
      _notifier(deckId).value = 0;
      await _store.deleteStagedFacts(deckId);
      await _store.putDownloadCheckpoint(deckId, cp.toJson());
    }
    _report(deckId, _deckShare);
    return cp;
  }

  /// Fills [cp] from [saved] when it read the same snapshot and `updated_at`
  /// and its facts are all still stored. A checkpoint without `updated_at`
  /// predates it and is not restored.
  Future<bool> _restore(
    String deckId,
    _Checkpoint cp,
    Map<String, dynamic> saved,
  ) async {
    if (saved
        case {
          'sourceVersion': final int version,
          'updatedAt': final String updatedAt,
          'factTotal': final int? total,
          'factIds': final List<dynamic> ids,
          'tags': final List<dynamic> tags,
          'factsDone': final bool done,
        }
        when version == cp.remote.sourceVersion &&
            updatedAt == _updatedAtOf(cp.remote)) {
      final rows = cp.staged
          ? await _store.getStagedFacts(deckId)
          : await _store.getFacts(deckId);
      final stored = {for (final f in rows) f.id: f};
      final facts = [for (final id in ids) stored[id]];
      if (facts.contains(null)) return false;
      cp.facts.addAll(facts.nonNulls);
      for (final t in tags) {
        final tag = Tag.fromJson(Map<String, dynamic>.from(t as Map));
        cp.tags[tag.id] = tag;
      }
      cp
        ..factTotal = total
        ..factsDone = done;
      return true;
    }
    return false;
  }

  Future<void> _forgetCheckpoint(String deckId) async {
    try {
      await _store.deleteDownloadCheckpoint(deckId);
      await _store.deleteStagedFacts(deckId);
    } catch (e) {
      logger.w('Offline download checkpoint of deck=$deckId kept: $e');
    }
  }

  /// [countsAt]: when the server review counters of [remote] were fetched, to
  /// replace the local ones; null keeps the local counters. Queued reviews
  /// are added on top of either when stats are computed.
  OfflineDeck _buildDeck(
    String deckId,
    Deck remote,
    OfflineDeck? local,
    List<Tag> tags, {
    int? countsAt,
    bool complete = true,
  }) {
    final ready = local != null && local.isReady ? local : null;
    // A row that is not ready only holds a postpone mark, no counters.
    final kept = countsAt == null ? ready : null;
    return OfflineDeck(
      id: deckId,
      name: remote.name,
      fields: remote.fields,
      rate: remote.rate,
      sourceDeckId: remote.sourceDeckId,
      sourceVersion: remote.sourceVersion,
      totalReviews: kept?.totalReviews ?? remote.stats.totalReviews,
      totalReviewsToday:
          kept?.totalReviewsToday ?? remote.stats.totalReviewsToday,
      downloadedAt: ready?.downloadedAt ?? _nowSec(),
      lastSyncedAt: countsAt ?? local?.lastSyncedAt ?? 0,
      tags: tags,
      // Left empty after missed facts or media, so the next refresh fetches
      // them again.
      remoteUpdatedAt: complete ? _updatedAtOf(remote) : '',
      // This run may have listed the cards before the postpone.
      cardsOutdated: local?.cardsOutdated ?? false,
      cardsRefreshDue: local?.cardsRefreshDue ?? 0,
    );
  }

  /// Fetches the fact pages into [cp], continuing after the pages it already
  /// holds. Tags are later ordered by id, the order of `GET /api/tags` used by
  /// the online tag filter. Returns false when the fact ids cannot prove
  /// every listed fact was saved.
  Future<bool> _syncFacts(String deckId, _Checkpoint cp) async {
    final deck = _buildDeck(deckId, cp.remote, cp.before, const []);
    final imported = deck.sourceDeckId.isNotEmpty;
    final stored = imported
        ? await _factsAtSnapshot(deck)
        : <String, OfflineFact>{};
    final total = await _factCount(deckId);
    // Facts added or deleted meanwhile shift the offsets, so start over.
    if (total == null || total != cp.factTotal) _restartFacts(cp, total);
    await _fetchFactPages(deckId, cp, stored, imported: imported);
    var ids = await _liveFactIds(deckId);
    if (ids != null && _missesAny(cp, ids)) {
      // A fact added or deleted while paging shifted the offsets past some.
      logger.w('Offline facts of deck=$deckId incomplete, fetching again');
      _restartFacts(cp, ids.length);
      await _fetchFactPages(deckId, cp, stored, imported: imported);
      // Re-read, or a fact added meanwhile would be dropped as deleted.
      ids = await _liveFactIds(deckId);
    }
    _report(deckId, _deckShare + _factsShare);
    cp.liveIds = ids;
    cp.factsDone = true;
    await _store.putDownloadCheckpoint(deckId, cp.toJson());
    return ids != null && !_missesAny(cp, ids);
  }

  /// Restored facts of an imported deck whose version lookup failed are looked
  /// up again, or their media would be fetched unpinned and refused.
  Future<void> _pinRestoredFacts(String deckId, _Checkpoint cp) async {
    if (cp.remote.sourceDeckId.isEmpty) return;
    final pinned = await _pinMediaVersions(deckId, cp.facts, const {});
    _checkHalted(deckId);
    final changed = [
      for (var i = 0; i < pinned.length; i++)
        if (!identical(pinned[i], cp.facts[i])) pinned[i],
    ];
    if (changed.isEmpty) return;
    await _saveFacts(cp, changed);
    cp.facts
      ..clear()
      ..addAll(pinned);
  }

  /// False too when the fact ids cannot be read, so the facts are fetched.
  Future<bool> _listsSameFacts(String deckId, _Checkpoint cp) async {
    final ids = cp.liveIds = await _liveFactIds(deckId);
    return ids != null && ids.length == cp.facts.length && !_missesAny(cp, ids);
  }

  void _restartFacts(_Checkpoint cp, int? total) {
    cp.facts.clear();
    cp.tags.clear();
    cp.factTotal = total;
    cp.factsDone = false;
  }

  bool _missesAny(_Checkpoint cp, List<String> ids) {
    final got = {for (final f in cp.facts) f.id};
    return ids.any((id) => !got.contains(id));
  }

  Future<void> _fetchFactPages(
    String deckId,
    _Checkpoint cp,
    Map<String, OfflineFact> stored, {
    required bool imported,
  }) async {
    final total = cp.factTotal;
    OfflineFactsPage page;
    do {
      // First the pages a restored checkpoint holds, then each page fetched.
      if (total != null && total > 0) {
        _report(deckId, _deckShare + _factsShare * cp.facts.length / total);
      }
      page = await _fetchFactsPage(deckId, factsPageSize, cp.facts.length);
      final facts = imported
          ? await _pinMediaVersions(deckId, page.facts, stored)
          : page.facts;
      _checkHalted(deckId);
      await _saveFacts(cp, facts);
      cp.facts.addAll(facts);
      for (final t in page.tags) {
        cp.tags[t.id] = t;
      }
      await _store.putDownloadCheckpoint(deckId, cp.toJson());
    } while (page.hasMore && page.facts.isNotEmpty);
  }

  /// Fact count for the progress only; null when it cannot be read.
  Future<int?> _factCount(String deckId) async {
    try {
      return (await _fetchFactIds(deckId))?.length;
    } catch (_) {
      return null;
    }
  }

  /// The unpaged fact ids, which prove which facts exist; null when they
  /// cannot be read.
  Future<List<String>?> _liveFactIds(String deckId) async {
    try {
      return await _fetchFactIds(deckId);
    } catch (e) {
      logger.w('Offline fact ids of deck=$deckId failed: $e');
      return null;
    }
  }

  Future<void> _saveFacts(_Checkpoint cp, List<OfflineFact> facts) =>
      cp.staged ? _store.putStagedFacts(facts) : _store.putFacts(facts);

  /// Moves staged facts into the study copy and drops deleted ones. Offset
  /// paging skips facts when the deck changes meanwhile, so only the unpaged
  /// id list proves a fact was deleted.
  Future<void> _commitFacts(String deckId, _Checkpoint cp) async {
    if (cp.staged) await _store.putFacts(cp.facts);
    final live = cp.liveIds?.toSet();
    if (live == null) return;
    final gone = [
      for (final f in await _store.getFacts(deckId))
        if (!live.contains(f.id)) f.id,
    ];
    if (gone.isNotEmpty) await _store.deleteFacts(deckId, gone);
  }

  /// Stored facts, when they were resolved against the same import snapshot.
  Future<Map<String, OfflineFact>> _factsAtSnapshot(OfflineDeck deck) async {
    final local = await _store.getDeck(deck.id);
    if (local?.sourceVersion != deck.sourceVersion) return const {};
    return {for (final f in await _store.getFacts(deck.id)) f.id: f};
  }

  /// Imported decks may only fetch the author's media at a pinned version.
  /// A failed lookup leaves the fact unresolved (retried on the next sync).
  /// One failing after the app left the foreground pauses the download before
  /// the page is saved, so it runs again on resume.
  Future<List<OfflineFact>> _pinMediaVersions(
    String deckId,
    List<OfflineFact> facts,
    Map<String, OfflineFact> stored,
  ) async {
    final result = [...facts];
    final pending = <int>[];
    for (var i = 0; i < result.length; i++) {
      final ids = result[i].mediaIds;
      if (result[i].mediaVersions != null || ids.isEmpty) continue;
      final old = stored[result[i].id];
      final reusable =
          old?.mediaVersions != null &&
          old!.mediaIds.length == ids.length &&
          old.mediaIds.containsAll(ids);
      if (reusable) {
        result[i] = result[i].withMediaVersions(old.mediaVersions);
      } else {
        pending.add(i);
      }
    }
    var next = 0;
    var interrupted = false;
    // Leaving the app starts no new lookup; those running settle first.
    bool more() {
      if (next == pending.length) return false;
      if (_inBackground) interrupted = true;
      return !interrupted;
    }

    Future<void> worker() async {
      while (more()) {
        await _inSlot(_lookupSlots, deckId, () async {
          if (!more()) return; // Changed while waiting for the slot.
          final i = pending[next++];
          final fact = result[i];
          result[i] = fact.withMediaVersions(
            await _lookupVersions(deckId, fact),
          );
        });
      }
    }

    await Future.wait([
      for (var w = 0; w < versionLookupConcurrency; w++) worker(),
    ]);
    if (interrupted) throw const _DownloadInterrupted();
    return result;
  }

  Future<Map<String, int>?> _lookupVersions(
    String deckId,
    OfflineFact fact,
  ) async {
    try {
      final versions = await _fetchMediaVersions(deckId, fact.id);
      // The lookup reads any failure as null, which one cut off by leaving
      // the app must not save as an unpinned fact.
      if (versions == null && _leftForeground.contains(deckId)) {
        throw const _DownloadInterrupted();
      }
      return versions;
    } catch (e, s) {
      if (_leftForeground.contains(deckId)) rethrow;
      logger.e(
        'Offline media versions of ${fact.id} failed: $e',
        stackTrace: s,
      );
      return null;
    }
  }

  /// [commitFacts] runs once the cards are fetched, before any is written.
  /// [overwrite] also replaces cards written or deleted meanwhile, which a
  /// download that listed them earlier may have done; queued changes are always
  /// kept, and so is every local card while a postpone is queued: the server
  /// still lists the schedule from before it. Returns false in that case.
  /// With [overwrite] the cards are listed again when the list misses a review,
  /// hiding or deletion made or uploaded meanwhile.
  Future<bool> _seedCards(
    String deckId, {
    bool overwrite = false,
    FetchCardsFn? fetchCards,
    Future<void> Function()? commitFacts,
  }) async {
    final postponed = await _hasQueuedPostpone(deckId);
    final localBefore = await _store.getCards(deckId);
    final before = {for (final c in localBefore) c.id: _row(c)};
    // An upload confirmed during the listing leaves the row of a card with a
    // hide queued as it is, so the list may miss the review.
    final reviewed = {
      for (final op in await _store.getOperations())
        if (op.deckId == deckId && op.type != StudySyncType.hide) op.cardId,
    };
    final scheduleBefore = {
      for (final c in localBefore)
        if (!reviewed.contains(c.id)) c.id: (c.lastReview, c.dueDate),
    };
    final remote = await (fetchCards ?? _fetchCards)(deckId);
    _checkHalted(deckId);
    final seeded = await _cardTurns.run<bool?>(deckId, () async {
      if (overwrite && await _missesChange(deckId, remote, before)) {
        return null;
      }
      await commitFacts?.call();
      return _commitCards(
        deckId,
        remote,
        before,
        scheduleBefore,
        postponed: postponed || await _hasQueuedPostpone(deckId),
        overwrite: overwrite,
      );
    });
    return seeded ??
        await _seedCards(
          deckId,
          overwrite: overwrite,
          fetchCards: fetchCards,
          commitFacts: commitFacts,
        );
  }

  /// Whether a local card changed since [before] and is ahead of [remote].
  /// Queued changes do not count, as they are kept anyway.
  Future<bool> _missesChange(
    String deckId,
    List<OfflineCard> remote,
    Map<String, String> before,
  ) async {
    final local = {for (final c in await _store.getCards(deckId)) c.id: c};
    return remote.any((listed) {
      final card = local[listed.id];
      if (card == null) return before.containsKey(listed.id);
      if (card.dirty || before[card.id] == _row(card)) return false;
      // A review confirmed while the list was in flight can have a last
      // review behind the listed clock, so any schedule change counts.
      return card.lastReview != listed.lastReview ||
          card.dueDate != listed.dueDate ||
          card.hidden != listed.hidden;
    });
  }

  static String _row(OfflineCard c) => jsonEncode(c.toJson());

  /// Writes the listed [remote] cards, see [_seedCards]. [before] holds the
  /// local rows from before they were requested.
  Future<bool> _commitCards(
    String deckId,
    List<OfflineCard> remote,
    Map<String, String> before,
    Map<String, (int, int)> scheduleBefore, {
    required bool postponed,
    required bool overwrite,
  }) async {
    // Operations first: a hide writes the card and its operation together, so
    // the cards read after it cannot miss a hide the queue already lists.
    final queued = [
      for (final op in await _store.getOperations())
        if (op.deckId == deckId) op,
    ];
    final local = await _store.getCards(deckId);
    // A card written while the list was in flight (e.g. an upload confirmed
    // it) or deleted meanwhile is newer than the listed copy.
    final localIds = {for (final c in local) c.id};
    final hideOnly =
        {
          for (final op in queued)
            if (op.type == StudySyncType.hide) op.cardId,
        }..removeAll({
          for (final op in queued)
            if (op.type != StudySyncType.hide) op.cardId,
        });
    final localById = {for (final c in local) c.id: c};
    final keepIds = {
      if (postponed) ...localIds,
      if (!overwrite) ...before.keys.where((id) => !localIds.contains(id)),
      for (final c in local)
        if (c.dirty || (!overwrite && before[c.id] != _row(c))) c.id,
      for (final op in queued) op.cardId,
    };
    final updates = [
      for (final c in remote)
        if (!keepIds.contains(c.id))
          c
        else if (!postponed &&
            hideOnly.contains(c.id) &&
            localById[c.id] != null &&
            scheduleBefore[c.id] ==
                (localById[c.id]!.lastReview, localById[c.id]!.dueDate))
          localById[c.id]!.copyWith(
            lastReview: c.lastReview,
            dueDate: c.dueDate,
          ),
    ];
    if (updates.isNotEmpty) {
      // A hide or review can land after the reads above.
      final latest = {
        for (final c in await _store.getCards(deckId)) c.id: _row(c),
      };
      updates.removeWhere((c) {
        final seen = localById[c.id];
        return seen == null
            ? latest.containsKey(c.id)
            : latest[c.id] != _row(seen);
      });
      final added = [
        for (final c in updates)
          if (!localById.containsKey(c.id)) c,
      ];
      for (final c in updates) {
        final seen = localById[c.id];
        if (seen == null) continue;
        await _store.updateCard(deckId, c.id, (current, _) {
          return _row(current) == _row(seen) ? c : null;
        });
      }
      if (added.isNotEmpty) await _store.putCards(added);
    }
    // Cards deleted on the server; dirty ones are dropped by their sync's 404.
    // A hide or review can land after [local] was read.
    final remoteIds = {for (final c in remote) c.id};
    final current = {for (final c in await _store.getCards(deckId)) c.id: c};
    final queuedNow = {
      for (final op in await _store.getOperations())
        if (op.deckId == deckId) op.cardId,
    };
    final gone = [
      for (final c in local)
        if (!remoteIds.contains(c.id) &&
            !keepIds.contains(c.id) &&
            current[c.id] != null &&
            !current[c.id]!.dirty &&
            !queuedNow.contains(c.id))
          c.id,
    ];
    if (gone.isNotEmpty) {
      final latest = {for (final c in await _store.getCards(deckId)) c.id: c};
      final stillQueued = {
        for (final op in await _store.getOperations())
          if (op.deckId == deckId) op.cardId,
      };
      final drop = [
        for (final id in gone)
          if (latest[id] != null &&
              !latest[id]!.dirty &&
              !stillQueued.contains(id))
            id,
      ];
      if (drop.isNotEmpty) await _store.deleteCards(deckId, drop);
    }
    return !postponed;
  }

  Future<bool> _hasQueuedPostpone(String deckId) async =>
      (await _store.getOperations()).any(
        (op) => op.deckId == deckId && op.type == StudySyncType.postpone,
      );

  /// Returns false when any file failed to download. Files come in batches
  /// first; whatever the batches leave is fetched one file at a time.
  Future<bool> _downloadFactMedia(
    String deckId,
    List<OfflineFact> facts,
  ) async {
    final mediaKeys = {
      for (final f in facts)
        for (final e in f.entries) ...[
          f.mediaKey(e.audio),
          f.mediaKey(e.image),
        ],
    }..remove('');
    // Files saved before a pause count from the start, so the bar resumes
    // where it stopped instead of waiting for the per-file pass at the end.
    final recorded = {
      for (final key in mediaKeys)
        if (!await _needsFetch(key)) key,
    };
    var done = recorded.length;
    void report() {
      const started = _deckShare + _factsShare;
      const span = 1 - _cardsShare - started;
      _report(deckId, started + span * done / mediaKeys.length);
    }

    void tick() {
      done++;
      report();
    }

    if (done > 0) report();
    final batched = await _downloadMediaBatches(
      deckId,
      mediaKeys.difference(recorded),
      tick,
    );
    final rest = [
      for (final key in mediaKeys)
        if (!batched.settled.contains(key)) key,
    ];
    final filesComplete = await _downloadMediaFiles(
      deckId,
      rest,
      (key) => recorded.contains(key) ? null : tick(),
    );
    return batched.complete && filesComplete;
  }

  /// Fetches [keys] one file at a time; false when any failed.
  Future<bool> _downloadMediaFiles(
    String deckId,
    List<String> keys,
    void Function(String key) tick,
  ) async {
    var complete = true;
    var interrupted = false;
    var next = 0;
    // Leaving the foreground pauses the download: files in flight finish,
    // no new one starts, and it resumes when the app is back.
    bool more() {
      if (next == keys.length) return false;
      if (_inBackground) interrupted = true;
      return !interrupted;
    }

    Future<void> worker() async {
      while (more()) {
        await _inSlot(_fileSlots, deckId, () async {
          if (!more()) return; // Changed while waiting for the slot.
          final key = keys[next++];
          try {
            await _downloadOne(deckId, key);
          } on _DownloadHalted {
            rethrow;
          } catch (e, s) {
            if (_leftForeground.contains(deckId)) {
              interrupted = true;
              logger.w('Offline media $key paused with the app: $e');
              return; // Not saved, so not counted in the progress.
            } else {
              complete = false;
              logger.e('Offline media $key failed: $e', stackTrace: s);
            }
          }
          tick(key);
        });
      }
    }

    await Future.wait([
      for (var w = 0; w < mediaDownloadConcurrency; w++) worker(),
    ]);
    if (interrupted || _inBackground) {
      throw const _DownloadInterrupted();
    }
    return complete;
  }

  /// Fetches the uncached [keys] [mediaBatchSize] per request, fewer when a
  /// background body would pass [backgroundBatchBodyBytes]. Returns the
  /// keys it settled: saved, or refused by the server, which clears
  /// `complete`. A failed batch's missing keys go into a new batch, until more
  /// than [mediaBatchRetries] failures in a row; after that, or on a server
  /// without the batch endpoint, the rest is left to the per-file loop. A
  /// failure in the background or while the device is offline pauses the
  /// download instead.
  Future<({Set<String> settled, bool complete})> _downloadMediaBatches(
    String deckId,
    Set<String> keys,
    void Function() tick,
  ) async {
    final batches = _splitMediaBatches(keys);
    final settled = <String>{};
    var complete = true;
    var failed = false;
    var interrupted = false;
    var failures = 0;
    var outages = 0;
    Future<void>? backoff;
    var next = 0;
    Future<void> onPart(String key, Stream<List<int>>? bytes) async {
      if (bytes == null) {
        complete = false;
        logger.e('Offline media $key refused by the server');
      } else {
        await _saveMediaStream(deckId, key, bytes);
      }
      settled.add(key);
      failures = 0;
      tick();
    }

    bool more() {
      if (next == batches.length || failed) return false;
      if (_inBackground && !_batchesInBackground) interrupted = true;
      return !interrupted;
    }

    Future<void> backOff() async {
      // In the background the network is likely cut off, so retries fail too.
      if (_inBackground || await _isKnownOffline()) {
        interrupted = true;
      } else if (failures > mediaBatchRetries) {
        failed = true;
      } else if (!_isHalted(deckId)) {
        // A halt during the check above could not cancel this wait.
        final delay = Duration(seconds: 1 << max(0, failures - 1));
        await _cancellable(
          deckId,
          (cancel) => Future.any([
            _wait(delay < mediaBatchMaxBackoff ? delay : mediaBatchMaxBackoff),
            cancel,
          ]),
        );
      }
    }

    Future<void> runNext() async {
      // No await until the batch is registered, so a halt either stops it
      // here or completes its cancel.
      _checkHalted(deckId);
      final batch = batches[next++];
      final outagesBefore = outages;
      try {
        await _cancellable(
          deckId,
          (cancel) => _downloadMediaBatch(batch, onPart, cancel),
        );
      } on _DownloadHalted {
        rethrow;
      } catch (e) {
        // A batch cancelled by the halt fails; the halt is the reason.
        _checkHalted(deckId);
        logger.w('Offline media batch failed: $e');
        if (e is MediaBatchUnsupported) {
          failed = true;
          return;
        }
        final missing = [...batch.where((k) => !settled.contains(k))];
        if (missing.isEmpty) return;
        batches.add(missing);
        // Another batch cut off by the same outage has counted it already.
        if (outages != outagesBefore) return;
        outages++;
        failures++;
        backoff = backOff();
      }
    }

    Future<void> worker() async {
      while (more()) {
        // Waits without a slot, so other decks go on.
        final waited = backoff;
        await waited;
        if (_batchesInBackground) {
          if (more()) await runNext();
        } else {
          // The deck may have no batch left once the slot is free.
          await _inSlot(_batchSlots, deckId, () async {
            // A failure while waiting for the slot set a new backoff.
            if (identical(waited, backoff) && more()) await runNext();
          });
        }
      }
    }

    // The OS downloader queues background batches itself and runs them while
    // the app is suspended, so all of them are handed over at once.
    final workers = _batchesInBackground
        ? batches.length
        : mediaBatchConcurrency;
    // A worker that re-queues a batch is still running, so it picks it up.
    await Future.wait([for (var w = 0; w < workers; w++) worker()]);
    if (interrupted) throw const _DownloadInterrupted();
    return (settled: settled, complete: complete);
  }

  /// Runs [action] in one of [slots]. A halt ends the wait for it, which may
  /// be long behind other decks.
  Future<T> _inSlot<T>(
    Slots slots,
    String deckId,
    Future<T> Function() action,
  ) async {
    _checkHalted(deckId);
    late final T result;
    try {
      await _cancellable(deckId, (cancel) async {
        result = await slots.run(action, cancel: cancel);
      });
    } on SlotCancelled {
      throw _DownloadHalted();
    }
    return result;
  }

  /// Runs [action], whose cancel completes when the deck is halted.
  Future<void> _cancellable(
    String deckId,
    Future<void> Function(Future<void> cancel) action,
  ) async {
    final cancel = Completer<void>();
    final cancels = _batchCancels.putIfAbsent(deckId, () => {})..add(cancel);
    try {
      await action(cancel.future);
    } finally {
      cancels.remove(cancel);
      if (cancels.isEmpty) _batchCancels.remove(deckId);
    }
  }

  List<List<String>> _splitMediaBatches(Iterable<String> keys) {
    final batches = <List<String>>[];
    var batch = <String>[];
    var bytes = 0;
    for (final key in keys) {
      // UTF-8 bytes of the key's item as the task escapes it, plus a few
      // bytes to spare.
      final size = _batchesInBackground
          ? utf8
                .encode(
                  jsonEncode(jsonEncode(mediaBatchRequest([key])['items'])),
                )
                .length
          : 0;
      if (batch.length == mediaBatchSize ||
          batch.isNotEmpty && bytes + size > backgroundBatchBodyBytes) {
        batches.add(batch);
        batch = [];
        bytes = 0;
      }
      batch.add(key);
      bytes += size;
    }
    if (batch.isNotEmpty) batches.add(batch);
    return batches;
  }

  /// True when no file is recorded for [mediaKey]. A recorded one whose file
  /// is gone, or a cache that cannot be read, is left to the per-file download.
  Future<bool> _needsFetch(String mediaKey) async {
    try {
      return await _store.getMediaPath(mediaKey) == null;
    } catch (_) {
      return false;
    }
  }

  String _mediaBase(String deckId, String mediaKey) =>
      '$_mediaRootDir/$deckId/${mediaKey.replaceFirst('?', '_')}';

  Future<void> _saveMediaStream(
    String deckId,
    String mediaKey,
    Stream<List<int>> bytes,
  ) async {
    final base = _mediaBase(deckId, mediaKey);
    final tmpPath = '$base.part';
    final sink = (await File(tmpPath).create(recursive: true)).openWrite();
    try {
      await sink.addStream(bytes);
    } catch (_) {
      // After a write error close() fails too; the first error is the one.
      await sink.close().catchError((_) {});
      await File(tmpPath).delete();
      rethrow;
    }
    await sink.close();
    await _dropIfHalted(deckId, tmpPath);
    await _keepMedia(mediaKey, base, tmpPath);
  }

  Future<void> _downloadOne(String deckId, String mediaKey) async {
    final cached = await _store.getMediaPath(mediaKey);
    if (cached != null && await File(cached).exists()) return;
    final base = _mediaBase(deckId, mediaKey);
    final tmpPath = '$base.part';
    final url = Api.mediaById.replaceFirst('{id}', mediaKey);
    final written = await _downloadMedia(url, tmpPath);
    await _dropIfHalted(deckId, tmpPath);
    if (written == null || written.isEmpty) {
      throw StateError('download returned no file');
    }
    await _keepMedia(mediaKey, base, tmpPath);
  }

  Future<void> _dropIfHalted(String deckId, String tmpPath) async {
    if (!_isHalted(deckId)) return;
    final tmp = File(tmpPath);
    if (await tmp.exists()) await tmp.delete();
    throw _DownloadHalted();
  }

  Future<void> _keepMedia(String mediaKey, String base, String tmpPath) async {
    final path = '$base${await mediaFileExtension(tmpPath)}';
    await File(tmpPath).rename(path);
    await _store.putMediaPath(mediaKey, path);
  }
}

/// Deletes cached media files no stored fact references any more (facts
/// deleted or edited, decks removed). Facts of a deck still downloading count
/// too, though its deck row is written only at the end.
Future<void> pruneUnusedMedia(OfflineLearningStore store) async {
  final used = <String>{
    for (final fact in await store.getAllFacts())
      for (final id in fact.mediaIds) fact.mediaKey(id),
  };
  for (final MapEntry(:key, :value) in (await store.getMediaPaths()).entries) {
    if (used.contains(key)) continue;
    final file = File(value);
    if (await file.exists()) await file.delete();
    await store.deleteMedia(key);
  }
}

/// File extension (with dot) sniffed from the file's leading bytes, or '' when
/// the format is unknown. Players and image decoders rely on it.
Future<String> mediaFileExtension(String path) async {
  final file = await File(path).open();
  final head = await file.read(12);
  await file.close();
  bool at(int offset, List<int> bytes) =>
      head.length >= offset + bytes.length &&
      [for (var i = 0; i < bytes.length; i++) head[offset + i]].join(',') ==
          bytes.join(',');
  const riff = [0x52, 0x49, 0x46, 0x46];
  if (at(0, [0x89, 0x50, 0x4E, 0x47])) return '.png';
  if (at(0, [0xFF, 0xD8, 0xFF])) return '.jpg';
  if (at(0, [0x47, 0x49, 0x46, 0x38])) return '.gif';
  if (at(0, riff) && at(8, [0x57, 0x45, 0x42, 0x50])) return '.webp';
  if (at(0, riff) && at(8, [0x57, 0x41, 0x56, 0x45])) return '.wav';
  // MP3 frame sync (11 set bits) with layer III of any MPEG version; AAC ADTS
  // sync (12 set bits) with layer 00.
  final sync = head.length >= 2 && head[0] == 0xFF;
  if (at(0, [0x49, 0x44, 0x33]) ||
      (sync && head[1] & 0xE0 == 0xE0 && head[1] & 0x06 == 0x02)) {
    return '.mp3';
  }
  if (sync && head[1] & 0xF6 == 0xF0) return '.aac';
  if (at(0, [0x66, 0x4C, 0x61, 0x43])) return '.flac';
  if (at(0, [0x4F, 0x67, 0x67, 0x53])) return '.ogg';
  if (at(0, [0x1A, 0x45, 0xDF, 0xA3])) return '.webm';
  if (at(4, [0x66, 0x74, 0x79, 0x70])) return '.m4a';
  return '';
}
