import 'package:retentio/l10n/app_localizations.dart';

/// Contribution count kinds in display order, as the API names them.
const contributionKindOrder = [
  'total',
  'new_clips',
  'replaced_clips',
  'text_edits',
  'new_facts',
  'qa_reviews',
  'qa_facts',
  'reports',
  'other',
];

String contributionKindLabel(AppLocalizations loc, String kind) =>
    switch (kind) {
      'total' => loc.contributionKindTotal,
      'new_clips' => loc.contributionKindNewClips,
      'replaced_clips' => loc.contributionKindReplacedClips,
      'text_edits' => loc.contributionKindTextEdits,
      'new_facts' => loc.contributionKindNewFacts,
      'qa_reviews' => loc.contributionKindQaReviews,
      'qa_facts' => loc.contributionKindQaFacts,
      'reports' => loc.contributionKindReports,
      _ => loc.contributionKindOther,
    };
