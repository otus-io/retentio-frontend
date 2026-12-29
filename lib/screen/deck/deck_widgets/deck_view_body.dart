import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/deck/bloc/deck_study_context_cubit.dart';
import 'package:retentio/screen/deck/bloc/deck_study_flip_card_controller_cubit.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_study_card_stage.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_study_tag_filter_bar.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/deck_widgets/postpone_prompt.dart';
import 'package:retentio/screen/deck/deck_widgets/study_done_screen.dart';
import 'package:retentio/screen/deck/deck_widgets/study_more_header.dart';
import 'package:retentio/screen/decks/deck_text_styles.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/app_toast.dart';

const _kMessageIconSize = 84.0;
const _kMessageTitleTopSpacing = 24.0;
const _kMessageButtonTopSpacing = 16.0;

const _kStudyCardPreferredMin = 180.0;
const _kStudyCardPreferredSpacing = 100.0;
const _kStudyCardControlsReserve = 150.0;

/// Gap under the study card for a viewport of [availableHeight].
///
/// Prefers [_kStudyCardPreferredSpacing], but shrinks on short viewports so
/// card + spacing never exceed [availableHeight].
double studyCardBottomSpacing(double availableHeight) {
  if (availableHeight <= 0) return 0.0;
  final overflow =
      (_kStudyCardPreferredMin + _kStudyCardPreferredSpacing) - availableHeight;
  if (overflow <= 0) return _kStudyCardPreferredSpacing;
  return math.max(0.0, _kStudyCardPreferredSpacing - overflow);
}

/// Study card height for a viewport of [availableHeight].
///
/// Short viewports (keyboard open, small devices) can drive the preferred
/// bounds past each other or past the remaining space after
/// [studyCardBottomSpacing]; the result is always sized so card + spacing fit.
double studyCardHeight(double availableHeight) {
  final spacing = studyCardBottomSpacing(availableHeight);
  final maxCard = math.max(0.0, availableHeight - spacing);
  if (maxCard <= 0) return 0.0;

  final lower = math.min(_kStudyCardPreferredMin, maxCard);
  final controlsUpper = math.max(
    0.0,
    availableHeight - _kStudyCardControlsReserve,
  );
  final upper = math.min(maxCard, math.max(lower, controlsUpper));
  return (availableHeight * 0.62).clamp(lower, upper).toDouble();
}

String? _tagNameFor(DeckStudyState state) {
  final activeTagId = state.activeTagId;
  if (activeTagId == null) {
    return null;
  }
  for (final tag in state.deckTags) {
    if (tag.id == activeTagId) {
      return tag.name;
    }
  }
  return null;
}

class DeckViewBody extends StatelessWidget {
  const DeckViewBody({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final loc = AppLocalizations.of(context)!;
    final flipController = context
        .read<DeckStudyFlipCardControllerCubit>()
        .state;
    final deck = context.select(
      (DeckStudyContextCubit cubit) => cubit.state.deck,
    );

    return BlocListener<DeckStudyBloc, DeckStudyState>(
      listenWhen: (previous, current) =>
          previous.errorMessage != current.errorMessage &&
          current.errorMessage != null,
      listener: (context, state) {
        AppToast.error(
          context,
          ApiErrorMessages.resolve(state.errorMessage, loc),
        );
      },
      child: BlocListener<DeckStudyBloc, DeckStudyState>(
        listenWhen: (previous, current) =>
            (current.isLoading && !previous.isLoading) ||
            previous.cardDetail?.card.id != current.cardDetail?.card.id,
        listener: (context, state) {
          flipController.showFront();
        },
        child: BlocBuilder<DeckStudyBloc, DeckStudyState>(
          builder: (context, state) {
            if (state.postponePreview case final preview?) {
              final bloc = context.read<DeckStudyBloc>();
              return PostponePrompt(
                preview: preview,
                daysAway: preview.daysAway(
                  DateTime.now().millisecondsSinceEpoch ~/ 1000,
                ),
                tagName: _tagNameFor(state),
                isBusy: state.isLoading,
                onDecline: () => bloc.add(const DeckStudyPostponeDeclined()),
                onApply: (steps) => bloc.add(DeckStudyPostponeRequested(steps)),
              );
            }

            Widget buildTagFilterBar() {
              return DeckStudyTagFilterBar(
                tags: state.deckTags,
                activeTagId: state.activeTagId,
                onTagSelected: (tagId) {
                  requestDeckStudyTagFilterChanged(context, tagId);
                },
              );
            }

            final cardDetail = state.cardDetail;
            // With a card on screen (reviewing, reloading) the stage shows the
            // spinner in the card's place so the reviewed card can fly off.
            if (state.isLoading && cardDetail == null) {
              return const Center(child: CircularProgressIndicator());
            }

            final cardsStudied = state.cardsStudied;
            final liveDue = state.refreshedDueCardsCount ?? deck.stats.dueCards;
            final dueTarget = state.sessionDueTarget ?? liveDue;
            // Live cleared toward the frozen target. When new cards fall due and
            // liveDue jumps above dueTarget, liveCleared collapses to 0 — keep
            // session review count as a floor so the bar does not reset.
            final liveCleared = liveDue < dueTarget ? dueTarget - liveDue : 0;
            final reviewFloor = cardsStudied < dueTarget
                ? cardsStudied
                : dueTarget;
            final clearedDue = liveCleared > reviewFloor
                ? liveCleared
                : reviewFloor;
            final dueProgress = dueTarget <= 0
                ? 1.0
                : (clearedDue / dueTarget).clamp(0.0, 1.0);
            final dueProgressPercent = dueProgress * 100;
            final dueProgressPercentLabel = dueProgressPercent >= 1
                ? '${dueProgressPercent.toStringAsFixed(0)}%'
                : dueProgressPercent > 0
                ? '${dueProgressPercent.toStringAsFixed(2)}%'
                : '${dueProgressPercent.toStringAsFixed(0)}%';

            if (cardDetail == null) {
              final messageBody = state.done != null
                  ? _buildDone(context, state, state.done!, deck)
                  : state.needsDownload || state.localCopyOutdated
                  ? _DeckStudyMessageColumn(
                      icon: LucideIcons.wifiOff,
                      title: state.needsDownload
                          ? loc.offlineDeckNeedsDownload
                          : loc.offlineCardsOutdated,
                      theme: theme,
                      action: AppButton(
                        label: loc.retry,
                        onPressed: () => context.read<DeckStudyBloc>().add(
                          const DeckStudyStarted(),
                        ),
                      ),
                    )
                  : state.loadFailed
                  ? _DeckStudyMessageColumn(
                      icon: LucideIcons.circleAlert,
                      title: loc.studyLoadFailed,
                      theme: theme,
                      action: Column(
                        children: [
                          AppButton(
                            label: loc.retry,
                            onPressed: () => context.read<DeckStudyBloc>().add(
                              const DeckStudyStarted(),
                            ),
                          ),
                          // The tag itself can be why loading keeps failing.
                          if (state.activeTagId != null) ...[
                            const SizedBox(height: _kMessageButtonTopSpacing),
                            AppButton(
                              label: loc.clearTagFilter,
                              onPressed: () {
                                requestDeckStudyTagFilterChanged(context, null);
                              },
                            ),
                          ],
                        ],
                      ),
                    )
                  : state.activeTagId != null
                  ? _TagFilterEmptyColumn(
                      loc: loc,
                      theme: theme,
                      tagName: _tagNameFor(state),
                      onClearFilter: () {
                        requestDeckStudyTagFilterChanged(context, null);
                      },
                    )
                  // Reviewing everything due shows the done screen instead.
                  // Reaching this means nothing is servable at all.
                  : _DeckStudyMessageColumn(
                      icon: LucideIcons.circleQuestionMark,
                      title: loc.noCardsInThisDeck,
                      theme: theme,
                    );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state.deckTags.isNotEmpty) buildTagFilterBar(),
                  Expanded(child: messageBody),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state.deckTags.isNotEmpty) buildTagFilterBar(),
                if (state.mode != StudyMode.due)
                  StudyMoreHeader(
                    state: state,
                    onStop: () => requestDeckStudyDue(context),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: AppThemeTokens.borderRadiusPill,
                          child: LinearProgressIndicator(
                            value: dueProgress,
                            minHeight: 6,
                            backgroundColor: scheme.outline.withValues(
                              alpha: 0.28,
                            ),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              scheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              loc.todaysDue,
                              style: DeckTextStyles.progressLabel(theme),
                            ),
                            Text(
                              '$clearedDue/$dueTarget ($dueProgressPercentLabel)',
                              style: DeckTextStyles.progressValue(theme),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final availableHeight = constraints.maxHeight;
                      return DeckStudyCardStage(
                        cardHeight: studyCardHeight(availableHeight),
                        bottomSpacing: studyCardBottomSpacing(availableHeight),
                        flipController: flipController,
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildDone(
    BuildContext context,
    DeckStudyState state,
    StudyDone done,
    Deck deck,
  ) {
    final bloc = context.read<DeckStudyBloc>();
    return StudyDoneScreen(
      done: done,
      name: _tagNameFor(state) ?? deck.name,
      rate: deck.rate,
      hasTag: state.activeTagId != null,
      onContinue: () => requestDeckStudyDue(context),
      onReview: (mode) => bloc.add(DeckStudyMoreRequested(mode)),
      onLearn: (count) =>
          bloc.add(DeckStudyMoreRequested(StudyMode.unseen, batchSize: count)),
      onChooseTag: () {
        bloc.add(const DeckStudyTagsRequested());
        showDeckStudyTagPicker(context, bloc);
      },
      onStudyDeck: () => requestDeckStudyTagFilterChanged(context, null),
      onFinish: () => Navigator.of(context).maybePop(),
    );
  }
}

class _TagFilterEmptyColumn extends StatelessWidget {
  const _TagFilterEmptyColumn({
    required this.loc,
    required this.theme,
    required this.tagName,
    required this.onClearFilter,
  });

  final AppLocalizations loc;
  final ThemeData theme;
  final String? tagName;
  final VoidCallback onClearFilter;

  @override
  Widget build(BuildContext context) {
    final title = tagName == null
        ? loc.noCardsForTagFilter
        : loc.noCardsForTagFilterNamed(tagName!);

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.tags,
            size: _kMessageIconSize,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: _kMessageTitleTopSpacing),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: _kMessageButtonTopSpacing),
          AppButton(
            label: loc.clearTagFilter,
            onPressed: onClearFilter,
            variant: AppButtonVariant.primary,
          ),
        ],
      ),
    );
  }
}

class _DeckStudyMessageColumn extends StatelessWidget {
  const _DeckStudyMessageColumn({
    required this.icon,
    required this.title,
    required this.theme,
    this.action,
  });

  final IconData icon;
  final String title;
  final ThemeData theme;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: _kMessageIconSize,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: _kMessageTitleTopSpacing),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            if (action case final action?) ...[
              const SizedBox(height: _kMessageButtonTopSpacing),
              action,
            ],
          ],
        ),
      ),
    );
  }
}
