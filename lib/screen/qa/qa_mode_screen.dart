import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/features/tags/tag_manager_cubit.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/models/fact_quality.dart';
import 'package:retentio/screen/deck/bloc/deck_audio_autoplay_cubit.dart';
import 'package:retentio/screen/deck/card_widgets/card_audio_autoplay.dart';
import 'package:retentio/screen/deck/fact_add_composer/fact_edit_logic.dart';
import 'package:retentio/screen/deck/fact_widgets/fact_content.dart';
import 'package:retentio/screen/deck/fact_widgets/fact_edit.dart';
import 'package:retentio/screen/qa/qa_mode_cubit.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/app_icon_button.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:retentio/widgets/common_bottom_sheet.dart';

const _kQaPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
const _kQaMessagePadding = EdgeInsets.all(24);

/// Playable URL for a fact entry audio id (or absolute/relative URL).
///
/// Snapshot / published media: use [mediaVersions] pin → `/api/media/{id}?v=…`.
/// Overlay / working-copy media (e.g. QA just uploaded): omit `v` — a deck
/// [sourceVersion] fallback 404s because fresh uploads have no published blob.
String? qaAudioUrl({
  required String audioId,
  Map<String, int> mediaVersions = const {},
}) {
  final id = audioId.trim();
  if (id.isEmpty) return null;
  if (id.startsWith('http://') ||
      id.startsWith('https://') ||
      id.startsWith('/')) {
    return id;
  }
  final pinned = mediaVersions[id];
  if (pinned != null && pinned > 0) {
    return '/api/media/$id?v=$pinned';
  }
  return '/api/media/$id';
}

/// Human QA walk over a deck: sign off columns, edit the bad ones. Authors
/// walk their own deck; importers walk their copy and can send the sign-offs to
/// the author.
class QaModeScreen extends StatelessWidget {
  const QaModeScreen({super.key, required this.deck, this.onSignedOff});

  final Deck deck;

  /// Called after each successful sign-off, so the opener can share the
  /// reviewer's work with the author once QA mode closes.
  final VoidCallback? onSignedOff;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<QaModeCubit>(
          create: (_) => QaModeCubit(
            deckId: deck.id,
            deckFieldCount: deck.fields.isNotEmpty ? deck.fields.length : 1,
            onSignedOff: onSignedOff,
            signer: deck.owner.username,
          ),
        ),
        // The columns ticked for study also play on the walk.
        BlocProvider(
          create: (_) => DeckAudioAutoplayCubit(deck.id),
          lazy: false,
        ),
      ],
      child: _QaModeView(deck: deck),
    );
  }
}

class _QaModeView extends StatelessWidget {
  const _QaModeView({required this.deck});

  final Deck deck;

  String _fieldLabel(BuildContext context, int index) {
    final loc = AppLocalizations.of(context)!;
    if (index >= 0 && index < deck.fields.length) {
      final name = deck.fields[index].trim();
      if (name.isNotEmpty) return name;
    }
    return loc.addFactFieldFallback(index + 1);
  }

  String _label(BuildContext context, QaModeState state, int index) {
    return factEditInitialFieldName(
          index: index,
          deckFields: deck.fields,
          factFields: state.fact?.fields ?? const [],
        ) ??
        _fieldLabel(context, index);
  }

  Future<void> _next(BuildContext context) async {
    final loc = AppLocalizations.of(context)!;
    final cubit = context.read<QaModeCubit>();
    final error = await cubit.next();
    if (!context.mounted || error == null) return;
    AppToast.error(context, ApiErrorMessages.resolve(error, loc));
  }

  Future<void> _edit(BuildContext context, int entryIndex) async {
    final loc = AppLocalizations.of(context)!;
    final cubit = context.read<QaModeCubit>();
    final factId = cubit.state.factId;
    if (factId == null) return;
    await showCommonBottomSheet<void>(
      context: context,
      fullScreen: true,
      title: loc.editFact,
      child: BlocProvider<TagManagerCubit>(
        create: (_) =>
            TagManagerCubit(usedOn: 'fact', deckId: deck.id)..loadTags(),
        child: FactEdit(
          deck: deck,
          factId: factId,
          contributionMessage: kQaEditMessage,
          contributionEntryIndex: entryIndex,
          onSaved: () async {
            await cubit.submitEdit(entryIndex: entryIndex);
          },
        ),
      ),
    );
  }

  /// On an import only the importer's own facts are really deleted; snapshot
  /// facts are hidden from this copy and the author's deck is unchanged.
  bool _hides(QaModeState state) =>
      deck.isImported && !(state.fact?.local ?? false);

  Future<void> _delete(BuildContext context) async {
    final loc = AppLocalizations.of(context)!;
    final cubit = context.read<QaModeCubit>();
    final hides = _hides(cubit.state);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          hides ? loc.qaModeHideFactTitle : loc.qaModeDeleteFactTitle,
        ),
        content: Text(
          hides ? loc.qaModeHideFactConfirm : loc.qaModeDeleteFactConfirm,
        ),
        actions: [
          AppButton(
            label: loc.cancel,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            variant: AppButtonVariant.ghost,
          ),
          AppButton(
            label: hides ? loc.qaModeHideFact : loc.qaModeDeleteFact,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            variant: AppButtonVariant.danger,
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final error = await cubit.deleteCurrent();
    if (!context.mounted) return;
    if (error != null) {
      AppToast.error(context, ApiErrorMessages.resolve(error, loc));
      return;
    }
    AppToast.success(
      context,
      hides ? loc.qaModeFactHidden : loc.qaModeFactDeleted,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Stay open while a sign-off saves, so the close-time share sees it.
    return BlocBuilder<QaModeCubit, QaModeState>(
      buildWhen: (prev, next) => prev.busy != next.busy,
      builder: (context, state) =>
          PopScope(canPop: !state.busy, child: _scaffold(context)),
    );
  }

  Widget _scaffold(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(loc.qaMode),
        actions: [
          BlocBuilder<QaModeCubit, QaModeState>(
            buildWhen: (prev, next) =>
                prev.pickingColumns != next.pickingColumns ||
                prev.walkComplete != next.walkComplete ||
                prev.fact != next.fact ||
                prev.busy != next.busy,
            builder: (context, state) {
              if (state.pickingColumns ||
                  state.walkComplete ||
                  state.fact == null) {
                return const SizedBox.shrink();
              }
              return AppIconButton(
                icon: LucideIcons.trash2,
                tooltip: _hides(state)
                    ? loc.qaModeHideFact
                    : loc.qaModeDeleteFact,
                variant: AppIconButtonVariant.danger,
                onPressed: state.busy ? null : () => _delete(context),
              );
            },
          ),
          BlocBuilder<QaModeCubit, QaModeState>(
            buildWhen: (prev, next) =>
                prev.pickingColumns != next.pickingColumns ||
                prev.walkComplete != next.walkComplete ||
                prev.activeColumnIndexes != next.activeColumnIndexes,
            builder: (context, state) {
              if (state.pickingColumns || state.walkComplete) {
                return const SizedBox.shrink();
              }
              return AppIconButton(
                icon: LucideIcons.columns3,
                tooltip: loc.qaModeChooseColumns,
                variant: AppIconButtonVariant.subtle,
                onPressed: () =>
                    context.read<QaModeCubit>().reopenColumnPicker(),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: BlocBuilder<QaModeCubit, QaModeState>(
          builder: (context, state) {
            if (state.pickingColumns) {
              return _QaColumnPicker(
                deck: deck,
                fieldLabel: (index) => _fieldLabel(context, index),
              );
            }
            if (state.walkComplete) {
              return _QaWalkComplete(
                onBack: () => Navigator.of(context).maybePop(),
              );
            }
            if (state.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state.factIdsLoadFailed) {
              return _QaMessage(text: loc.qaModeFactsLoadFailed);
            }
            if (state.factIds.isEmpty) {
              return _QaMessage(text: loc.qaModeEmpty);
            }
            if (state.factLoadFailed) {
              return _QaMessage(text: loc.qaModeFactLoadFailed);
            }
            return Column(
              children: [
                _QaHeader(
                  state: state,
                  deck: deck,
                  fieldLabel: (index) => _fieldLabel(context, index),
                ),
                Expanded(
                  // New players for each fact, so the last one's audio stops.
                  child: _QaColumnList(
                    key: ValueKey(state.factId),
                    state: state,
                    fields: deck.fields,
                    rowBuilder: (i, items) => _QaColumnRow(
                      entry: state.entries[i],
                      label: _label(context, state, i),
                      items: items,
                      checked: state.checkedIndexes.contains(i),
                      scoreable: qaScoreableAspects(
                        state.entries[i],
                      ).isNotEmpty,
                      onToggle: () =>
                          context.read<QaModeCubit>().toggleColumn(i),
                      onEdit: () => _edit(context, i),
                    ),
                  ),
                ),
                _QaFooter(state: state, onNext: () => _next(context)),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Shown after the last fact in the selected columns is signed off.
class _QaWalkComplete extends StatelessWidget {
  const _QaWalkComplete({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Padding(
      padding: _kQaMessagePadding,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              LucideIcons.circleCheck,
              size: 96,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 24),
            Text(
              loc.qaModeWalkComplete,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 32),
            AppButton(
              label: loc.backToDeck,
              fullWidth: true,
              leading: const Icon(LucideIcons.arrowLeft),
              onPressed: onBack,
            ),
          ],
        ),
      ),
    );
  }
}

class _QaColumnPicker extends StatefulWidget {
  const _QaColumnPicker({required this.deck, required this.fieldLabel});

  final Deck deck;
  final String Function(int index) fieldLabel;

  @override
  State<_QaColumnPicker> createState() => _QaColumnPickerState();
}

class _QaColumnPickerState extends State<_QaColumnPicker> {
  Set<int> _selected = const {};
  bool _loading = true;
  bool _starting = false;

  int get _columnCount =>
      widget.deck.fields.isNotEmpty ? widget.deck.fields.length : 1;

  @override
  void initState() {
    super.initState();
    _loadPickerData();
  }

  Future<void> _loadPickerData() async {
    final cubit = context.read<QaModeCubit>();
    final fromWalk = cubit.state.activeColumnIndexes;
    final selection = fromWalk.isNotEmpty
        ? fromWalk
        : await cubit.initialColumnSelection();
    await cubit.refreshStats();
    if (!mounted) return;
    setState(() {
      _selected = Set<int>.of(selection);
      _loading = false;
    });
  }

  void _toggle(int index) {
    setState(() {
      final next = Set<int>.of(_selected);
      if (!next.remove(index)) {
        next.add(index);
      }
      _selected = next;
    });
  }

  Future<void> _start() async {
    if (_starting) return;
    if (_selected.isEmpty) return;
    final columns = Set<int>.of(_selected);
    setState(() => _starting = true);
    await context.read<QaModeCubit>().startWalk(columns);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    return Padding(
      padding: _kQaPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(loc.qaModeChooseColumns, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            loc.qaModeChooseColumnsHint,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: BlocBuilder<QaModeCubit, QaModeState>(
              buildWhen: (prev, next) => prev.stats != next.stats,
              builder: (context, state) {
                return ListView(
                  children: [
                    for (var i = 0; i < _columnCount; i++)
                      CheckboxListTile(
                        value: _selected.contains(i),
                        onChanged: _starting ? null : (_) => _toggle(i),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        title: Text(widget.fieldLabel(i)),
                        secondary: Text(
                          loc.qaModeColumnPercent(
                            state.stats?.columnAt(i)?.completionPercent ?? 0,
                          ),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          AppButton(
            label: loc.qaModeStartWalk,
            fullWidth: true,
            leading: const Icon(LucideIcons.play),
            onPressed: _selected.isEmpty || _starting ? null : _start,
          ),
          if (widget.deck.isImported) ...[
            const SizedBox(height: 8),
            Text(
              loc.qaReviewSharedNotice,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QaMessage extends StatelessWidget {
  const _QaMessage({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _kQaMessagePadding,
      child: Center(child: Text(text, textAlign: TextAlign.center)),
    );
  }
}

class _QaHeader extends StatelessWidget {
  const _QaHeader({
    required this.state,
    required this.deck,
    required this.fieldLabel,
  });

  final QaModeState state;
  final Deck deck;
  final String Function(int index) fieldLabel;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final stats = state.stats;
    final activeColumns = state.activeColumnIndexes.toList()..sort();
    return Padding(
      padding: _kQaPadding,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              loc.qaModeProgress(state.verifiedFactCount, state.totalFactCount),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            for (final index in activeColumns)
              Text(
                loc.qaModeColumnComplete(
                  fieldLabel(index),
                  stats?.columnAt(index)?.completionPercent ?? 0,
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            // Edits on imports become contributions; authors edit in place.
            if (deck.isImported)
              Text(
                loc.qaModeEdited(state.editedCount),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The walked columns of one fact. Audio of the columns ticked for autoplay
/// plays one after another.
class _QaColumnList extends StatefulWidget {
  const _QaColumnList({
    super.key,
    required this.state,
    required this.fields,
    required this.rowBuilder,
  });

  final QaModeState state;
  final List<String> fields;
  final Widget Function(int index, List<Item> items) rowBuilder;

  @override
  State<_QaColumnList> createState() => _QaColumnListState();
}

class _QaColumnListState extends State<_QaColumnList> {
  /// Kept between builds: the queue tells clips apart by identity.
  late Map<int, List<Item>> _items = _buildItems();

  @override
  void didUpdateWidget(_QaColumnList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.state;
    final state = widget.state;
    if (!identical(old.fact, state.fact) ||
        !mapEquals(old.mediaVersions, state.mediaVersions) ||
        !setEquals(old.activeColumnIndexes, state.activeColumnIndexes)) {
      _items = _buildItems();
    }
  }

  Map<int, List<Item>> _buildItems() {
    final state = widget.state;
    return {
      for (var i = 0; i < state.entries.length; i++)
        if (state.activeColumnIndexes.contains(i))
          i: [
            if (state.entries[i].text.trim().isNotEmpty)
              Item(type: 'text', value: state.entries[i].text),
            if (qaAudioUrl(
                  audioId: state.entries[i].audio,
                  mediaVersions: state.mediaVersions,
                )
                case final url?)
              Item(type: 'audio', value: url),
          ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final ticked = context.watch<DeckAudioAutoplayCubit>().state;
    return CardAudioAutoplayGate(
      allow: true,
      child: CardAudioAutoplayQueue(
        items: [
          for (final MapEntry(key: i, value: items) in _items.entries)
            if (i < widget.fields.length && ticked.contains(widget.fields[i]))
              ...items.where((item) => item.type == 'audio'),
        ],
        // Not a lazy list: a clip below the fold must still get its turn.
        child: SingleChildScrollView(
          padding: _kQaPadding,
          child: Column(
            children: [
              for (final e in _items.entries) widget.rowBuilder(e.key, e.value),
            ],
          ),
        ),
      ),
    );
  }
}

class _QaColumnRow extends StatelessWidget {
  const _QaColumnRow({
    required this.entry,
    required this.label,
    required this.items,
    required this.checked,
    required this.scoreable,
    required this.onToggle,
    required this.onEdit,
  });

  final FactEntry entry;
  final String label;
  final List<Item> items;
  final bool checked;
  final bool scoreable;
  final VoidCallback onToggle;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return CheckboxListTile(
      value: checked,
      onChanged: scoreable ? (_) => onToggle() : null,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: theme.textTheme.labelLarge),
      subtitle: items.isEmpty
          ? Text(
              loc.qaModeColumnEmpty,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          : FactContent(
              items: items,
              color: theme.colorScheme.onSurface,
              inline: true,
            ),
      secondary: AppIconButton(
        icon: LucideIcons.pencil,
        onPressed: onEdit,
        variant: AppIconButtonVariant.subtle,
        tooltip: loc.editFact,
      ),
    );
  }
}

class _QaFooter extends StatelessWidget {
  const _QaFooter({required this.state, required this.onNext});

  final QaModeState state;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final cubit = context.read<QaModeCubit>();
    final ready = state.canAdvance;
    return Padding(
      padding: _kQaPadding,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: loc.qaModePrevious,
                  size: AppButtonSize.sm,
                  variant: !ready && state.hasPrev
                      ? AppButtonVariant.primary
                      : AppButtonVariant.secondary,
                  // Disabled when Next would sign off or withdraw changed checks.
                  onPressed:
                      state.hasPrev &&
                          (!ready || !state.checksChanged) &&
                          !state.busy
                      ? cubit.prev
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              // Moves on without signing; the fact returns in a later walk.
              Expanded(
                child: AppButton(
                  label: loc.qaModeSkip,
                  size: AppButtonSize.sm,
                  variant: AppButtonVariant.secondary,
                  onPressed: state.hasNext && !state.busy ? cubit.skip : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Signs off the ticked columns and moves to the next fact.
          AppButton(
            label: loc.qaModeVerify,
            fullWidth: true,
            isLoading: state.busy,
            leading: const Icon(LucideIcons.badgeCheck),
            onPressed: ready && !state.busy ? onNext : null,
            variant: ready
                ? AppButtonVariant.primary
                : AppButtonVariant.secondary,
          ),
        ],
      ),
    );
  }
}
