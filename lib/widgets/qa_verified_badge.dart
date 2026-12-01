import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/l10n/app_localizations.dart';

/// Seal badge for a deck whose every text/audio field is human-verified.
///
/// Drawn in the full-strength primary colour with a slightly heavier stroke,
/// so it keeps at least 4.5:1 contrast on the card and page surfaces of the
/// light, dark and sepia themes even at 16 px.
///
/// Tapping it explains what verified means.
class QaVerifiedBadge extends StatelessWidget {
  const QaVerifiedBadge({super.key, this.size = 16});

  final double size;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final label = loc.qaVerifiedBadge;
    return Tooltip(
      richMessage: TextSpan(
        children: [
          TextSpan(
            text: label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          TextSpan(text: '\n${loc.qaVerifiedBadgeExplain}'),
        ],
      ),
      triggerMode: TooltipTriggerMode.tap,
      showDuration: const Duration(seconds: 4),
      child: Semantics(
        label: label,
        hint: loc.qaVerifiedBadgeExplain,
        excludeSemantics: true,
        child: Icon(
          LucideIcons.badgeCheck500,
          size: size,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
