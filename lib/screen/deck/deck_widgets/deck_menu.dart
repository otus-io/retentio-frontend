import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pull_down_button/pull_down_button.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/core/error/raw_api_error_message.dart';
import 'package:retentio/features/statistics/presentation/statistics_screen.dart';
import 'package:retentio/features/tags/tag_manager_cubit.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/deck/bloc/deck_audio_autoplay_cubit.dart';
import 'package:retentio/screen/deck/bloc/deck_study_context_cubit.dart';
import 'package:retentio/screen/decks/bloc/deck_create_cubit.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/fact_widgets/fact_add.dart';
import 'package:retentio/screen/qa/qa_mode_screen.dart';
import 'package:retentio/screen/qa/qa_share_with_author.dart';
import 'package:retentio/screen/decks/widgets/deck_create.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/utils/deck_share_link.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/app_icon_button.dart';
import 'package:retentio/screen/decks/widgets/publish_deck_sheet.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:retentio/widgets/common_bottom_sheet.dart';

import 'card_list_sheets.dart';
import 'deck_audio_sheet.dart';
import 'deck_font_sheet.dart';
import 'import_updates_sheet.dart';
import 'deck_inbox_sheet.dart';
import 'pending_contributions_outbox_sheet.dart';

class DeckMenu extends StatelessWidget {
  static const _kMenuWidth = 200.0;
  static const _kMenuRadius = 12.0;
  static const _kMenuShadowAlpha = 0.12;
  static const _kMenuActionWeight = FontWeight.w500;

  const DeckMenu({super.key, required this.deck});

  final Deck deck;

  Future<void> _showSheetAfterMenuDismissed(
    BuildContext context, {
    required VoidCallback showSheet,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (!context.mounted) {
      return;
    }
    showSheet();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return PullDownButton(
      routeTheme: PullDownMenuRouteTheme(
        width: _kMenuWidth,
        backgroundColor: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(_kMenuRadius),
        shadow: BoxShadow(
          color: theme.colorScheme.onSurface.withValues(
            alpha: _kMenuShadowAlpha,
          ),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ),
      itemBuilder: (context) {
        final scheme = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;
        TextStyle menuItemStyle(Color color) =>
            textTheme.bodyMedium?.copyWith(
              fontWeight: _kMenuActionWeight,
              color: color,
            ) ??
            TextStyle(fontWeight: _kMenuActionWeight, color: color);

        final autoplay = context.read<DeckAudioAutoplayCubit?>();

        return [
          if (autoplay != null)
            PullDownMenuItem(
              title: loc.audioAutoplay,
              onTap: () async {
                await _showSheetAfterMenuDismissed(
                  context,
                  showSheet: () {
                    showDeckAudioSheet(
                      context,
                      cubit: autoplay,
                      columns: deck.fields,
                    );
                  },
                );
              },
              icon: LucideIcons.volume2,
              itemTheme: PullDownMenuItemTheme(
                textStyle: menuItemStyle(scheme.onSurface),
                onPressedBackgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
          PullDownMenuItem(
            title: loc.font,
            onTap: () async {
              await _showSheetAfterMenuDismissed(
                context,
                showSheet: () {
                  showCommonBottomSheet<void>(
                    context: context,
                    title: loc.deckFontSheetTitle,
                    initialChildSize: 0.52,
                    minChildSize: 0.35,
                    maxChildSize: 0.85,
                    child: DeckFontSheet(deckId: deck.id),
                  );
                },
              );
            },
            icon: LucideIcons.type,
            itemTheme: PullDownMenuItemTheme(
              textStyle: menuItemStyle(scheme.onSurface),
              onPressedBackgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          PullDownMenuItem(
            title: loc.addFact,
            onTap: () async {
              await _showSheetAfterMenuDismissed(
                context,
                showSheet: () {
                  showCommonBottomSheet<void>(
                    context: context,
                    title: loc.addFact,
                    fullScreen: true,
                    child: BlocProvider<TagManagerCubit>(
                      create: (_) =>
                          TagManagerCubit(usedOn: 'fact', deckId: deck.id)
                            ..loadTags(),
                      child: FactAdd(
                        deck: deck,
                        onStudyQueueRefresh: () async =>
                            requestDeckStudyReloadCurrentCard(context),
                      ),
                    ),
                  );
                },
              );
            },
            icon: LucideIcons.layersPlus,
            itemTheme: PullDownMenuItemTheme(
              textStyle: menuItemStyle(scheme.onSurface),
              onPressedBackgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          PullDownMenuItem(
            title: loc.editDeck,
            onTap: () async {
              final deckContextCubit = context.read<DeckStudyContextCubit>();
              // This menu is not rebuilt for every change, such as a new rate.
              final deck = deckContextCubit.state.deck;
              final deckListCubit = context.read<DeckListCubit>();
              await Future<void>.delayed(const Duration(milliseconds: 10));
              if (!context.mounted) return;
              final value =
                  await showCommonBottomSheet<
                    (String, String, List<String>, List<String>, int)
                  >(
                    context: context,
                    title: loc.editDeck,
                    fullScreen: true,
                    dragAsksPopScope: true,
                    child: MultiBlocProvider(
                      providers: [
                        BlocProvider.value(value: deckListCubit),
                        BlocProvider<DeckCreateCubit>(
                          create: (_) => DeckCreateCubit(
                            name: deck.name,
                            rate: deck.rate,
                            description: deck.description,
                            deckId: deck.id,
                            cardType: DeckCardType.edit,
                            isImported: deck.isImported,
                          ),
                        ),
                        BlocProvider<TagManagerCubit>(
                          create: (_) => TagManagerCubit(usedOn: 'deck'),
                        ),
                      ],
                      child: DeckCreate(deck: deck),
                    ),
                  );
              if (value != null) {
                deckContextCubit.updateDeck(
                  // Not the opening copy: a publish may have finished since.
                  deckContextCubit.state.deck.copyWith(
                    name: value.$1,
                    description: value.$2,
                    fieldTags: value.$3,
                    fields: value.$4,
                    rate: value.$5,
                  ),
                );
              }
            },
            icon: LucideIcons.squarePen,
            itemTheme: PullDownMenuItemTheme(
              textStyle: menuItemStyle(scheme.onSurface),
              onPressedBackgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          PullDownMenuItem(
            title: loc.recentReviews,
            onTap: () async {
              await _showSheetAfterMenuDismissed(
                context,
                showSheet: () => showRecentReviewsSheet(context, deck.id),
              );
            },
            icon: LucideIcons.history,
            itemTheme: PullDownMenuItemTheme(
              textStyle: menuItemStyle(scheme.onSurface),
              onPressedBackgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          PullDownMenuItem(
            title: loc.hiddenCards,
            onTap: () async {
              await _showSheetAfterMenuDismissed(
                context,
                showSheet: () => showHiddenCardsSheet(context, deck.id),
              );
            },
            icon: LucideIcons.eyeOff,
            itemTheme: PullDownMenuItemTheme(
              textStyle: menuItemStyle(scheme.onSurface),
              onPressedBackgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          PullDownMenuItem(
            title: loc.statistics,
            onTap: () async {
              await _showSheetAfterMenuDismissed(
                context,
                showSheet: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => StatisticsScreen(deckId: deck.id),
                    ),
                  );
                },
              );
            },
            icon: LucideIcons.chartNoAxesColumnIncreasing,
            itemTheme: PullDownMenuItemTheme(
              textStyle: menuItemStyle(scheme.onSurface),
              onPressedBackgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          if (!deck.isImported) ...[
            PullDownMenuItem(
              title: loc.publishDeck,
              onTap: () async {
                final deckContextCubit = context.read<DeckStudyContextCubit>();
                final deckListCubit = context.read<DeckListCubit>();
                await _showSheetAfterMenuDismissed(
                  context,
                  showSheet: () {
                    showCommonBottomSheet<void>(
                      context: context,
                      title: loc.publishDeck,
                      child: PublishDeckSheet(
                        deck: deck,
                        // Publishing always makes the deck public.
                        onPublished: (version) {
                          // The screen may be gone by the time publishing ends.
                          if (!deckContextCubit.isClosed) {
                            deckContextCubit.updateDeck(
                              deckContextCubit.state.deck.copyWith(
                                publishedVersion: version,
                                visibility: 'public',
                              ),
                            );
                          }
                          deckListCubit.onRefresh();
                        },
                      ),
                    );
                  },
                );
              },
              icon: LucideIcons.share2,
              itemTheme: PullDownMenuItemTheme(
                textStyle: menuItemStyle(scheme.onSurface),
                onPressedBackgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            if (deck.isPublishedSource && deck.visibility == 'public')
              PullDownMenuItem(
                title: loc.shareDeckLink,
                onTap: () => shareDeckLink(context, deck.id),
                icon: LucideIcons.link,
                itemTheme: PullDownMenuItemTheme(
                  textStyle: menuItemStyle(scheme.onSurface),
                  onPressedBackgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            PullDownMenuItem(
              title: loc.contributionsInbox,
              onTap: () async {
                await _showSheetAfterMenuDismissed(
                  context,
                  showSheet: () {
                    var sheetDone = false;
                    // The study screen can be gone when a late accept lands.
                    final deckList = context.read<DeckListCubit?>();
                    showDeckInboxSheet(
                      context,
                      deckId: deck.id,
                      fields: deck.fields,
                      published: deck.isPublishedSource,
                      onSuggestionAccepted: () {
                        // The card on screen may have a new recording or text.
                        // An accept can also land after the sheet closed.
                        if (context.mounted) {
                          requestDeckStudyReloadCurrentCard(context);
                        }
                        if (sheetDone &&
                            deckList != null &&
                            !deckList.isClosed) {
                          deckList.onRefresh();
                        }
                      },
                    ).whenComplete(() {
                      sheetDone = true;
                      // Accepts change the deck (facts, QA badge).
                      if (context.mounted) {
                        context.read<DeckListCubit>().onRefresh();
                      }
                    });
                  },
                );
              },
              icon: LucideIcons.inbox,
              itemTheme: PullDownMenuItemTheme(
                textStyle: menuItemStyle(scheme.onSurface),
                onPressedBackgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
          ],
          if (deck.isImported) ...[
            PullDownMenuItem(
              title: loc.pendingOutbox,
              onTap: () async {
                await _showSheetAfterMenuDismissed(
                  context,
                  showSheet: () {
                    showCommonBottomSheet<void>(
                      context: context,
                      title: loc.pendingOutbox,
                      initialChildSize: 0.75,
                      minChildSize: 0.45,
                      maxChildSize: 0.95,
                      child: PendingContributionsOutboxSheet(
                        importDeckId: deck.id,
                      ),
                    );
                  },
                );
              },
              icon: LucideIcons.mail,
              itemTheme: PullDownMenuItemTheme(
                textStyle: menuItemStyle(scheme.onSurface),
                onPressedBackgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            PullDownMenuItem(
              title: loc.deckCheckUpdates,
              onTap: () async {
                await _showSheetAfterMenuDismissed(
                  context,
                  showSheet: () {
                    showCommonBottomSheet<void>(
                      context: context,
                      title: loc.deckCheckUpdates,
                      initialChildSize: 0.75,
                      minChildSize: 0.45,
                      maxChildSize: 0.95,
                      child: ImportUpdatesSheet(
                        deckId: deck.id,
                        onSynced: () =>
                            context.read<DeckListCubit>().onRefresh(),
                      ),
                    );
                  },
                );
              },
              icon: LucideIcons.refreshCw,
              itemTheme: PullDownMenuItemTheme(
                textStyle: menuItemStyle(scheme.onSurface),
                onPressedBackgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
          ],
          PullDownMenuItem(
            title: loc.qaMode,
            onTap: () async {
              await Future<void>.delayed(const Duration(milliseconds: 10));
              if (!context.mounted) return;
              var signed = false;
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => QaModeScreen(
                    deck: deck,
                    onSignedOff: () => signed = true,
                  ),
                ),
              );
              if (!context.mounted) return;
              // Importers' sign-offs go to the author automatically. Sent on
              // every close so a failed send is retried; the toast only
              // follows this session's sign-offs.
              if (deck.isImported) {
                await shareQaSignOffsWithAuthor(
                  context,
                  deck.id,
                  announce: signed,
                );
              }
              // Sign-offs can turn the QA badge on; show it on the deck list.
              if (context.mounted) {
                await context.read<DeckListCubit>().onRefresh();
              }
            },
            icon: LucideIcons.badgeCheck,
            itemTheme: PullDownMenuItemTheme(
              textStyle: menuItemStyle(scheme.onSurface),
              onPressedBackgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          const PullDownMenuDivider.large(),
          PullDownMenuItem(
            title: loc.deleteDeck,
            onTap: () async {
              if (deck.isPublishedSource) {
                AppToast.error(context, loc.errorPublishedDeckCannotDelete);
                return;
              }
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: Text(loc.deleteDeck),
                  content: Text(loc.deleteDeckConfirm(deck.name)),
                  actions: [
                    AppButton(
                      label: loc.cancel,
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      variant: AppButtonVariant.ghost,
                    ),
                    AppButton(
                      label: loc.deleteDeck,
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      variant: AppButtonVariant.danger,
                    ),
                  ],
                ),
              );
              if (confirmed != true || !context.mounted) return;
              try {
                await context.read<DeckListCubit>().deleteDeck(deck);
              } catch (e) {
                if (context.mounted) {
                  AppToast.error(
                    context,
                    ApiErrorMessages.resolve(rawApiErrorMessage(e), loc),
                  );
                }
                return;
              }
              if (context.mounted) {
                context.pop();
              }
            },
            icon: LucideIcons.trash2,
            iconColor: scheme.error,
            itemTheme: PullDownMenuItemTheme(
              textStyle: menuItemStyle(scheme.error),
              onPressedBackgroundColor: scheme.error.withValues(alpha: 0.1),
            ),
          ),
        ];
      },
      buttonBuilder: (context, showMenu) => AppIconButton(
        icon: LucideIcons.settings,
        size: 18,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        padding: const EdgeInsets.all(AppThemeTokens.spaceSm),
        onPressed: showMenu,
        tooltip: loc.deckOptionsTooltip,
      ),
    );
  }
}
