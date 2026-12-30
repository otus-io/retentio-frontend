import 'package:flutter/material.dart';
import 'package:retentio/features/deck_study/domain/entities/study_more.dart';
import 'package:retentio/features/deck_study/presentation/bloc/deck_study_state.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/decks/deck_text_styles.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/widgets/app_button.dart';

/// Replaces the due progress above the card while studying more. Only learning
/// unseen cards has a number to reach.
class StudyMoreHeader extends StatelessWidget {
  const StudyMoreHeader({super.key, required this.state, required this.onStop});

  final DeckStudyState state;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final DeckStudyState(:mode, :batchSize, :batchReviewed) = state;
    final isLearning = mode == StudyMode.unseen;
    final isAgain = mode == StudyMode.again;
    final hasSeenAll = batchSize > 0 && batchReviewed >= batchSize;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
      child: Column(
        children: [
          if (isLearning)
            ClipRRect(
              borderRadius: AppThemeTokens.borderRadiusPill,
              child: LinearProgressIndicator(
                value: batchReviewed / batchSize,
                minHeight: 6,
                backgroundColor: theme.colorScheme.outline.withValues(
                  alpha: 0.28,
                ),
                valueColor: AlwaysStoppedAnimation<Color>(
                  AppThemeTokens.verified(theme.brightness),
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Text(switch (mode) {
                  StudyMode.unseen => loc.studyLearnTitle,
                  StudyMode.again when hasSeenAll => loc.studyAgainAllReviewed(
                    batchSize,
                  ),
                  StudyMode.again => loc.studyAgain,
                  _ => loc.studyKeepReviewing,
                }, style: DeckTextStyles.progressLabel(theme)),
              ),
              if (isLearning)
                Text(
                  loc.studyBatchProgress(batchReviewed, batchSize),
                  style: DeckTextStyles.progressValue(theme),
                ),
              if (isAgain && !hasSeenAll)
                Flexible(
                  child: Text(
                    loc.studyAgainProgress(batchReviewed, batchSize),
                    textAlign: TextAlign.end,
                    style: DeckTextStyles.progressValue(theme),
                  ),
                ),
              AppButton(
                label: loc.studyStop,
                size: AppButtonSize.sm,
                variant: AppButtonVariant.ghost,
                onPressed: onStop,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
