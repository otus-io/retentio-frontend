import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/decks/widgets/field_tag_languages.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/app_input.dart';
import 'package:retentio/widgets/common_bottom_sheet.dart';

/// What the server accepts for a column tag.
final RegExp _fieldTagPattern = RegExp(r'^[a-z0-9]([a-z0-9-]{0,30}[a-z0-9])?$');

/// A column's match tag, shown beside its name and changed from a short list.
class FieldTagChip extends StatelessWidget {
  const FieldTagChip({
    super.key,
    required this.controller,
    this.enabled = true,
  });

  final bool enabled;

  /// Holds the tag; empty when the column has none.
  final TextEditingController controller;

  Future<void> _pick(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final picked = await showCommonBottomSheet<String>(
      context: context,
      title: AppLocalizations.of(context)!.deckFieldTagLabel,
      liftWithKeyboard: true,
      child: _FieldTagPicker(current: controller.text),
    );
    if (picked != null) controller.text = picked;
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => AppButton(
        label: value.text.isEmpty ? loc.fieldTagAdd : value.text,
        size: AppButtonSize.sm,
        variant: value.text.isEmpty
            ? AppButtonVariant.ghost
            : AppButtonVariant.secondary,
        onPressed: enabled ? () => _pick(context) : null,
      ),
    );
  }
}

class _FieldTagPicker extends StatefulWidget {
  const _FieldTagPicker({required this.current});

  final String current;

  @override
  State<_FieldTagPicker> createState() => _FieldTagPickerState();
}

class _FieldTagPickerState extends State<_FieldTagPicker> {
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Widget _option(String tag, String label) => ListTile(
    dense: true,
    title: Text(label),
    trailing: widget.current == tag
        ? const Icon(LucideIcons.check, size: 18)
        : null,
    onTap: () => Navigator.of(context).pop(tag),
  );

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final locale = loc.localeName;
    final current = widget.current;
    final query = _query.text.trim().toLowerCase();
    final shown = query.isEmpty
        ? kFieldTagLanguages.take(kTopFieldTagCount).toList()
        : kFieldTagLanguages.where((l) => l.matches(query)).toList();
    // A tag beyond the first few stays visible and selected.
    final extra = query.isEmpty && !shown.any((l) => l.tag == current)
        ? current
        : '';
    final valid = _fieldTagPattern.hasMatch(query);
    // Anything the list does not hold can still be typed.
    // A language's own name is not a tag: its listed row already covers it.
    final custom = valid && !kFieldTagLanguages.any((l) => l.isNamed(query));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(loc.fieldTagHelp, style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        AppInput(controller: _query, label: loc.fieldTagSearch, maxLength: 32),
        ConstrainedBox(
          constraints: BoxConstraints(
            // Of the height left above the keyboard.
            maxHeight:
                (MediaQuery.sizeOf(context).height -
                    MediaQuery.viewInsetsOf(context).bottom) *
                0.4,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              if (query.isEmpty) _option('', loc.fieldTagNone),
              if (extra.isNotEmpty)
                _option(
                  extra,
                  kFieldTagLanguages
                          .where((l) => l.tag == extra)
                          .map((l) => l.label(locale))
                          .firstOrNull ??
                      extra,
                ),
              for (final l in shown) _option(l.tag, l.label(locale)),
              if (custom) _option(query, loc.fieldTagUse(query)),
              if (shown.isEmpty && !valid)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    loc.fieldTagInvalid,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
