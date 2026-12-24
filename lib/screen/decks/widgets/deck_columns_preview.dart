import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/screen/decks/deck_text_styles.dart';
import 'package:retentio/utils/wiki_ruby_markup.dart';

const double _kTableRadius = 10;
const double _kMinColumnWidth = 104;
const String _kBlank = '- - -';

/// Table with the deck editor's column names above the deck's first facts, or
/// blank rows where it has none.
class DeckColumnsPreview extends StatelessWidget {
  const DeckColumnsPreview({
    super.key,
    required this.nameControllers,
    this.facts = const [],
  });

  static const int rowCount = 2;

  final List<TextEditingController> nameControllers;
  final List<Fact> facts;

  @override
  Widget build(BuildContext context) {
    // A table needs at least one column.
    if (nameControllers.isEmpty) return const SizedBox.shrink();
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final line = BorderSide(color: scheme.outlineVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(loc.deckEditorPreview, style: DeckTextStyles.fieldLabel(theme)),
        const SizedBox(height: 6),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_kTableRadius),
            border: Border.fromBorderSide(line),
          ),
          child: LayoutBuilder(
            // Columns share the width, and scroll sideways once they get narrow.
            builder: (context, constraints) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ListenableBuilder(
                listenable: Listenable.merge(nameControllers),
                builder: (context, _) => Table(
                  defaultColumnWidth: FixedColumnWidth(
                    math.max(
                      _kMinColumnWidth,
                      constraints.maxWidth / nameControllers.length,
                    ),
                  ),
                  border: TableBorder(
                    horizontalInside: line,
                    verticalInside: line,
                  ),
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                      ),
                      children: [
                        for (final (i, controller) in nameControllers.indexed)
                          _nameCell(
                            theme,
                            name: controller.text.trim(),
                            placeholder: loc.addFactFieldFallback(i + 1),
                          ),
                      ],
                    ),
                    for (var row = 0; row < rowCount; row++)
                      TableRow(
                        children: [
                          for (var i = 0; i < nameControllers.length; i++)
                            _entryCell(theme, row, i),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _nameCell(
    ThemeData theme, {
    required String name,
    required String placeholder,
  }) {
    final color = theme.colorScheme.onSurface;
    return _cell(
      name.isEmpty ? placeholder : name,
      theme.textTheme.labelLarge?.copyWith(
        color: name.isEmpty ? color.withValues(alpha: 0.5) : color,
      ),
    );
  }

  Widget _entryCell(ThemeData theme, int row, int column) {
    final entries = row < facts.length ? facts[row].entries : const [];
    final FactEntry? entry = column < entries.length ? entries[column] : null;
    final style = theme.textTheme.bodyMedium;
    final outline = theme.colorScheme.outline;

    // Readings such as [[漢字|かんじ]] are left out to keep one line per row.
    final text = WikiRubyMarkup.parse(entry?.text ?? '').composed.trim();
    if (text.isNotEmpty) return _cell(text, style);
    if (entry != null &&
        '${entry.audio}${entry.image}${entry.video}'.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Icon(LucideIcons.paperclip, size: 16, color: outline),
      );
    }
    return ExcludeSemantics(
      child: _cell(_kBlank, style?.copyWith(color: outline)),
    );
  }

  Widget _cell(String text, TextStyle? style) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: style,
    ),
  );
}
