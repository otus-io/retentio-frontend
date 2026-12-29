import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_state.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/deck/deck_widgets/study_confetti.dart';
import 'package:retentio/screen/deck/formatters/countdown_label.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/widgets/app_button.dart';

/// Shown when no card is due: what the user can study next.
class StudyDoneScreen extends StatefulWidget {
  const StudyDoneScreen({
    super.key,
    required this.done,
    required this.name,
    required this.rate,
    required this.hasTag,
    required this.onContinue,
    required this.onReview,
    required this.onLearn,
    required this.onChooseTag,
    required this.onStudyDeck,
    required this.onFinish,
  });

  final StudyDone done;

  /// Name of the tag being studied, otherwise of the deck.
  final String name;

  /// Unseen cards the deck introduces per day: the most to learn at once.
  final int rate;
  final bool hasTag;
  final VoidCallback onContinue;

  /// Called with [StudyMode.ahead] or [StudyMode.again].
  final ValueChanged<StudyMode> onReview;

  /// Called with the number of unseen cards to learn.
  final ValueChanged<int> onLearn;
  final VoidCallback onChooseTag;

  /// Clears the tag filter.
  final VoidCallback onStudyDeck;
  final VoidCallback onFinish;

  @override
  State<StudyDoneScreen> createState() => _StudyDoneScreenState();
}

class _StudyDoneScreenState extends State<StudyDoneScreen> {
  static const _defaultCount = 10;

  Timer? _timer;
  late int _nextDueIn;
  int _count = _defaultCount;

  StudyMore get _more => widget.done.more;
  int get _maxCount => min(widget.rate, _more.unseen);

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void didUpdateWidget(StudyDoneScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.done.load != oldWidget.done.load) _startCountdown();
  }

  /// Counts ticks, so a change of the device clock does not matter.
  void _startCountdown() {
    _timer?.cancel();
    _nextDueIn = _more.nextDueIn;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _nextDueIn = max(0, _more.nextDueIn - timer.tick));
      if (_nextDueIn == 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final isCelebrated = widget.done.isCelebrated;
    // The counts are out of date once a card is due.
    final canContinue = widget.done.isCardDue || _nextDueIn == 0;
    return Stack(
      children: [
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppThemeTokens.spaceXl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppThemeTokens.spaceMd,
                children: [
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(AppThemeTokens.spaceXl),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        LucideIcons.circleCheckBig,
                        size: 64,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  Text(
                    loc.studyDoneTitle(widget.name),
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (isCelebrated)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        loc.studyDoneGoal,
                        textAlign: TextAlign.center,
                        style: textTheme.titleMedium,
                      ),
                    ),
                  if (_more.unseen == 0)
                    Text(
                      loc.studyDoneAllSeen(widget.name),
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium,
                    ),
                  if (canContinue)
                    AppButton(
                      label: loc.studyContinue,
                      size: AppButtonSize.lg,
                      fullWidth: true,
                      onPressed: widget.onContinue,
                    )
                  else
                    ..._buildChoices(loc, theme),
                ],
              ),
            ),
          ),
        ),
        if (isCelebrated && !MediaQuery.disableAnimationsOf(context))
          const Positioned.fill(child: StudyConfetti()),
      ],
    );
  }

  List<Widget> _buildChoices(AppLocalizations loc, ThemeData theme) {
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final canReview = _more.ahead > 0 || _more.seen > 0;
    // Unseen cards are worth more than another round of the same ones.
    final isLearnPrimary = _maxCount > 0 && _more.ahead == 0;
    final rest = _restOfDeck(loc);
    return [
      Text(
        loc.studyDoneNextCard(formatCountdownLabel(loc, _nextDueIn)),
        textAlign: TextAlign.center,
        style: muted,
      ),
      if (canReview)
        AppButton(
          label: _more.ahead > 0 ? loc.studyKeepReviewing : loc.studyAgain,
          variant: isLearnPrimary
              ? AppButtonVariant.secondary
              : AppButtonVariant.primary,
          size: AppButtonSize.lg,
          fullWidth: true,
          onPressed: () => widget.onReview(
            _more.ahead > 0 ? StudyMode.ahead : StudyMode.again,
          ),
        ),
      if (_maxCount > 0)
        _buildLearn(loc, theme, muted, isPrimary: isLearnPrimary),
      if (widget.hasTag)
        AppButton(
          label: loc.studyChooseTag,
          variant: AppButtonVariant.secondary,
          fullWidth: true,
          onPressed: widget.onChooseTag,
        ),
      AppButton(
        label: loc.studyFinish,
        variant: AppButtonVariant.ghost,
        fullWidth: true,
        onPressed: widget.onFinish,
      ),
      if (rest != null)
        AppButton(
          variant: AppButtonVariant.ghost,
          fullWidth: true,
          onPressed: widget.onStudyDeck,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(child: Text(rest, textAlign: TextAlign.center)),
              const Icon(LucideIcons.chevronRight, size: 18),
            ],
          ),
        ),
    ];
  }

  /// Due cards elsewhere in the deck come first, then its unseen ones once this
  /// tag has none left.
  String? _restOfDeck(AppLocalizations loc) {
    if (!widget.hasTag) return null;
    if (_more.deckDue > 0) return loc.studyRestDue(_more.deckDue);
    if (_more.unseen == 0 && _more.deckUnseen > 0) {
      return loc.studyRestUnseen(_more.deckUnseen);
    }
    return null;
  }

  Widget _buildLearn(
    AppLocalizations loc,
    ThemeData theme,
    TextStyle? muted, {
    required bool isPrimary,
  }) {
    final maxCount = _maxCount;
    final count = min(_count, maxCount);
    return Container(
      padding: const EdgeInsets.all(AppThemeTokens.spaceLg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: AppThemeTokens.borderRadiusXl,
      ),
      child: Column(
        spacing: AppThemeTokens.spaceXs,
        children: [
          if (maxCount > 1) ...[
            // The slider announces its name and value.
            ExcludeSemantics(
              child: Text(
                loc.studyLearnTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
            ExcludeSemantics(
              child: Text(
                '$count',
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            MergeSemantics(
              child: Semantics(
                label: loc.studyLearnTitle,
                child: Slider(
                  value: count.toDouble(),
                  min: 1,
                  max: maxCount.toDouble(),
                  divisions: maxCount - 1,
                  semanticFormatterCallback: (value) =>
                      loc.studyBatchProgress(value.round(), maxCount),
                  onChanged: (value) => setState(() => _count = value.round()),
                ),
              ),
            ),
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('1', style: muted),
                  Text('$maxCount', style: muted),
                ],
              ),
            ),
            Text(loc.studyLearnNote, textAlign: TextAlign.center, style: muted),
            const SizedBox(height: AppThemeTokens.spaceXs),
          ],
          AppButton(
            label: loc.studyLearnButton(count),
            variant: isPrimary
                ? AppButtonVariant.primary
                : AppButtonVariant.secondary,
            fullWidth: true,
            onPressed: () => widget.onLearn(count),
          ),
        ],
      ),
    );
  }
}
