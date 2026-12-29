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
import 'package:retentio/widgets/app_icon_button.dart';

const _kHeaderHorizontalMargin = AppThemeTokens.spaceLg;
const _kHeaderTopMargin = 8.0;
const _kHeaderPadding = 18.0;
const _kAvatarSize = 60.0;
const _kAvatarBackgroundAlpha = 0.12;
const _kAvatarBorderAlpha = 0.25;
const _kAvatarToTextSpacing = 12.0;
const _kEditNameIconSize = 16.0;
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
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            user.shownName,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        AppIconButton(
                          icon: LucideIcons.userPen,
                          variant: AppIconButtonVariant.subtle,
                          size: _kEditNameIconSize,
                          tooltip: loc.displayName,
                          onPressed: () => showProfileDisplayNameDialog(
                            context,
                            context.read<ProfileCubit>(),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            user.email,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurface.withValues(
                                alpha: _kEmailAlpha,
                              ),
                            ),
                          ),
                        ),
                        if (user.emailVerified && user.email.isNotEmpty) ...[
                          const SizedBox(width: AppThemeTokens.spaceXs),
                          Tooltip(
                            message: loc.emailVerifiedBadge,
                            child: Icon(
                              LucideIcons.badgeCheck,
                              size: _kVerifiedIconSize,
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ],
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
