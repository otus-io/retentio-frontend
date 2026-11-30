import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/features/offline_learning/data/offline_package_downloader.dart';
import 'package:retentio/features/offline_learning/presentation/deck_offline_status.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/deck/deck_widgets/contributions_inbox_sheet.dart';
import 'package:retentio/screen/deck/deck_widgets/import_updates_sheet.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';
import 'package:retentio/screen/decks/bloc/deck_sharing_status_cubit.dart';
import 'package:retentio/screen/decks/deck_text_styles.dart';
import 'package:retentio/screen/decks/widgets/badged_app_icon_button.dart';
import 'package:retentio/screen/decks/widgets/contribution_feedback_sheet.dart';
import 'package:retentio/screen/decks/widgets/publish_deck_sheet.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/utils/format_compact_count.dart';
import 'package:retentio/widgets/common_bottom_sheet.dart';

import '../../../routers/routers.dart';
import 'package:retentio/widgets/qa_verified_badge.dart';

class DeckListCard extends StatelessWidget {
  final Deck deck;
  final bool availableOffline;
  final OfflinePackageDownloader? downloader;

  const DeckListCard({
    super.key,
    required this.deck,
    this.availableOffline = false,
    this.downloader,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final progressPercent = deck.progress;
    final progressPercentLabel = progressPercent >= 1
        ? '${progressPercent.toStringAsFixed(0)}%'
        : progressPercent > 0
        ? '${progressPercent.toStringAsFixed(2)}%'
        : '${progressPercent.toStringAsFixed(0)}%';

    final showBadge = context.select<DeckSharingStatusCubit, bool>(
      (c) => c.state.shouldFlash(deck.id),
    );
    final showContributionBadge = context.select<DeckSharingStatusCubit, bool>(
      (c) => c.state.hasOpenContributions(deck.id),
    );
    final showFeedbackBadge = context.select<DeckSharingStatusCubit, bool>(
      (c) => c.state.hasContributionFeedback(deck.id),
    );

    return InkWell(
      onTap: () {
        context.push(
          AppRoutes.study.path,
          extra: {'deck': deck, 'deckListCubit': context.read<DeckListCubit>()},
        );
      },
      borderRadius: AppThemeTokens.borderRadiusXl,
      splashColor: scheme.primary.withValues(alpha: 0.07),
      highlightColor: scheme.primary.withValues(alpha: 0.05),
      splashFactory: InkRipple.splashFactory,
      child: Ink(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          borderRadius: AppThemeTokens.borderRadiusXl,
          color: scheme.surfaceContainerHighest,
          border: Border.all(
            color: scheme.outline.withValues(alpha: 0.18),
            width: AppThemeTokens.borderWidthHairline,
          ),
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          deck.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DeckTextStyles.deckTitle(theme),
                        ),
                      ),
                      if (deck.qaVerified) ...[
                        const SizedBox(width: 4),
                        const QaVerifiedBadge(),
                      ],
                    ],
                  ),
                ),
                DeckOfflineStatus(deckId: deck.id, downloader: downloader),
                const SizedBox(width: 4),
                // Own decks: each icon only appears when it has something to
                // act on; both actions always stay in the deck menu.
                if (!deck.isImported) ...[
                  if (showContributionBadge)
                    BadgedAppIconButton(
                      icon: LucideIcons.inbox,
                      tooltip: loc.contributionsInbox,
                      showBadge: showContributionBadge,
                      onPressed: () async {
                        await showCommonBottomSheet<void>(
                          context: context,
                          title: loc.contributionsInbox,
                          initialChildSize: 0.7,
                          minChildSize: 0.4,
                          maxChildSize: 0.95,
                          child: ContributionsInboxSheet(
                            sourceDeckId: deck.id,
                            fields: deck.fields,
                          ),
                        );
                        if (!context.mounted) return;
                        await context.read<DeckSharingStatusCubit>().refresh();
                      },
                    ),
                  // A first publish has no update to flag: menu only.
                  if (deck.isPublishedSource && showBadge)
                    BadgedAppIconButton(
                      icon: LucideIcons.share2,
                      tooltip: loc.publishDeckUpdate,
                      showBadge: showBadge,
                      onPressed: () {
                        showCommonBottomSheet<void>(
                          context: context,
                          title: loc.publishDeckUpdate,
                          child: PublishDeckSheet(
                            deck: deck,
                            onPublished: () {
                              context.read<DeckSharingStatusCubit>().clear(
                                deck.id,
                              );
                              context.read<DeckListCubit>().onRefresh();
                            },
                          ),
                        );
                      },
                    ),
                ] else ...[
                  // The importer's own box: like the author's inbox, it only
                  // appears while the author has acted on something new.
                  if (showFeedbackBadge)
                    BadgedAppIconButton(
                      icon: LucideIcons.inbox,
                      tooltip: loc.myContributions,
                      showBadge: showFeedbackBadge,
                      onPressed: () async {
                        final seen = Completer<void>();
                        await showCommonBottomSheet<void>(
                          context: context,
                          title: loc.myContributions,
                          initialChildSize: 0.6,
                          minChildSize: 0.4,
                          maxChildSize: 0.95,
                          child: ContributionFeedbackSheet(
                            sourceDeckId: deck.sourceDeckId,
                            seen: seen,
                          ),
                        );
                        // Let the box's seen mark land before re-reading.
                        await seen.future.timeout(
                          const Duration(seconds: 5),
                          onTimeout: () {},
                        );
                        if (!context.mounted) return;
                        final status = context.read<DeckSharingStatusCubit>();
                        status.clearContributionFeedback(deck.id);
                        await status.refresh();
                      },
                    ),
                  if (showBadge)
                    BadgedAppIconButton(
                      icon: LucideIcons.refreshCw,
                      tooltip: loc.deckCheckUpdates,
                      showBadge: showBadge,
                      onPressed: () {
                        showCommonBottomSheet<void>(
                          context: context,
                          title: loc.deckCheckUpdates,
                          initialChildSize: 0.75,
                          minChildSize: 0.45,
                          maxChildSize: 0.95,
                          child: ImportUpdatesSheet(
                            deckId: deck.id,
                            onSynced: () async {
                              context.read<DeckSharingStatusCubit>().clear(
                                deck.id,
                              );
                              await context.read<DeckListCubit>().onRefresh();
                              if (context.mounted) {
                                await context
                                    .read<DeckSharingStatusCubit>()
                                    .refresh();
                              }
                            },
                          ),
                        );
                      },
                    ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _StatBox(
                  value: deck.stats.totalReviews,
                  label: loc.totalReviews,
                  color: scheme.primary,
                  theme: theme,
                  scheme: scheme,
                ),
                const SizedBox(width: 8),
                _StatBox(
                  value: deck.reviewCards,
                  label: loc.dueCards,
                  color: scheme.error,
                  theme: theme,
                  scheme: scheme,
                ),
                const SizedBox(width: 8),
                _StatBox(
                  value: deck.stats.factsCount,
                  label: loc.facts,
                  color: scheme.onSurface,
                  theme: theme,
                  scheme: scheme,
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: AppThemeTokens.borderRadiusPill,
              child: LinearProgressIndicator(
                value: deck.progress / 100,
                minHeight: 6,
                backgroundColor: scheme.outline.withValues(alpha: 0.28),
                valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(loc.progress, style: DeckTextStyles.progressLabel(theme)),
                Text(
                  '${deck.learnedCards}/${deck.totalCards} ($progressPercentLabel)',
                  style: DeckTextStyles.progressValue(theme),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.value,
    required this.label,
    required this.color,
    required this.theme,
    required this.scheme,
  });

  final int value;
  final String label;
  final Color color;
  final ThemeData theme;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final isZero = value == 0;
    final isDueEmphasis = !isZero && color == scheme.error;
    final effectiveColor = isZero
        ? scheme.onSurface.withValues(alpha: 0.3)
        : color;
    final fillTint = isDueEmphasis ? scheme.error : scheme.primary;
    final boxColor = Color.alphaBlend(
      fillTint.withValues(alpha: isZero ? 0.03 : 0.05),
      scheme.surfaceContainerHighest,
    );
    final display = formatCompactCount(value);

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: boxColor,
          borderRadius: AppThemeTokens.borderRadiusSm,
        ),
        child: Column(
          children: [
            Text(
              display,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  (isDueEmphasis
                          ? theme.textTheme.titleMedium
                          : theme.textTheme.titleSmall)
                      ?.copyWith(
                        color: effectiveColor,
                        fontWeight: FontWeight.w700,
                      ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
