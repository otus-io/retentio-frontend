import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/core/error/raw_api_error_message.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/shared_suggestion.dart';
import 'package:retentio/screen/deck/deck_widgets/contribution_audio.dart';
import 'package:retentio/services/apis/shared_suggestion_service.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/app_toast.dart';

ContributionAudioController _clipController() =>
    ContributionAudioController(fetchClip: SharedSuggestionService.cacheClip);

/// Owner's list of recordings and corrections that trusted signers offer for
/// the deck's own cards. Entries are accepted or dismissed one by one or all
/// at once.
class SharedSuggestionsSheet extends StatefulWidget {
  const SharedSuggestionsSheet({
    super.key,
    required this.deckId,
    this.createAudioController = _clipController,
    this.service,
    this.onAccepted,
  });

  final String deckId;

  /// Builds the sheet's single shared audio player; tests inject a fake.
  final ContributionAudioController Function() createAudioController;

  /// Tests inject a fake; defaults to [SharedSuggestionService.of].
  final SharedSuggestionService? service;

  /// Called after an accept that applied at least one suggestion.
  final VoidCallback? onAccepted;

  @override
  State<SharedSuggestionsSheet> createState() => _SharedSuggestionsSheetState();
}

class _SharedSuggestionsSheetState extends State<SharedSuggestionsSheet> {
  late final ContributionAudioController _audio = widget
      .createAudioController();

  /// Keeps a clip cached for an earlier suggestion from playing in its place.
  /// Renewed on every load, since a suggestion's recording can have changed.
  String _rev = DateTime.now().microsecondsSinceEpoch.toString();

  SharedSuggestionService get _service =>
      widget.service ?? SharedSuggestionService.of;

  SharedSuggestionPage? _page;
  bool _enabled = true;

  /// The switch has its own endpoint, so it works even when the queue does not.
  bool _enabledKnown = false;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _audio.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    unawaited(_audio.stop());
    _rev = DateTime.now().microsecondsSinceEpoch.toString();
    setState(() => _error = null);
    try {
      final enabled = await _service.getEnabled(widget.deckId);
      if (!mounted) return;
      setState(() {
        _enabled = enabled;
        _enabledKnown = true;
      });
      final page = await _service.list(widget.deckId);
      if (!mounted) return;
      setState(() => _page = page);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = rawApiErrorMessage(e));
    }
  }

  Future<void> _loadMore() async {
    final page = _page;
    if (page == null || !page.hasMore || _busy) return;
    setState(() => _busy = true);
    try {
      final next = await _service.list(widget.deckId, cursor: page.nextCursor);
      if (!mounted) return;
      // The list can shift between pages, so never show an entry twice.
      final seen = {for (final i in page.items) i.key};
      setState(() {
        _page = SharedSuggestionPage(
          summary: next.summary,
          items: [
            ...page.items,
            ...next.items.where((i) => !seen.contains(i.key)),
          ],
          nextCursor: next.nextCursor,
        );
      });
    } catch (e) {
      if (!mounted) return;
      _toastError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toastError(Object e) {
    final loc = AppLocalizations.of(context)!;
    AppToast.error(
      context,
      ApiErrorMessages.resolve(rawApiErrorMessage(e), loc),
    );
  }

  Future<void> _accept(Map<String, dynamic> scope) async {
    final loc = AppLocalizations.of(context)!;
    setState(() => _busy = true);
    try {
      final result = await _service.accept(widget.deckId, scope);
      // Before the mounted check: the deck changed even if the sheet is gone.
      if (result.accepted > 0) widget.onAccepted?.call();
      if (!mounted) return;
      // One toast: what was applied, then what was not.
      final notes = [
        if (result.accepted > 0) loc.sharedSuggestionsAccepted(result.accepted),
        if (result.failed > 0) loc.sharedSuggestionsFailed(result.failed),
        if (result.refreshed > 0)
          loc.sharedSuggestionsRefreshed(result.refreshed),
        if (result.withdrawn > 0)
          loc.sharedSuggestionsWithdrawn(result.withdrawn),
      ];
      final message = notes.isEmpty
          ? loc.sharedSuggestionsAccepted(0)
          : notes.join(' · ');
      if (result.accepted > 0 && notes.length == 1 || notes.isEmpty) {
        AppToast.success(context, message);
      } else {
        AppToast.warning(context, message);
      }
      await _load();
    } catch (e) {
      // A timed-out accept may still have been applied on the server.
      widget.onAccepted?.call();
      if (!mounted) return;
      _toastError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _dismiss(Map<String, dynamic> scope) async {
    final loc = AppLocalizations.of(context)!;
    setState(() => _busy = true);
    try {
      final count = await _service.dismiss(widget.deckId, scope);
      if (!mounted) return;
      AppToast.success(context, loc.sharedSuggestionsDismissed(count));
      await _load();
    } catch (e) {
      if (!mounted) return;
      _toastError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle(bool enabled) async {
    setState(() => _busy = true);
    try {
      final now = await _service.setEnabled(widget.deckId, enabled);
      if (!mounted) return;
      setState(() => _enabled = now);
      if (now) {
        await _load();
      } else {
        // Hidden buttons can no longer pause a clip that is still playing.
        unawaited(_audio.stop());
      }
    } catch (e) {
      if (!mounted) return;
      _toastError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final page = _page;

    final intake = SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(loc.sharedSuggestionsEnable),
      value: _enabled,
      onChanged: _busy ? null : _toggle,
    );

    if (_error != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_enabledKnown) intake,
          Text(
            ApiErrorMessages.resolve(_error!, loc),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          AppButton(label: loc.retry, onPressed: _load),
        ],
      );
    }
    if (page == null) {
      return const Center(child: CircularProgressIndicator());
    }

    // The inbox sheet around it does the scrolling.
    return ListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        intake,
        if (_enabled) ...[
          Text(
            loc.sharedSuggestionsSummary(
              page.summary.open,
              page.summary.accepted,
              page.summary.dismissed,
              page.summary.withdrawn,
            ),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          if (page.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text(loc.sharedSuggestionsEmpty)),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: loc.sharedSuggestionsDismissAll,
                    size: AppButtonSize.sm,
                    variant: AppButtonVariant.secondary,
                    onPressed: _busy ? null : () => _dismiss(_allScope),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppButton(
                    label: loc.sharedSuggestionsAcceptAll(page.summary.open),
                    size: AppButtonSize.sm,
                    onPressed: _busy ? null : () => _accept(_allScope),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final item in page.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _SuggestionCard(
                  deckId: widget.deckId,
                  item: item,
                  audio: _audio,
                  rev: _rev,
                  busy: _busy,
                  onAccept: () => _accept(item.scope),
                  onDismiss: () => _dismiss(item.scope),
                ),
              ),
            if (page.hasMore)
              AppButton(
                label: loc.contributionsLoadMore,
                size: AppButtonSize.sm,
                variant: AppButtonVariant.secondary,
                isLoading: _busy,
                onPressed: _busy ? null : _loadMore,
              ),
          ],
        ],
      ],
    );
  }

  static const _allScope = {'scope': 'all'};
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.deckId,
    required this.item,
    required this.audio,
    required this.rev,
    required this.busy,
    required this.onAccept,
    required this.onDismiss,
  });

  final String deckId;
  final SharedSuggestion item;
  final ContributionAudioController audio;
  final String rev;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDismiss;

  String _kind(AppLocalizations loc) => switch (item.kind) {
    'add' => loc.sharedSuggestionKindAdd,
    'replace' => loc.sharedSuggestionKindReplace,
    _ => loc.sharedSuggestionKindCorrect,
  };

  Widget _side(
    BuildContext context,
    String title,
    SharedSuggestionSide side,
    String which,
  ) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final Widget body;
    if (item.isCorrection) {
      body = Text(side.text.isEmpty ? '—' : side.text);
    } else if (side.audio) {
      body = Align(
        alignment: AlignmentDirectional.centerStart,
        child: ContributionAudioButton(
          url: SharedSuggestionService.audioPath(deckId, item, which, rev: rev),
          controller: audio,
        ),
      );
    } else {
      body = Text(loc.sharedSuggestionsNoRecording);
    }
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.labelSmall?.copyWith(
              color: which == 'after'
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          body,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outline.withValues(alpha: 0.2)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_kind(loc)} · ${item.label}',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(item.preview.isEmpty ? '—' : item.preview),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _side(
                context,
                loc.sharedSuggestionsBefore,
                item.before,
                'before',
              ),
              _side(context, loc.sharedSuggestionsAfter, item.after, 'after'),
            ],
          ),
          if (item.isCorrection && item.translation.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(LucideIcons.triangleAlert, size: 14, color: scheme.error),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    loc.sharedSuggestionsUnsigns(item.translation.join(', ')),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.error,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Text(
            loc.sharedSuggestionsFrom(item.signer, item.sourceDeckName),
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: loc.contributionsDismiss,
                  size: AppButtonSize.sm,
                  variant: AppButtonVariant.secondary,
                  onPressed: busy ? null : onDismiss,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  label: loc.contributionsAccept,
                  size: AppButtonSize.sm,
                  onPressed: busy ? null : onAccept,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
