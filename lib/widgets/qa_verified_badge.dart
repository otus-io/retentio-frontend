import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/theme/theme_tokens.dart';

/// Badge for a deck whose every text/audio field is human-verified.
///
/// A solid green circle with a check, so it stands out next to the deck title
/// even at small sizes.
///
/// Tapping it explains what verified means.
class QaVerifiedBadge extends StatelessWidget {
  const QaVerifiedBadge({super.key, this.size = 18});

  final double size;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final label = loc.qaVerifiedBadge;
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: isDark
                ? AppThemeTokens.verifiedDark
                : AppThemeTokens.verifiedLight,
            shape: BoxShape.circle,
          ),
          child: Icon(
            LucideIcons.check600,
            size: size * 0.7,
            color: isDark
                ? AppThemeTokens.onVerifiedDark
                : AppThemeTokens.onVerifiedLight,
          ),
        ),
      ),
    );
  }
}
