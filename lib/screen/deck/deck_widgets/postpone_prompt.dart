import 'package:flutter/material.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/widgets/app_button.dart';

/// Shown in place of the first card after a break: the slider picks how much
/// of the time away to skip, shown as the number of cards left due.
class PostponePrompt extends StatefulWidget {
  const PostponePrompt({
    super.key,
    required this.preview,
    required this.daysAway,
    required this.isBusy,
    required this.onDecline,
    required this.onApply,
    this.tagName,
  });

  final PostponePreview preview;
  final int daysAway;
  final bool isBusy;
  final VoidCallback onDecline;
  final ValueChanged<int> onApply;

  /// Name of the active tag filter, which the postpone ignores.
  final String? tagName;

  @override
  State<PostponePrompt> createState() => _PostponePromptState();
}

class _PostponePromptState extends State<PostponePrompt> {
  late int _steps = widget.preview.breakSteps;

  @override
  void didUpdateWidget(PostponePrompt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.preview != oldWidget.preview) {
      _steps = widget.preview.breakSteps;
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final options = widget.preview.options;
    final option = options[_steps];
    final muted = textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    const gap = SizedBox(height: AppThemeTokens.spaceMd);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppThemeTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              loc.postponeTitle(widget.daysAway),
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppThemeTokens.spaceSm),
            Text(loc.postponeBody(options.first.due)),
            const SizedBox(height: AppThemeTokens.spaceLg),
            _buildScale(loc, theme, option),
            gap,
            if (options.first.dueNew > 0)
              Text(loc.postponeSplit(option.dueReviews, option.dueNew)),
            if (option.oldestDueDays case final days?)
              Text(loc.postponeOldest(days)),
            gap,
            if (widget.tagName case final tag?)
              Text(loc.postponeWholeDeck(tag), style: muted),
            Text(loc.postponeNoUndo, style: muted),
            const SizedBox(height: AppThemeTokens.spaceLg),
            // Stacks the buttons when they do not fit side by side.
            OverflowBar(
              alignment: MainAxisAlignment.center,
              overflowAlignment: OverflowBarAlignment.center,
              spacing: AppThemeTokens.spaceMd,
              overflowSpacing: AppThemeTokens.spaceSm,
              children: [
                IntrinsicWidth(
                  child: AppButton(
                    label: loc.postponeDecline,
                    variant: AppButtonVariant.secondary,
                    onPressed: widget.isBusy ? null : widget.onDecline,
                  ),
                ),
                IntrinsicWidth(
                  child: AppButton(
                    label: loc.postponeApply,
                    isLoading: widget.isBusy,
                    onPressed: _steps == 0
                        ? null
                        : () => widget.onApply(_steps),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Fewest due cards (most time skipped) on the left, all of them on the
  /// right.
  Widget _buildScale(
    AppLocalizations loc,
    ThemeData theme,
    PostponeOption option,
  ) {
    final options = widget.preview.options;
    final maxSteps = widget.preview.maxSteps;
    final position = maxSteps - _steps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The slider announces the same number.
        ExcludeSemantics(
          child: Align(
            alignment: Alignment(2 * position / maxSteps - 1, 0),
            child: Text(
              loc.postponeDue(option.due),
              key: const Key('postpone_due'),
              style: theme.textTheme.headlineMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        Slider(
          value: position.toDouble(),
          max: maxSteps.toDouble(),
          divisions: maxSteps,
          semanticFormatterCallback: (value) =>
              loc.postponeDueSemantics(options[maxSteps - value.round()].due),
          onChanged: widget.isBusy
              ? null
              : (value) => setState(() => _steps = maxSteps - value.round()),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              loc.postponeDue(options.last.due),
              style: theme.textTheme.labelMedium,
            ),
            Text(
              loc.postponeDue(options.first.due),
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
      ],
    );
  }
}
