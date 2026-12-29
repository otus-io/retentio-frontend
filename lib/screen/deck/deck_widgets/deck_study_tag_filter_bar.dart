import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_bloc.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_event.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_state.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/widgets/app_input.dart';
import 'package:retentio/widgets/dismiss_keyboard_on_tap.dart';

/// Distinguishes an explicit sheet pick from dismiss (which returns null).
class _TagFilterPick {
  const _TagFilterPick(this.tagId);

  final String? tagId;
}

Future<_TagFilterPick?> _showTagSheet(BuildContext context, Widget sheet) {
  return showModalBottomSheet<_TagFilterPick>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: sheet,
    ),
  );
}

/// Opens the tag list and studies the tag picked. The list opens with the tags
/// known by now and follows a refresh.
Future<void> showDeckStudyTagPicker(
  BuildContext context,
  DeckStudyBloc bloc,
) async {
  final pick = await _showTagSheet(
    context,
    BlocBuilder<DeckStudyBloc, DeckStudyState>(
      bloc: bloc,
      builder: (context, state) => _DeckStudyTagFilterSheet(
        tags: state.deckTags,
        activeTagId: state.activeTagId,
      ),
    ),
  );
  if (pick == null || pick.tagId == bloc.state.activeTagId) return;
  bloc.add(DeckStudyTagFilterChanged(pick.tagId));
}

class DeckStudyTagFilterBar extends HookWidget {
  const DeckStudyTagFilterBar({
    super.key,
    required this.tags,
    required this.activeTagId,
    required this.onTagSelected,
  });

  final List<Tag> tags;
  final String? activeTagId;
  final void Function(String? tagId) onTagSelected;
  static const _allTagContextKey = '__all__';

  void _selectTag(String? tagId) {
    if (tagId == activeTagId) {
      return;
    }
    onTagSelected(tagId);
  }

  Widget _buildChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label, overflow: TextOverflow.ellipsis),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }

  Future<void> _openSheet(BuildContext context) async {
    final pick = await _showTagSheet(
      context,
      _DeckStudyTagFilterSheet(tags: tags, activeTagId: activeTagId),
    );
    if (pick == null || !context.mounted) {
      return;
    }
    _selectTag(pick.tagId);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final tagIdsSignature = tags.map((tag) => tag.id).join('|');
    final chipContexts = useRef<Map<String, BuildContext>>({});

    useEffect(() {
      final currentIds = tags.map((tag) => tag.id).toSet();
      chipContexts.value.removeWhere(
        (id, _) => id != _allTagContextKey && !currentIds.contains(id),
      );
      return null;
    }, [tagIdsSignature]);

    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) {
          return;
        }

        final chipContext = activeTagId == null
            ? chipContexts.value[_allTagContextKey]
            : chipContexts.value[activeTagId];

        if (chipContext == null || !chipContext.mounted) {
          return;
        }

        Scrollable.ensureVisible(
          chipContext,
          alignment: 0.5,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      });
      return null;
    }, [activeTagId, tagIdsSignature, viewportWidth]);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 34,
              child: LayoutBuilder(
                builder: (viewportContext, _) {
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        LayoutBuilder(
                          builder: (chipContext, _) {
                            chipContexts.value[_allTagContextKey] = chipContext;
                            return _buildChip(
                              label: loc.filterAll,
                              selected: activeTagId == null,
                              onTap: () => _selectTag(null),
                            );
                          },
                        ),
                        for (final tag in tags) ...[
                          const SizedBox(width: 8),
                          LayoutBuilder(
                            builder: (chipContext, _) {
                              chipContexts.value[tag.id] = chipContext;
                              return _buildChip(
                                label: tag.name,
                                selected: activeTagId == tag.id,
                                onTap: () => _selectTag(tag.id),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 4),
          Material(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(999),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('deck_study_tag_filter'),
              onTap: () => _openSheet(context),
              customBorder: const CircleBorder(),
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: Icon(
                  LucideIcons.chevronDown,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeckStudyTagFilterSheet extends HookWidget {
  const _DeckStudyTagFilterSheet({
    required this.tags,
    required this.activeTagId,
  });

  final List<Tag> tags;
  final String? activeTagId;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.55;
    final searchController = useTextEditingController();
    final query = useState('');
    final filtered = useMemoized(() {
      final q = query.value.trim().toLowerCase();
      if (q.isEmpty) {
        return tags;
      }
      return tags.where((tag) => tag.name.toLowerCase().contains(q)).toList();
    }, [query.value, tags]);
    final activeTileKey = useMemoized(GlobalKey.new);

    // Opens at the current tag, also when the tags arrive after the sheet.
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final tile = activeTileKey.currentContext;
        if (tile != null) Scrollable.ensureVisible(tile, alignment: 0.5);
      });
      return null;
    }, [tags.isEmpty]);

    return SafeArea(
      child: DismissKeyboardOnTap(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    loc.studyTagFilterTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: AppInput(
                  controller: searchController,
                  hint: loc.tagPickerSearchHint,
                  prefix: const Icon(LucideIcons.search, size: 18),
                  onChanged: (value) => query.value = value,
                ),
              ),
              Flexible(
                // Builds every tile, so that the current one can be scrolled to.
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _DeckStudyTagFilterTile(
                        label: loc.filterAll,
                        selected: activeTagId == null,
                        onTap: () =>
                            Navigator.of(context).pop(_TagFilterPick(null)),
                      ),
                      if (filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                          child: Text(
                            loc.noTags,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      else
                        for (final tag in filtered)
                          _DeckStudyTagFilterTile(
                            key: activeTagId == tag.id ? activeTileKey : null,
                            label: tag.name,
                            selected: activeTagId == tag.id,
                            onTap: () => Navigator.of(
                              context,
                            ).pop(_TagFilterPick(tag.id)),
                          ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeckStudyTagFilterTile extends StatelessWidget {
  const _DeckStudyTagFilterTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: Icon(
        selected ? LucideIcons.circleCheck : LucideIcons.circle,
        size: 20,
        color: selected ? scheme.primary : scheme.outline,
      ),
      title: Text(
        label,
        style: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? scheme.primary : scheme.onSurface,
        ),
      ),
      onTap: onTap,
    );
  }
}
