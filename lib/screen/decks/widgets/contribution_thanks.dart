import 'package:flutter/material.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/profile/my_contributions_screen.dart';
import 'package:retentio/services/apis/deck_catalog_service.dart';
import 'package:retentio/utils/log.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/common_bottom_sheet.dart';

bool _thanksInFlight = false;

/// Shows authors' new feedback on the user's contributions once, then marks it
/// seen. Failures are only logged: the thanks can wait for the next launch.
/// A call while another is still showing does nothing.
Future<void> showContributionThanksIfAny(BuildContext context) async {
  if (_thanksInFlight) return;
  _thanksInFlight = true;
  try {
    final data = await DeckCatalogService.of.getMyContributions();
    final unseen = data.unseenOutcomes;
    if (unseen.isEmpty || !context.mounted) return;
    final loc = AppLocalizations.of(context)!;
    await showCommonBottomSheet<void>(
      context: context,
      title: loc.contributionThanksTitle,
      liftWithKeyboard: true,
      child: Builder(
        builder: (sheetContext) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: unseen.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) =>
                      ContributionOutcomeTile(outcome: unseen[i]),
                ),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: loc.contributionThanksDone,
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );
    await DeckCatalogService.of.markContributionsSeen(unseen.first.at);
  } catch (e) {
    logger.e(e);
  } finally {
    _thanksInFlight = false;
  }
}
