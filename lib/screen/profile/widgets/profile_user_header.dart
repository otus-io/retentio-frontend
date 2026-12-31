import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/core/error/raw_api_error_message.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/profile/bloc/profile_cubit.dart';
import 'package:retentio/screen/profile/profile_settings_dialogs.dart';
import 'package:retentio/services/apis/auth_service.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/utils/util.dart';
import 'package:retentio/widgets/app_button.dart';

const _kHeaderHorizontalMargin = AppThemeTokens.spaceLg;
const _kHeaderTopMargin = 8.0;
const _kHeaderPadding = 18.0;
const _kAvatarSize = 60.0;
const _kAvatarBackgroundAlpha = 0.12;
const _kAvatarBorderAlpha = 0.25;
const _kAvatarToTextSpacing = 12.0;
const _kEditIconSize = 16.0;
const _kEditIconAlpha = 0.6;
const _kEditableLineHeight = 36.0;
const _kEmailAlpha = 0.76;
const _kVerifiedIconSize = 16.0;

class ProfileUserHeader extends StatefulWidget {
  const ProfileUserHeader({super.key});

  @override
  State<ProfileUserHeader> createState() => _ProfileUserHeaderState();
}

class _ProfileUserHeaderState extends State<ProfileUserHeader> {
  bool _resending = false;

  Future<void> _resend(String email) async {
    final loc = AppLocalizations.of(context)!;
    if (email.isEmpty) return;
    setState(() => _resending = true);
    try {
      final result = await AuthService.resendVerification(email: email);
      if (!mounted) return;
      if (result?.isSuccess == true) {
        showSnack(context, loc.verificationEmailSent);
      } else {
        showSnack(context, ApiErrorMessages.resolve(result?.msg, loc));
      }
    } catch (e) {
      if (!mounted) return;
      showSnack(context, ApiErrorMessages.resolve(rawApiErrorMessage(e), loc));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select((ProfileCubit cubit) => cubit.state.user);
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        _kHeaderHorizontalMargin,
        _kHeaderTopMargin,
        _kHeaderHorizontalMargin,
        0,
      ),
      padding: const EdgeInsets.all(_kHeaderPadding),
      decoration: BoxDecoration(
        borderRadius: AppThemeTokens.borderRadiusXl,
        color: scheme.surfaceContainerHighest,
        border: Border.all(
          color: scheme.outline,
          width: AppThemeTokens.borderWidthHairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: _kAvatarSize,
                height: _kAvatarSize,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(
                    alpha: _kAvatarBackgroundAlpha,
                  ),
                  borderRadius: AppThemeTokens.borderRadiusXl,
                  border: Border.all(
                    color: scheme.primary.withValues(
                      alpha: _kAvatarBorderAlpha,
                    ),
                    width: AppThemeTokens.borderWidthHairline,
                  ),
                ),
                child: Center(
                  child: Text(
                    user.shownName.isEmpty
                        ? ''
                        : user.shownName.characters.first.toUpperCase(),
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: _kAvatarToTextSpacing),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _EditableLine(
                      text: user.shownName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                      icon: LucideIcons.userPen,
                      tooltip: loc.displayName,
                      onTap: () => showProfileDisplayNameDialog(
                        context,
                        context.read<ProfileCubit>(),
                      ),
                    ),
                    _EditableLine(
                      text: user.email,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurface.withValues(alpha: _kEmailAlpha),
                      ),
                      badge: user.emailVerified && user.email.isNotEmpty
                          ? Tooltip(
                              message: loc.emailVerifiedBadge,
                              child: Icon(
                                LucideIcons.badgeCheck,
                                size: _kVerifiedIconSize,
                                color: scheme.primary,
                              ),
                            )
                          : null,
                      icon: LucideIcons.squarePen,
                      tooltip: loc.changeEmail,
                      onTap: () => showProfileChangeEmailDialog(
                        context,
                        context.read<ProfileCubit>(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!user.emailVerified && user.email.isNotEmpty) ...[
            const SizedBox(height: AppThemeTokens.spaceMd),
            Text(
              loc.emailNotVerified,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.72),
              ),
            ),
            const SizedBox(height: AppThemeTokens.spaceSm),
            AppButton(
              label: loc.resendVerification,
              variant: AppButtonVariant.secondary,
              isLoading: _resending,
              fullWidth: true,
              onPressed: _resending ? null : () => _resend(user.email),
            ),
          ],
        ],
      ),
    );
  }
}

/// A line of profile text with its edit icon right after it. The whole line is
/// the tap target, so the two lines can sit close together.
class _EditableLine extends StatelessWidget {
  const _EditableLine({
    required this.text,
    required this.style,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.badge,
  });

  final String text;
  final TextStyle? style;
  final Widget? badge;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // The header paints its own fill, so the ink needs a Material above it.
    return Material(
      type: MaterialType.transparency,
      child: Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            borderRadius: AppThemeTokens.borderRadiusSm,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: _kEditableLineHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppThemeTokens.spaceXs,
                ),
                child: Row(
                  children: [
                    Flexible(child: Text(text, style: style)),
                    if (badge case final badge?) ...[
                      const SizedBox(width: AppThemeTokens.spaceXs),
                      badge,
                    ],
                    const SizedBox(width: AppThemeTokens.spaceSm),
                    Icon(
                      icon,
                      size: _kEditIconSize,
                      color: scheme.onSurface.withValues(
                        alpha: _kEditIconAlpha,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
