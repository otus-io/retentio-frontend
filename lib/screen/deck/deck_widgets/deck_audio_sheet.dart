import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/deck/bloc/deck_audio_autoplay_cubit.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/widgets/common_bottom_sheet.dart';

/// Share of the screen a long column list may cover before it scrolls.
const _kMaxSheetHeight = 0.85;
const _kMaxSheetWidth = 640.0;

Future<void> showDeckAudioSheet(
  BuildContext context, {
  required DeckAudioAutoplayCubit cubit,
  required List<String> columns,
}) => showCommonBottomSheet<void>(
  context: context,
  title: AppLocalizations.of(context)!.audioAutoplay,
  // Sized to the columns rather than a fixed share of the screen.
  liftWithKeyboard: true,
  constraints: BoxConstraints(
    // Replaces the default width cap, so it has to be repeated.
    maxWidth: _kMaxSheetWidth,
    maxHeight: MediaQuery.sizeOf(context).height * _kMaxSheetHeight,
  ),
  child: SafeArea(
    top: false,
    child: BlocProvider.value(
      value: cubit,
      child: DeckAudioSheet(columns: columns),
    ),
  ),
);

/// Switches autoplay on or off for each column of a deck.
class DeckAudioSheet extends StatelessWidget {
  const DeckAudioSheet({super.key, required this.columns});

  final List<String> columns;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<DeckAudioAutoplayCubit>();
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    // Not a list: the sheet around this scrolls.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          loc.audioAutoplayHint,
          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
        ),
        const SizedBox(height: AppThemeTokens.spaceLg),
        Material(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: AppThemeTokens.borderRadiusLg,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (index, column) in columns.indexed) ...[
                if (index > 0)
                  const Divider(
                    height: AppThemeTokens.borderWidthHairline,
                    indent: AppThemeTokens.spaceLg,
                    endIndent: AppThemeTokens.spaceLg,
                  ),
                SwitchListTile.adaptive(
                  title: Text(column),
                  activeTrackColor: theme.colorScheme.primary,
                  value: cubit.state.contains(column),
                  onChanged: (on) => cubit.setColumn(column, on),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppThemeTokens.spaceMd),
        Text(
          loc.audioAutoplayOrderHint,
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
      ],
    );
  }
}
