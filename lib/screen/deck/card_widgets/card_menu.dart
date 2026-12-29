import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/core/error/raw_api_error_message.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/features/tags/tag_manager_cubit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pull_down_button/pull_down_button.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/deck/card_widgets/report_issue_dialog.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/fact_widgets/fact_edit.dart';
import 'package:retentio/services/apis/fact_quality_service.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/app_icon_button.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:retentio/widgets/common_bottom_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// True once the user turned the hide confirmation off.
const _kSkipHideConfirmKey = 'skip_hide_card_confirm';

class CardMenu extends StatelessWidget {
  static const _kButtonExtent = 48.0;
  static const _kMenuWidth = 180.0;
  static const _kMenuRadius = 12.0;
  static const _kMenuShadowAlpha = 0.12;

  const CardMenu({super.key, required this.color, required this.deck});

  final Color color;
  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    TextStyle menuItemStyle(Color color) =>
        textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
          color: color,
        ) ??
        TextStyle(fontWeight: FontWeight.w500, color: color);

    return SizedBox(
      width: _kButtonExtent,
      height: _kButtonExtent,
      child: PullDownButton(
        routeTheme: PullDownMenuRouteTheme(
          width: _kMenuWidth,
          backgroundColor: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(_kMenuRadius),
          shadow: BoxShadow(
            color: scheme.onSurface.withValues(alpha: _kMenuShadowAlpha),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ),
        itemBuilder: (context) {
          return [
            PullDownMenuItem(
              title: loc.hideCard,
              onTap: () => _hideCard(context, alwaysAsk: true),
              icon: LucideIcons.eyeOff,
              itemTheme: PullDownMenuItemTheme(
                textStyle: menuItemStyle(scheme.onSurface),
              ),
            ),
            PullDownMenuItem(
              title: loc.editFact,
              onTap: () {
                final card = context
                    .read<DeckStudyBloc>()
                    .state
                    .cardDetail
                    ?.card;
                if (card == null) return;
                _showFactEdit(context, deck, card.factId);
              },
              icon: LucideIcons.pencil,
              itemTheme: PullDownMenuItemTheme(
                textStyle: menuItemStyle(scheme.onSurface),
              ),
            ),
            if (deck.isImported)
              PullDownMenuItem(
                title: loc.reportIssue,
                onTap: () async {
                  final card = context
                      .read<DeckStudyBloc>()
                      .state
                      .cardDetail
                      ?.card;
                  if (card == null) return;
                  await Future<void>.delayed(const Duration(milliseconds: 10));
                  if (!context.mounted) return;
                  await showReportIssueDialog(
                    context: context,
                    importDeckId: deck.id,
                    factId: card.factId,
                    onFixYourself: () =>
                        _showFactEdit(context, deck, card.factId),
                  );
                },
                icon: LucideIcons.messageSquareWarning,
                itemTheme: PullDownMenuItemTheme(
                  textStyle: menuItemStyle(scheme.onSurface),
                ),
              )
            else
              PullDownMenuItem(
                title: loc.qaFlagRecheck,
                onTap: () => _flagForRecheck(context, deck),
                icon: LucideIcons.flag,
                itemTheme: PullDownMenuItemTheme(
                  textStyle: menuItemStyle(scheme.onSurface),
                ),
              ),
            PullDownMenuItem(
              title: loc.deleteCard,
              onTap: () async {
                // Read up front: a reload behind the dialog unmounts [context].
                final bloc = readDeckStudyBloc(context);
                final card = bloc.state.cardDetail?.card;
                if (card == null) return;
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: Text(loc.deleteCard),
                    content: Text(loc.deleteCardConfirm),
                    actions: [
                      AppButton(
                        label: loc.cancel,
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        variant: AppButtonVariant.ghost,
                      ),
                      AppButton(
                        label: loc.deleteCard,
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        variant: AppButtonVariant.danger,
                      ),
                    ],
                  ),
                );
                if (confirmed != true) return;
                bloc.add(DeckStudyDeleteCardRequested(card.id));
              },
              icon: LucideIcons.trash2,
              iconColor: scheme.error,
              itemTheme: PullDownMenuItemTheme(
                textStyle: menuItemStyle(scheme.error),
                onPressedBackgroundColor: scheme.error.withValues(alpha: 0.08),
              ),
            ),
          ];
        },
        buttonBuilder: (context, showMenu) => AppIconButton(
          icon: LucideIcons.ellipsis,
          onPressed: showMenu,
          color: color,
          tooltip: 'Card options',
        ),
      ),
    );
  }
}

/// Sends the current card back to the QA list after its author found a mistake.
Future<void> _flagForRecheck(BuildContext context, Deck deck) async {
  final card = context.read<DeckStudyBloc>().state.cardDetail?.card;
  if (card == null) return;
  final loc = AppLocalizations.of(context)!;
  // The card may be rated away before the answer; its page stays.
  final page = ModalRoute.of(context)?.subtreeContext ?? context;
  try {
    await FactQualityService.of.flagForRecheck(
      deckId: deck.id,
      factId: card.factId,
    );
    if (page.mounted) AppToast.success(page, loc.qaFlagRecheckDone);
  } catch (e) {
    if (!page.mounted) return;
    AppToast.error(page, ApiErrorMessages.resolve(rawApiErrorMessage(e), loc));
  }
}

void _showFactEdit(BuildContext context, Deck deck, String factId) {
  // Read up front: a reload behind the sheet unmounts [context].
  final bloc = readDeckStudyBloc(context);
  showCommonBottomSheet(
    context: context,
    fullScreen: true,
    title: AppLocalizations.of(context)!.editFact,
    child: BlocProvider<TagManagerCubit>(
      create: (_) =>
          TagManagerCubit(usedOn: 'fact', deckId: deck.id)..loadTags(),
      child: FactEdit(
        deck: deck,
        factId: factId,
        onSaved: () async {},
        // One reload, once the card's tags are saved, too: it also reads them.
        onTagsSaved: () => bloc.add(const DeckStudyReloadRequested()),
      ),
    ),
  );
}

/// Opens the fact editor for [factId].
class EditCardButton extends StatelessWidget {
  const EditCardButton({
    super.key,
    required this.color,
    required this.deck,
    required this.factId,
  });

  final Color color;
  final Deck deck;
  final String factId;

  @override
  Widget build(BuildContext context) {
    return AppIconButton(
      icon: LucideIcons.pencil,
      onPressed: () => _showFactEdit(context, deck, factId),
      color: color,
      tooltip: AppLocalizations.of(context)!.editFact,
    );
  }
}

/// Hides the current card, asking first unless the user turned that off.
/// [alwaysAsk] shows the dialog regardless, so it can be turned back on there.
Future<void> _hideCard(BuildContext context, {bool alwaysAsk = false}) async {
  // Read up front: a reload behind the dialog unmounts [context].
  final bloc = readDeckStudyBloc(context);
  final cardId = bloc.state.cardDetail?.card.id;
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  final skipsDialog = prefs.getBool(_kSkipHideConfirmKey) ?? false;
  if ((alwaysAsk || !skipsDialog) &&
      !await _confirmHide(context, prefs, skipsDialog)) {
    return;
  }
  bloc.add(DeckStudyNextCardRequested(hideCurrentCard: true, cardId: cardId));
}

/// Ticking "Don't show this again" counts only when the hide is confirmed;
/// unticking it is saved at once, so it also works with Cancel.
Future<bool> _confirmHide(
  BuildContext context,
  SharedPreferences prefs,
  bool skipNextTime,
) async {
  final loc = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(loc.qaModeHideFactTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(loc.qaModeHideFactConfirm),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: skipNextTime,
              onChanged: (value) {
                setDialogState(() => skipNextTime = value!);
                if (!skipNextTime) prefs.setBool(_kSkipHideConfirmKey, false);
              },
              title: Text(loc.dontShowAgain),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
        scrollable: true,
        actions: [
          AppButton(
            label: loc.cancel,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            variant: AppButtonVariant.ghost,
          ),
          AppButton(
            label: loc.hideCard,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true) return false;
  await prefs.setBool(_kSkipHideConfirmKey, skipNextTime);
  return true;
}

/// Hides the current card. Explains itself in a dialog first, until the user
/// ticks "Don't show this again"; from then on it hides in one tap.
class HideCardButton extends StatelessWidget {
  const HideCardButton({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppIconButton(
      icon: LucideIcons.eyeOff,
      onPressed: () => _hideCard(context),
      color: color,
      tooltip: AppLocalizations.of(context)!.hideCard,
    );
  }
}
