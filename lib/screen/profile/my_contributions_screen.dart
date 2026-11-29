import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/core/error/raw_api_error_message.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/my_contributions.dart';
import 'package:retentio/services/apis/deck_catalog_service.dart';
import 'package:retentio/utils/log.dart';
import 'package:retentio/utils/wiki_ruby_markup.dart';
import 'package:retentio/widgets/app_button.dart';

/// Count kinds in display order, as `GET /api/contributions/mine` names them.
const _kindOrder = [
  'total',
  'new_clips',
  'replaced_clips',
  'text_edits',
  'new_facts',
  'qa_reviews',
  'reports',
  'other',
];

String _kindLabel(AppLocalizations loc, String kind) => switch (kind) {
  'total' => loc.contributionKindTotal,
  'new_clips' => loc.contributionKindNewClips,
  'replaced_clips' => loc.contributionKindReplacedClips,
  'text_edits' => loc.contributionKindTextEdits,
  'new_facts' => loc.contributionKindNewFacts,
  'qa_reviews' => loc.contributionKindQaReviews,
  'reports' => loc.contributionKindReports,
  _ => loc.contributionKindOther,
};

/// One-line feedback for [o]: thanks for accepted work and fixed reports.
String contributionOutcomeMessage(AppLocalizations loc, ContributionOutcome o) {
  final preview = WikiRubyMarkup.parse(o.factPreview).composed.trim();
  final target = preview.isNotEmpty ? preview : o.deckName;
  if (o.isFixedReport) return loc.contributionOutcomeFixed(o.by, target);
  if (o.isThanked) return loc.contributionOutcomeAccepted(o.by, target);
  if (o.type == 'report') {
    return loc.contributionOutcomeReportDismissed(o.by, target);
  }
  return loc.contributionOutcomeClosed(o.by, target);
}

class ContributionOutcomeTile extends StatelessWidget {
  const ContributionOutcomeTile({super.key, required this.outcome});

  final ContributionOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final thanked = outcome.isThanked;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          thanked ? LucideIcons.heartHandshake : LucideIcons.messageSquare,
          size: 20,
          color: thanked ? scheme.primary : scheme.onSurfaceVariant,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                contributionOutcomeMessage(loc, outcome),
                style: theme.textTheme.bodyMedium,
              ),
              if (outcome.deckName.isNotEmpty)
                Text(
                  outcome.deckName,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Counts by kind and recent author feedback on the user's contributions.
/// Opening it marks every outcome seen.
class MyContributionsScreen extends StatefulWidget {
  const MyContributionsScreen({super.key});

  @override
  State<MyContributionsScreen> createState() => _MyContributionsScreenState();
}

class _MyContributionsScreenState extends State<MyContributionsScreen> {
  MyContributions? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _data = null;
      _error = null;
    });
    try {
      final data = await DeckCatalogService.of.getMyContributions();
      if (!mounted) return;
      setState(() => _data = data);
      final unseen = data.unseenOutcomes;
      if (unseen.isNotEmpty) {
        await DeckCatalogService.of.markContributionsSeen(unseen.first.at);
      }
    } catch (e) {
      logger.e(e);
      if (mounted && _data == null) {
        setState(() => _error = rawApiErrorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(loc.myContributions)),
      body: SafeArea(child: _body(context, loc)),
    );
  }

  Widget _body(BuildContext context, AppLocalizations loc) {
    final theme = Theme.of(context);
    if (_error case final error?) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              ApiErrorMessages.resolve(error, loc),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            AppButton(label: loc.retry, onPressed: _load),
          ],
        ),
      );
    }
    final data = _data;
    if (data == null) return const Center(child: CircularProgressIndicator());
    if (data.counts.isEmpty && data.outcomes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            loc.myContributionsEmpty,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final kind in _kindOrder)
              if (data.counts[kind] case final n?)
                Chip(label: Text('${_kindLabel(loc, kind)} · $n')),
          ],
        ),
        if (data.outcomes.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(loc.myContributionsRecent, style: theme.textTheme.titleSmall),
          for (final o in data.outcomes) ...[
            const SizedBox(height: 12),
            ContributionOutcomeTile(outcome: o),
          ],
        ],
      ],
    );
  }
}
