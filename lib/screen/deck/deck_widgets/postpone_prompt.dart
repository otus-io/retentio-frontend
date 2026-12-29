import 'dart:math';

import 'package:flutter/material.dart';
import 'package:retentio/features/deck_study/domain/entities/postpone_preview.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/widgets/app_button.dart';

/// Shown in place of the first card after a break or with a large backlog: the
/// slider picks how many cards stay due today, which sets how much time is
/// skipped.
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

  /// Null when the user was not away.
  final int? daysAway;
  final bool isBusy;

  /// Called when every card stays due.
  final VoidCallback onDecline;
  final ValueChanged<int> onApply;

  /// Name of the active tag filter, which the postpone ignores.
  final String? tagName;

  @override
  State<PostponePrompt> createState() => _PostponePromptState();
}

class _PostponePromptState extends State<PostponePrompt> {
  late List<int> _stops;
  late int _position;

  int get _steps => _stops[_position];

  @override
  void initState() {
    super.initState();
    _reset();
  }

  /// Starts at the whole break, or at the nearest stop that moves any card.
  /// Without a break it starts at the fewest cards.
  void _reset() {
    final PostponePreview(:options, :breakSteps, :stops) = widget.preview;
    final due = options[breakSteps].due;
    _stops = stops;
    _position = widget.daysAway == null
        ? 0
        : min(
            stops.indexWhere((steps) => options[steps].due == due),
            stops.length - 2,
          );
  }

  @override
  void didUpdateWidget(PostponePrompt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.preview != oldWidget.preview) _reset();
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
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppThemeTokens.spaceXl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        switch (widget.daysAway) {
                          final days? => loc.postponeSummary(
                            days,
                            options.first.due,
                          ),
                          null => loc.postponeBacklog(options.first.due),
                        },
                        textAlign: TextAlign.center,
                        style: textTheme.titleLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppThemeTokens.spaceSm),
                      Text(
                        loc.postponeHeading,
                        textAlign: TextAlign.center,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppThemeTokens.spaceXl),
                      _buildPicker(loc, theme, option),
                      const SizedBox(height: AppThemeTokens.spaceLg),
                      Text(
                        loc.postponeEncouragement,
                        textAlign: TextAlign.center,
                        style: textTheme.titleMedium,
                      ),
                      if (widget.tagName case final tag?) ...[
                        const SizedBox(height: AppThemeTokens.spaceXs),
                        Text(
                          loc.postponeWholeDeck(tag),
                          textAlign: TextAlign.center,
                          style: muted,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppThemeTokens.spaceXl,
                  AppThemeTokens.spaceSm,
                  AppThemeTokens.spaceXl,
                  AppThemeTokens.spaceMd,
                ),
                child: AppButton(
                  size: AppButtonSize.lg,
                  fullWidth: true,
                  isLoading: widget.isBusy,
                  onPressed: () =>
                      _steps == 0 ? widget.onDecline() : widget.onApply(_steps),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(loc.postponeApply(option.due)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Fewest cards (most time skipped) on the left, all of them on the right.
  /// Every position leaves a different number of cards.
  Widget _buildPicker(
    AppLocalizations loc,
    ThemeData theme,
    PostponeOption option,
  ) {
    final options = widget.preview.options;
    final last = _stops.length - 1;
    // Only the number is large; a unit like "张" would outweigh it.
    final due = loc.postponeDue(option.due);
    final number = '${option.due}';
    final numberStart = due.indexOf(number);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Container(
      padding: const EdgeInsets.all(AppThemeTokens.spaceLg),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: AppThemeTokens.borderRadiusXl,
      ),
      child: Column(
        children: [
          // The slider announces the same number.
          ExcludeSemantics(
            child: Text.rich(
              TextSpan(
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.primary,
                ),
                children: [
                  TextSpan(text: due.substring(0, numberStart)),
                  TextSpan(
                    text: number,
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextSpan(text: due.substring(numberStart + number.length)),
                ],
              ),
              key: const Key('postpone_due'),
              textAlign: TextAlign.center,
            ),
          ),
          if (options.first.dueNew > 0)
            Text(
              loc.postponeSplit(option.dueReviews, option.dueNew),
              textAlign: TextAlign.center,
              style: muted,
            ),
          const SizedBox(height: AppThemeTokens.spaceSm),
          Slider(
            value: _position.toDouble(),
            max: last.toDouble(),
            divisions: last,
            semanticFormatterCallback: (value) =>
                loc.postponeDue(options[_stops[value.round()]].due),
            onChanged: widget.isBusy
                ? null
                : (value) => setState(() => _position = value.round()),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${options.last.due}', style: muted),
              Text('${options.first.due}', style: muted),
            ],
          ),
        ],
      ),
    );
  }
}
