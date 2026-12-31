import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/screen/deck/bloc/deck_audio_autoplay_cubit.dart';
import 'package:retentio/screen/deck/bloc/deck_study_context_cubit.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/providers/deck_scope.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'card_audio_autoplay.dart';
import 'card_content_container.dart';
import 'card_menu.dart';

/// One side (front or back) of the current review card on the deck study screen:
/// field tabs (front) or stacked sections (back), field content, and card actions.
class CardSideContent extends StatelessWidget {
  static const _kContainerRadius = AppThemeTokens.radiusLg;
  static const _kMenuColorAlpha = 0.75;

  const CardSideContent({super.key, required this.isFront, this.detail});

  final bool isFront;

  /// Card to show instead of the current one (e.g. the reviewed card flying
  /// away while the next one loads).
  final CardDetail? detail;

  @override
  Widget build(BuildContext context) {
    final deck = _readCurrentDeck(context);
    final deckId = deck.id;
    final studyBloc = _readStudyBloc(context);
    final columns =
        context.watch<DeckAudioAutoplayCubit?>()?.state ?? const <String>{};

    return BlocBuilder<DeckStudyBloc, DeckStudyState>(
      bloc: studyBloc,
      builder: (context, state) {
        final detail = this.detail ?? state.cardDetail;
        final sideCards =
            (isFront ? detail?.card.front : detail?.card.back) ?? <CardSlot>[];
        final scheme = Theme.of(context).colorScheme;
        final accentColor = scheme.primary;
        final contentColor = scheme.onSurface;
        final actionColor = scheme.onSurface.withValues(
          alpha: _kMenuColorAlpha,
        );
        final cardId = detail?.card.id;
        final content = CardContentContainer(
          cards: sideCards,
          color: isFront ? accentColor : contentColor,
          accentColor: accentColor,
          trailing: detail != null && sideCards.isNotEmpty
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EditCardButton(
                      color: actionColor,
                      deck: deck,
                      factId: detail.card.factId,
                    ),
                    HideCardButton(color: actionColor),
                    CardMenu(color: actionColor, deck: deck),
                  ],
                )
              : null,
          typographyDeckId: deckId,
          typographyIsFront: isFront,
        );

        return Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(_kContainerRadius),
          ),
          child: sideCards.isEmpty
              ? content
              : isFront
              ? DefaultTabController(
                  key: ValueKey(cardId),
                  length: sideCards.length,
                  child: _SelectedTabAutoplay(
                    cards: sideCards,
                    columns: columns,
                    child: content,
                  ),
                )
              : CardAudioAutoplayQueue(
                  items: _autoplayItems(sideCards, columns),
                  child: content,
                ),
        );
      },
    );
  }
}

/// The first audio item of each ticked column, in card order.
List<Item> _autoplayItems(Iterable<CardSlot> slots, Set<String> columns) => [
  for (final slot in slots)
    if (columns.contains(slot.field))
      ...slot.items.where((item) => item.type == 'audio').take(1),
];

/// Autoplays the audio of the front field tab being looked at.
class _SelectedTabAutoplay extends StatelessWidget {
  const _SelectedTabAutoplay({
    required this.cards,
    required this.columns,
    required this.child,
  });

  final List<CardSlot> cards;
  final Set<String> columns;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tabs = DefaultTabController.of(context);
    return AnimatedBuilder(
      animation: tabs,
      child: child,
      builder: (context, child) => CardAudioAutoplayQueue(
        items: _autoplayItems([cards[tabs.index]], columns),
        child: child!,
      ),
    );
  }
}

Deck _readCurrentDeck(BuildContext context) {
  try {
    return context.read<DeckStudyContextCubit>().state.deck;
  } catch (_) {
    final container = ProviderScope.containerOf(context, listen: false);
    return container.read(currentDeckProvider);
  }
}

DeckStudyBloc _readStudyBloc(BuildContext context) {
  try {
    return context.read<DeckStudyBloc>();
  } catch (_) {
    final container = ProviderScope.containerOf(context, listen: false);
    return container.read(deckStudyBlocProvider);
  }
}
