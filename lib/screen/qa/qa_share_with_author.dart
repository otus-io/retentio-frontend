import 'package:flutter/material.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/services/apis/deck_catalog_service.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Import decks with sign-offs not yet sent to their author. Kept on device so
/// sign-offs still reach the author when QA mode never closes normally (app
/// killed, sent to the background, or offline at the time).
const _kPendingKey = 'qa_share_pending_decks';

Future<Set<String>> _pending() async =>
    ((await SharedPreferences.getInstance()).getStringList(_kPendingKey) ??
            const <String>[])
        .toSet();

Future<void> _savePending(Set<String> ids) async {
  await (await SharedPreferences.getInstance()).setStringList(
    _kPendingKey,
    ids.toList()..sort(),
  );
}

/// Records that [importDeckId] has sign-offs to send; call on each sign-off.
Future<void> markQaSharePending(String importDeckId) async {
  final ids = await _pending();
  if (ids.add(importDeckId)) await _savePending(ids);
}

/// Shares an importer's QA sign-offs with the deck author as a `qa_review`
/// request (the server rebuilds it from every transferable sign-off, so a send
/// covers all earlier sessions too). A success, or "nothing to review", clears
/// the deck's pending mark; any other failure keeps it for a later retry. A
/// success is toasted only when [announce] is set and [context] is still
/// mounted, so the send itself never depends on the opener's widget.
Future<void> shareQaSignOffsWithAuthor(
  BuildContext? context,
  String importDeckId, {
  required bool announce,
}) async {
  try {
    final summary = await DeckCatalogService.of.submitQAReview(
      importDeckId: importDeckId,
    );
    await _clearPending(importDeckId);
    if (announce && context != null && context.mounted) {
      AppToast.success(
        context,
        AppLocalizations.of(context)!.qaReviewSent(summary.aspects),
      );
    }
  } catch (e) {
    if (e.toString().contains('nothing to review')) {
      await _clearPending(importDeckId);
    }
  }
}

Future<void> _clearPending(String importDeckId) async {
  final ids = await _pending();
  if (ids.remove(importDeckId)) await _savePending(ids);
}

/// Sends [importDeckId]'s sign-offs if any are still pending.
Future<void> sharePendingQaSignOffs(String importDeckId) async {
  if ((await _pending()).contains(importDeckId)) {
    await shareQaSignOffsWithAuthor(null, importDeckId, announce: false);
  }
}

/// Retries every deck whose sign-offs were never sent (e.g. on launch).
Future<void> shareAllPendingQaSignOffs() async {
  for (final id in await _pending()) {
    await shareQaSignOffsWithAuthor(null, id, announce: false);
  }
}
