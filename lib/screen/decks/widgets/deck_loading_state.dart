import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/screen/decks/bloc/deck_create_cubit.dart';

const double _kDeckLoadingIndicatorSize = 20;
const double _kDeckLoadingStrokeWidth = 2;

class DeckLoadingState extends StatelessWidget {
  const DeckLoadingState({
    super.key,
    required this.child,
    this.size,
    this.busy = false,
  });

  final Widget child;
  final double? size;

  /// Keeps the spinner up while steps after the deck's own save still run.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final loading = context.select(
      (DeckCreateCubit cubit) => cubit.state.loadingState,
    );
    final scheme = Theme.of(context).colorScheme;
    return switch (busy ? DeckCreateLoadingState.loading : loading) {
      DeckCreateLoadingState.loading => CircularProgressIndicator(
        color: scheme.primary,
        strokeWidth: _kDeckLoadingStrokeWidth,
        constraints: BoxConstraints.expand(
          width: size ?? _kDeckLoadingIndicatorSize,
          height: size ?? _kDeckLoadingIndicatorSize,
        ),
      ),
      // These sit on a filled button, so they take its foreground color.
      DeckCreateLoadingState.error => const Icon(LucideIcons.circleX),
      DeckCreateLoadingState.loaded => const Icon(LucideIcons.circleCheck),
      _ => child,
    };
  }
}
