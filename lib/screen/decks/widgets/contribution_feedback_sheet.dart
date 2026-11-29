import 'package:flutter/material.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/core/error/raw_api_error_message.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/my_contributions.dart';
import 'package:retentio/screen/profile/my_contributions_screen.dart';
import 'package:retentio/services/apis/deck_catalog_service.dart';
import 'package:retentio/utils/log.dart';
import 'package:retentio/widgets/app_button.dart';

/// An imported deck's contributions box: what its author did with the user's
/// contributions to it. Opening it marks that deck's feedback seen.
class ContributionFeedbackSheet extends StatefulWidget {
  const ContributionFeedbackSheet({super.key, required this.sourceDeckId});

  final String sourceDeckId;

  @override
  State<ContributionFeedbackSheet> createState() =>
      _ContributionFeedbackSheetState();
}

class _ContributionFeedbackSheetState extends State<ContributionFeedbackSheet> {
  List<ContributionOutcome>? _outcomes;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _outcomes = null;
      _error = null;
    });
    try {
      final mine = await DeckCatalogService.of.getMyContributions();
      final outcomes = mine.outcomes
          .where((o) => o.sourceDeckId == widget.sourceDeckId)
          .toList();
      if (!mounted) return;
      setState(() => _outcomes = outcomes);
      final unseen = outcomes.where((o) => !o.seen);
      if (unseen.isNotEmpty) {
        await DeckCatalogService.of.markContributionsSeen(
          unseen.first.at,
          sourceDeckId: widget.sourceDeckId,
        );
      }
    } catch (e) {
      logger.e(e);
      if (mounted && _outcomes == null) {
        setState(() => _error = rawApiErrorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    if (_error case final error?) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            ApiErrorMessages.resolve(error, loc),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          AppButton(label: loc.retry, onPressed: _load),
        ],
      );
    }
    final outcomes = _outcomes;
    if (outcomes == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (outcomes.isEmpty) {
      return Text(
        loc.myContributionsEmpty,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium,
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: outcomes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => ContributionOutcomeTile(outcome: outcomes[i]),
    );
  }
}
