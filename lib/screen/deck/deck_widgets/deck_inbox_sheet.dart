import 'package:flutter/material.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/deck/deck_widgets/contributions_inbox_sheet.dart';
import 'package:retentio/screen/deck/deck_widgets/shared_suggestions_sheet.dart';
import 'package:retentio/widgets/common_bottom_sheet.dart';

/// Opens a source deck's inbox. [onSuggestionAccepted] runs only when a
/// verified match was accepted: once the sheet closes, or when an accept lands
/// after that. Reloading a deck re-downloads its offline copy, so looking must
/// not.
Future<void> showDeckInboxSheet(
  BuildContext context, {
  required String deckId,
  required List<String> fields,
  required bool published,
  required VoidCallback onSuggestionAccepted,
}) async {
  var accepted = false;
  var closed = false;
  await showCommonBottomSheet<void>(
    context: context,
    title: AppLocalizations.of(context)!.contributionsInbox,
    initialChildSize: 0.7,
    minChildSize: 0.4,
    maxChildSize: 0.95,
    child: DeckInboxSheet(
      deckId: deckId,
      fields: fields,
      published: published,
      onSuggestionAccepted: () {
        accepted = true;
        if (closed) onSuggestionAccepted();
      },
    ),
  );
  closed = true;
  if (accepted) onSuggestionAccepted();
}

/// Everything waiting on a deck: verified matches from trusted signers, then,
/// once the deck is published, what its learners sent.
class DeckInboxSheet extends StatelessWidget {
  const DeckInboxSheet({
    super.key,
    required this.deckId,
    required this.fields,
    required this.published,
    this.onSuggestionAccepted,
  });

  final String deckId;
  final List<String> fields;
  final bool published;
  final VoidCallback? onSuggestionAccepted;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: loc.sharedSuggestionsTitle,
          help: loc.inboxVerifiedHelp,
        ),
        SharedSuggestionsSheet(
          deckId: deckId,
          onAccepted: onSuggestionAccepted,
        ),
        if (published) ...[
          const Divider(height: 32),
          _SectionHeader(
            title: loc.inboxLearnersTitle,
            help: loc.inboxLearnersHelp,
          ),
          ContributionsInboxSheet(sourceDeckId: deckId, fields: fields),
        ],
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.help});

  final String title;
  final String help;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            help,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
