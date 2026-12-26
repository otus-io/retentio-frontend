import 'package:flutter/foundation.dart';
import 'package:retentio/screen/decks/widgets/field_tag_languages.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/core/error/raw_api_error_message.dart';
import 'package:retentio/features/tags/tag_manager_cubit.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/deck_contribution.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/screen/deck/card_widgets/card_wiki_ruby_layout.dart';
import 'package:retentio/screen/deck/deck_widgets/contribution_audio.dart';
import 'package:retentio/screen/deck/deck_widgets/qa_review_preview_sheet.dart';
import 'package:retentio/screen/deck/fact_widgets/fact_edit.dart';
import 'package:retentio/screen/deck/providers/card_audio_mic_handoff.dart';
import 'package:retentio/services/apis/deck_catalog_service.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:retentio/widgets/common_bottom_sheet.dart';

/// Author inbox for open contributions on a **source** deck.
class ContributionsInboxSheet extends StatefulWidget {
  const ContributionsInboxSheet({
    super.key,
    required this.sourceDeckId,
    this.fields = const [],
    this.createAudioController = ContributionAudioController.new,
  });

  final String sourceDeckId;

  /// Builds the sheet's single shared audio player; tests inject a fake.
  final ContributionAudioController Function() createAudioController;

  /// Source deck column names, used to label changed entries and `qa_review` fields.
  final List<String> fields;

  @override
  State<ContributionsInboxSheet> createState() =>
      _ContributionsInboxSheetState();
}

bool contributionCanAccept(DeckContribution c) => c.type != 'report';

/// The deck's shared-suggestion item has its own sheet; the generic accept and
/// PATCH refuse it.
bool contributionIsShared(DeckContribution c) => c.type == 'shared_suggestion';

/// Reports cannot be accepted; the author fixes the fact directly instead.
bool contributionCanEditFact(DeckContribution c) =>
    c.type == 'report' && c.factId.isNotEmpty;

class _ContributionsInboxSheetState extends State<ContributionsInboxSheet> {
  List<DeckContribution>? _items;
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;

  /// Rows the server has sent, including any left out of [_items].
  int _served = 0;
  int _acceptAllDone = 0;
  int _acceptAllTotal = 0;
  bool _acceptingAll = false;
  String? _busyId;

  static const _pageSize = 50;

  late final ContributionAudioController _audio = widget
      .createAudioController();
  late final CardAudioMicHandoffNotifier _micHandoff;
  late final int _micHandoffId;

  List<DeckContribution> get _acceptable =>
      (_items ?? const []).where(contributionCanAccept).toList();

  @override
  void initState() {
    super.initState();
    // FactEdit (opened from a report row) pauses card audio before recording.
    _micHandoff = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(cardAudioMicHandoffProvider.notifier);
    // A verified match above this list may be playing too.
    _micHandoffId = _micHandoff.register(() async {
      await _audio.stop();
      await ContributionAudioController.stopCurrent();
    });
    _load();
  }

  @override
  void dispose() {
    _micHandoff.unregister(_micHandoffId);
    _audio.dispose();
    super.dispose();
  }

  Future<void> _load({bool append = false}) async {
    if (append) {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    } else {
      // A reload (e.g. after accept) may drop the row whose clip is playing.
      unawaited(_audio.stop());
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final offset = append ? _served : 0;
      final page = await DeckCatalogService.of.listContributions(
        widget.sourceDeckId,
        status: 'open',
        limit: _pageSize,
        offset: offset,
      );
      if (!mounted) return;
      setState(() {
        final shown = page.contributions
            .where((c) => !contributionIsShared(c))
            .toList();
        _served = (append ? _served : 0) + page.contributions.length;
        if (append) {
          _items = [...?_items, ...shown];
        } else {
          _items = shown;
        }
        _hasMore = page.hasMore;
      });
    } catch (e) {
      if (!mounted) return;
      if (!append) setState(() => _error = rawApiErrorMessage(e));
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _accept(DeckContribution c) async {
    final loc = AppLocalizations.of(context)!;
    setState(() => _busyId = c.id);
    try {
      final accepted = await DeckCatalogService.of.acceptContribution(
        sourceDeckId: widget.sourceDeckId,
        contributionId: c.id,
      );
      if (!mounted) return;
      final signed = accepted.qaReview?.signedAspects;
      AppToast.success(
        context,
        signed == null
            ? loc.contributionsAccepted
            : loc.qaReviewAccepted(signed),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      AppToast.error(
        context,
        ApiErrorMessages.resolve(rawApiErrorMessage(e), loc),
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _acceptAll() async {
    final loc = AppLocalizations.of(context)!;
    final toAccept = _acceptable;
    if (toAccept.isEmpty || _acceptingAll || _busyId != null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(loc.contributionsAcceptAllConfirmTitle),
        content: Text(
          loc.contributionsAcceptAllConfirmMessage(toAccept.length),
        ),
        actions: [
          AppButton(
            label: loc.cancel,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            variant: AppButtonVariant.ghost,
          ),
          AppButton(
            label: loc.contributionsAccept,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _acceptingAll = true;
      _acceptAllDone = 0;
      _acceptAllTotal = toAccept.length;
    });
    var sent = 0;
    var failed = 0;
    String? lastError;
    try {
      for (final c in toAccept) {
        try {
          await DeckCatalogService.of.acceptContribution(
            sourceDeckId: widget.sourceDeckId,
            contributionId: c.id,
          );
          sent += 1;
        } catch (e) {
          failed += 1;
          lastError = rawApiErrorMessage(e);
        }
        if (mounted) setState(() => _acceptAllDone += 1);
      }
      if (!mounted) return;
      if (failed == 0) {
        AppToast.success(context, loc.contributionsAcceptAllSuccess(sent));
      } else if (sent > 0) {
        AppToast.error(
          context,
          loc.contributionsAcceptAllPartial(sent, failed),
        );
      } else {
        AppToast.error(
          context,
          ApiErrorMessages.resolve(
            lastError ?? 'accept_contribution_failed',
            loc,
          ),
        );
      }
      await _load();
    } finally {
      if (mounted) setState(() => _acceptingAll = false);
    }
  }

  Future<void> _setStatus(DeckContribution c, String status) async {
    final loc = AppLocalizations.of(context)!;
    setState(() => _busyId = c.id);
    try {
      await DeckCatalogService.of.patchContributionStatus(
        sourceDeckId: widget.sourceDeckId,
        contributionId: c.id,
        status: status,
      );
      if (!mounted) return;
      AppToast.success(context, loc.contributionsUpdated);
      await _load();
    } catch (e) {
      if (!mounted) return;
      AppToast.error(
        context,
        ApiErrorMessages.resolve(rawApiErrorMessage(e), loc),
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _editFact(DeckContribution c) {
    final loc = AppLocalizations.of(context)!;
    // FactEdit reloads the deck detail; this stub is only its fallback.
    final deck = Deck(
      id: widget.sourceDeckId,
      name: '',
      rate: 0,
      fields: widget.fields,
      minInterval: 0,
      defInterval: 0,
      maxInterval: 0,
    );
    showCommonBottomSheet<void>(
      context: context,
      fullScreen: true,
      title: loc.editFact,
      child: BlocProvider<TagManagerCubit>(
        create: (_) =>
            TagManagerCubit(usedOn: 'fact', deckId: deck.id)..loadTags(),
        child: FactEdit(
          deck: deck,
          factId: c.factId,
          onSaved: () => _setStatus(c, 'resolved'),
        ),
      ),
    );
  }

  String _fieldLabel(int entry) =>
      entry < widget.fields.length ? widget.fields[entry] : '#${entry + 1}';

  void _openQAReview(DeckContribution c) {
    showCommonBottomSheet<void>(
      context: context,
      title: AppLocalizations.of(context)!.qaReviewViewFields,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      child: QaReviewPreviewSheet(
        sourceDeckId: widget.sourceDeckId,
        contributionId: c.id,
        fieldLabel: _fieldLabel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            ApiErrorMessages.resolve(_error!, loc),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          AppButton(label: loc.retry, onPressed: _load),
        ],
      );
    }

    final items = _items ?? const [];
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.inbox,
              size: 40,
              color: scheme.onSurface.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 10),
            Text(loc.contributionsEmpty, style: theme.textTheme.bodyMedium),
          ],
        ),
      );
    }

    final acceptable = _acceptable;
    final rowBusy = _busyId != null || _acceptingAll;
    final submittedAt = DateFormat.yMMMd(
      Localizations.localeOf(context).toString(),
    ).add_Hm();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (acceptable.isNotEmpty) ...[
          AppButton(
            label: loc.contributionsAcceptAll(acceptable.length),
            size: AppButtonSize.sm,
            isLoading: _acceptingAll,
            onPressed: rowBusy ? null : _acceptAll,
          ),
          if (_acceptingAll) ...[
            const SizedBox(height: 6),
            Text(
              loc.contributionsAcceptAllProgress(
                _acceptAllDone,
                _acceptAllTotal,
              ),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
        ],
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length + (_hasMore ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            if (i >= items.length) {
              return AppButton(
                label: loc.contributionsLoadMore,
                size: AppButtonSize.sm,
                variant: AppButtonVariant.secondary,
                isLoading: _loadingMore,
                onPressed: _loadingMore || _acceptingAll
                    ? null
                    : () => _load(append: true),
              );
            }
            final c = items[i];
            final busy = _busyId == c.id;
            final canAccept = contributionCanAccept(c);
            final canEditFact = contributionCanEditFact(c);
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(
                  color: scheme.outline.withValues(alpha: 0.2),
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    switch (c.type) {
                      DeckContribution.qaReviewType => loc.qaReviewType,
                      'fact_edit' => loc.contributionTypeFactEdit,
                      'fact_add' => loc.contributionTypeFactAdd,
                      'fact_tag_update' => loc.contributionTypeFactTags,
                      'deck_tag_update' => loc.contributionTypeDeckTags,
                      'template_add' => loc.contributionTypeTemplateAdd,
                      'field_rename' => loc.contributionTypeFieldRename,
                      'description_edit' => loc.contributionTypeDescriptionEdit,
                      'report' => loc.contributionTypeReport,
                      _ => loc.contributionTypeOther,
                    },
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    [
                      if (c.reporterName.isNotEmpty) c.reporterName,
                      if (c.createdAt case final at?)
                        submittedAt.format(at.toLocal()),
                      if (c.factId.isNotEmpty) c.factId,
                      if (c.sourceVersion > 0) 'v${c.sourceVersion}',
                    ].join(' · '),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (c.message.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(c.message, style: theme.textTheme.bodyMedium),
                  ],
                  if (c.qaReview case final review?) ...[
                    const SizedBox(height: 6),
                    Text(
                      loc.qaReviewSummary(review.facts, review.aspects),
                      style: theme.textTheme.bodyMedium,
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppButton(
                        label: loc.qaReviewViewFields,
                        size: AppButtonSize.sm,
                        variant: AppButtonVariant.ghost,
                        onPressed: () => _openQAReview(c),
                      ),
                    ),
                  ],
                  if (c.hasEntryDiff ||
                      c.hasTagDiff ||
                      c.hasFieldRename ||
                      c.hasDescriptionEdit) ...[
                    const SizedBox(height: 10),
                    _ContributionDiffBlock(
                      contribution: c,
                      audio: _audio,
                      fields: widget.fields,
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (canAccept)
                        Expanded(
                          child: AppButton(
                            label: loc.contributionsAccept,
                            size: AppButtonSize.sm,
                            isLoading: busy,
                            onPressed: rowBusy ? null : () => _accept(c),
                          ),
                        ),
                      if (canAccept) const SizedBox(width: 8),
                      if (canEditFact) ...[
                        Expanded(
                          child: AppButton(
                            label: loc.editFact,
                            size: AppButtonSize.sm,
                            onPressed: rowBusy ? null : () => _editFact(c),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      // A report fixed elsewhere: resolving credits the reporter.
                      if (c.type == 'report') ...[
                        Expanded(
                          child: AppButton(
                            label: loc.contributionsMarkFixed,
                            size: AppButtonSize.sm,
                            variant: AppButtonVariant.secondary,
                            onPressed: rowBusy
                                ? null
                                : () => _setStatus(c, 'resolved'),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: AppButton(
                          label: loc.contributionsDismiss,
                          size: AppButtonSize.sm,
                          variant: AppButtonVariant.secondary,
                          onPressed: rowBusy
                              ? null
                              : () => _setStatus(c, 'dismissed'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ContributionDiffBlock extends StatelessWidget {
  const _ContributionDiffBlock({
    required this.contribution,
    required this.audio,
    required this.fields,
  });

  final DeckContribution contribution;
  final ContributionAudioController audio;
  final List<String> fields;

  static const _emptyEntry = FactEntry(text: '');

  static FactEntry _entryAt(List<FactEntry> entries, int i) =>
      i < entries.length ? entries[i] : _emptyEntry;

  static bool _sameEntry(FactEntry a, FactEntry b) =>
      a.text.trim() == b.text.trim() &&
      a.audio.trim() == b.audio.trim() &&
      a.image.trim() == b.image.trim() &&
      a.video.trim() == b.video.trim() &&
      a.json.trim() == b.json.trim();

  String _fieldLabel(int i) {
    final name = i < fields.length ? fields[i].trim() : '';
    return name.isNotEmpty ? name : '#${i + 1}';
  }

  static String _entriesPreview(List<FactEntry> entries) {
    if (entries.isEmpty) return '—';
    final parts = entries
        .map((e) => e.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '—';
    return parts.join(' · ');
  }

  List<int> _audioIndexes(List<FactEntry> entries) {
    final out = <int>[];
    for (var i = 0; i < entries.length; i++) {
      if (entries[i].audio.trim().isNotEmpty) out.add(i);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = contribution;

    final beforeEntries = c.reportedFact?.entries ?? const <FactEntry>[];
    final afterEntries = c.proposedEntries;
    final showBeforeAfter =
        c.type == 'fact_edit' ||
        (beforeEntries.isNotEmpty && afterEntries.isNotEmpty);
    final showProposedOnly =
        c.type == 'fact_add' &&
        afterEntries.isNotEmpty &&
        beforeEntries.isEmpty;
    final showReportedOnly =
        c.type == 'report' && beforeEntries.isNotEmpty && afterEntries.isEmpty;

    final beforeAudioIndexes = _audioIndexes(beforeEntries);
    final attachedAudioIndexes = {
      for (final a in c.mediaAttachments)
        if (a.isAudio) ...a.entryIndexes,
    };
    final afterAudioIndexes = <int>{
      ..._audioIndexes(afterEntries),
      ...attachedAudioIndexes,
    }.toList()..sort();

    // An attachment on an entry means its proposed audio is new to the source.
    bool audioChanged(int i) =>
        attachedAudioIndexes.contains(i) ||
        _entryAt(beforeEntries, i).audio.trim() !=
            _entryAt(afterEntries, i).audio.trim();
    final entryCount = beforeEntries.length > afterEntries.length
        ? beforeEntries.length
        : afterEntries.length;
    final changedIndexes = [
      for (var i = 0; i < entryCount; i++)
        if (audioChanged(i) ||
            !_sameEntry(_entryAt(beforeEntries, i), _entryAt(afterEntries, i)))
          i,
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showBeforeAfter) ...[
            if (changedIndexes.isEmpty)
              Text(
                loc.contributionsNoChanges,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            for (final (n, i) in changedIndexes.indexed) ...[
              if (n > 0) const SizedBox(height: 8),
              _ChangedEntry(
                label: _fieldLabel(i),
                before: _entryAt(beforeEntries, i),
                after: _entryAt(afterEntries, i),
                beforeAudioUrl: audioChanged(i) ? c.beforeAudioUrl(i) : null,
                afterAudioUrl: audioChanged(i) ? c.afterAudioUrl(i) : null,
                audio: audio,
              ),
            ],
          ] else if (showProposedOnly) ...[
            Text(
              loc.contributionsProposed,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            wikiRubyWrappedText(
              text: _entriesPreview(afterEntries),
              baseStyle: theme.textTheme.bodySmall!,
              textAlign: TextAlign.start,
            ),
            if (afterAudioIndexes.isNotEmpty) ...[
              const SizedBox(height: 4),
              _ContributionAudioRow(
                audio: audio,
                label: loc.contributionsPlayAfter,
                urls: [for (final i in afterAudioIndexes) ?c.afterAudioUrl(i)],
              ),
            ],
          ] else if (showReportedOnly) ...[
            Text(
              loc.contributionsReported,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            wikiRubyWrappedText(
              text: _entriesPreview(beforeEntries),
              baseStyle: theme.textTheme.bodySmall!,
              textAlign: TextAlign.start,
            ),
            if (beforeAudioIndexes.isNotEmpty) ...[
              const SizedBox(height: 4),
              _ContributionAudioRow(
                audio: audio,
                label: loc.contributionsPlayBefore,
                urls: [
                  for (final i in beforeAudioIndexes) ?c.beforeAudioUrl(i),
                ],
              ),
            ],
          ],
          if (c.hasFieldRename) ...[
            if (c.hasEntryDiff) const SizedBox(height: 8),
            Text(
              loc.contributionsFields,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            // A suggestion of tags alone repeats the names: show only the tags.
            if (!listEquals(c.reportedFields, c.proposedFields))
              Text(
                '${c.reportedFields.isEmpty ? '—' : c.reportedFields.join(' · ')}'
                ' → '
                '${c.proposedFields.isEmpty ? '—' : c.proposedFields.join(' · ')}',
                style: theme.textTheme.bodySmall,
              ),
            for (final (i, tag) in c.proposedFieldTags.indexed)
              if (i < c.reportedFieldTags.length &&
                  tag != c.reportedFieldTags[i])
                Text(
                  '${i < c.proposedFields.length ? c.proposedFields[i] : ''}: '
                  '${_tagName(loc, c.reportedFieldTags[i])} → '
                  '${_tagName(loc, tag)}',
                  style: theme.textTheme.bodySmall,
                ),
          ],
          if (c.hasDescriptionEdit) ...[
            if (c.hasEntryDiff || c.hasFieldRename) const SizedBox(height: 8),
            Text(
              loc.contributionsDescription,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${loc.contributionsBefore}: '
              '${c.reportedDescription.isEmpty ? '—' : c.reportedDescription}',
              style: theme.textTheme.bodySmall,
            ),
            Text(
              '${loc.contributionsAfter}: ${c.proposedDescription}',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (c.hasTagDiff) ...[
            if (c.hasEntryDiff || c.hasFieldRename || c.hasDescriptionEdit)
              const SizedBox(height: 8),
            Text(
              loc.contributionsTags,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            if (c.reportedTags.isNotEmpty)
              Text(
                '${loc.contributionsBefore}: ${c.reportedTags.join(', ')}',
                style: theme.textTheme.bodySmall,
              ),
            if (c.addTags.isNotEmpty)
              Text(
                '+ ${c.addTags.join(', ')}',
                style: theme.textTheme.bodySmall,
              ),
            if (c.removeTags.isNotEmpty)
              Text(
                '− ${c.removeTags.join(', ')}',
                style: theme.textTheme.bodySmall,
              ),
          ],
        ],
      ),
    );
  }
}

/// One changed entry of a fact edit: its field, the text diff, and the
/// original/proposed clips when the audio itself changed.
class _ChangedEntry extends StatelessWidget {
  const _ChangedEntry({
    required this.label,
    required this.before,
    required this.after,
    required this.beforeAudioUrl,
    required this.afterAudioUrl,
    required this.audio,
  });

  final String label;
  final FactEntry before;
  final FactEntry after;
  final String? beforeAudioUrl;
  final String? afterAudioUrl;
  final ContributionAudioController audio;

  static String _orDash(String s) => s.trim().isEmpty ? '—' : s.trim();

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textChanged = before.text.trim() != after.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        wikiRubyWrappedText(
          text: textChanged
              ? '${_orDash(before.text)} → ${_orDash(after.text)}'
              : _orDash(after.text),
          baseStyle: theme.textTheme.bodySmall!.copyWith(
            fontWeight: textChanged ? FontWeight.w600 : null,
          ),
          textAlign: TextAlign.start,
        ),
        for (final changed in [
          if (before.image.trim() != after.image.trim())
            loc.contributionsImageChanged,
          if (before.video.trim() != after.video.trim())
            loc.contributionsVideoChanged,
          if (before.json.trim() != after.json.trim())
            loc.contributionsDataChanged,
        ])
          Text(
            changed,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        if (beforeAudioUrl != null || afterAudioUrl != null) ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: 12,
            children: [
              if (beforeAudioUrl case final url?)
                _ContributionAudioRow(
                  audio: audio,
                  label: loc.contributionsPlayBefore,
                  urls: [url],
                ),
              if (afterAudioUrl case final url?)
                _ContributionAudioRow(
                  audio: audio,
                  label: loc.contributionsPlayAfter,
                  urls: [url],
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ContributionAudioRow extends StatelessWidget {
  const _ContributionAudioRow({
    required this.label,
    required this.urls,
    required this.audio,
  });

  final String label;
  final List<String> urls;
  final ContributionAudioController audio;

  @override
  Widget build(BuildContext context) {
    if (urls.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 8),
        for (final url in urls)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ContributionAudioButton(url: url, controller: audio),
          ),
      ],
    );
  }
}

String _tagName(AppLocalizations loc, String tag) =>
    tag.isEmpty ? loc.fieldTagNone : fieldTagName(tag, loc.localeName);
