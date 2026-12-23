import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/features/tags/widgets/tag_chip.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/tag.dart';

/// The tags of a deck or card, each removable, followed by a button to add more.
class TagEditRow extends StatelessWidget {
  const TagEditRow({
    super.key,
    required this.selectedTags,
    required this.onRemove,
    required this.onPickTags,
  });

  final List<Tag> selectedTags;
  final void Function(String tagId) onRemove;
  final VoidCallback onPickTags;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return Row(
      children: [
        Flexible(
          child: TagChipRow(tags: selectedTags, onRemove: onRemove),
        ),
        TextButton.icon(
          onPressed: onPickTags,
          icon: const Icon(LucideIcons.plus, size: 14),
          label: Text(loc.tagLabel),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            visualDensity: VisualDensity.compact,
          ),
        ),
      ],
    );
  }
}
