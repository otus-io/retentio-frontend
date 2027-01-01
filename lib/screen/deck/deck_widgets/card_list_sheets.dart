import 'package:flutter/material.dart' hide Card;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/card.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/formatters/countdown_label.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/utils/log.dart';
import 'package:retentio/utils/wiki_ruby_markup.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/app_icon_button.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:retentio/widgets/common_bottom_sheet.dart';

/// Lists the hidden cards of the deck, to put them back into study.
Future<void> showHiddenCardsSheet(BuildContext context, String deckId) {
  final repository = context.read<DeckStudyRepository>();
  return showCommonBottomSheet<void>(
    context: context,
    title: AppLocalizations.of(context)!.hiddenCards,
    fullScreen: true,
    child: HiddenCardsSheet(
      deckId: deckId,
      repository: repository,
      save: _saver(context, repository),
    ),
  );
}

/// Lists the cards reviewed last on this device, to correct an answer.
Future<void> showRecentReviewsSheet(BuildContext context, String deckId) {
  final repository = context.read<DeckStudyRepository>();
  final bloc = readDeckStudyBloc(context);
  return showCommonBottomSheet<void>(
    context: context,
    title: AppLocalizations.of(context)!.recentReviews,
    fullScreen: true,
    child: RecentReviewsSheet(
      deckId: deckId,
      repository: repository,
      save: _saver(context, repository),
      onFoundSaved: (cardId) => bloc.add(DeckStudyCardChanged(cardId)),
      // About to be answered again.
      excludedCardId: bloc.state.cardDetail?.card.id,
    ),
  );
}

typedef SaveCardFn = Future<bool> Function(DeckStudySubmitRequest request);

/// Saves a change and tells the study screen or the user. Uses the [context]
/// below the sheet, which can be closed before the change is saved.
SaveCardFn _saver(BuildContext context, DeckStudyRepository repository) {
  final bloc = readDeckStudyBloc(context);
  return (request) async {
    var saved = false;
    try {
      saved = await repository.submitCard(request);
    } catch (e, s) {
      logger.e('card change failed: $e', stackTrace: s);
    }
    if (saved) {
      bloc.add(DeckStudyCardChanged(request.cardId));
    } else if (context.mounted) {
      AppToast.error(context, AppLocalizations.of(context)!.cardListSaveFailed);
    }
    return saved;
  };
}

class HiddenCardsSheet extends StatefulWidget {
  const HiddenCardsSheet({
    super.key,
    required this.deckId,
    required this.repository,
    required this.save,
  });

  final String deckId;
  final DeckStudyRepository repository;
  final SaveCardFn save;

  @override
  State<HiddenCardsSheet> createState() => _HiddenCardsSheetState();
}

class _HiddenCardsSheetState extends State<HiddenCardsSheet> {
  /// Cards being unhidden or unhidden already.
  final Set<String> _unhidden = {};

  /// Fronts that several cards have, so that their backs are shown too.
  final Set<String> _sharedFronts = {};

  Future<List<Card>> _load() async {
    final cards = await widget.repository.loadCards(
      widget.deckId,
      (c) => c.hidden,
    );
    // Cards without text on the front come last.
    String key(Card card) => _textOf(card.front) ?? '\uffff';
    final fronts = <String>{};
    for (final card in cards) {
      if (_textOf(card.front) case final front? when !fronts.add(front)) {
        _sharedFronts.add(front);
      }
    }
    return cards..sort((a, b) => key(a).compareTo(key(b)));
  }

  Future<void> _unhide(Card card) async {
    setState(() => _unhidden.add(card.id));
    final saved = await widget.save(
      DeckStudySubmitRequest.hide(
        deckId: widget.deckId,
        cardId: card.id,
        hidden: false,
      ),
    );
    if (!saved && mounted) setState(() => _unhidden.remove(card.id));
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return _LoadedList<Card>(
      load: _load,
      hint: loc.hiddenCardsHint,
      empty: loc.hiddenCardsEmpty,
      isShown: (card) => !_unhidden.contains(card.id),
      itemBuilder: (card) => _CardRow(
        card: card,
        note: _sharedFronts.contains(_textOf(card.front))
            ? _labelOf(loc, card.back)
            : null,
        trailing: AppButton(
          label: loc.unhideCard,
          onPressed: () => _unhide(card),
          variant: AppButtonVariant.secondary,
          size: AppButtonSize.sm,
        ),
      ),
    );
  }
}

typedef _Reviewed = ({RecentReview review, Card card});

class RecentReviewsSheet extends StatefulWidget {
  const RecentReviewsSheet({
    super.key,
    required this.deckId,
    required this.repository,
    required this.save,
    required this.onFoundSaved,
    this.excludedCardId,
    this.log = const RecentReviewLog(),
  });

  final String deckId;
  final DeckStudyRepository repository;
  final SaveCardFn save;

  /// Called with the card of a correction that was saved although [save] failed.
  final ValueChanged<String> onFoundSaved;
  final String? excludedCardId;
  final RecentReviewLog log;

  @override
  State<RecentReviewsSheet> createState() => _RecentReviewsSheetState();
}

class _RecentReviewsSheetState extends State<RecentReviewsSheet> {
  _Reviewed? _open;
  double _interval = 0;
  bool _isSaving = false;

  /// The last correction that is not in the log. It may still have been saved,
  /// e.g. when the response was lost.
  RecentReview? _unconfirmed;

  /// Whether the study knows that [_unconfirmed] was saved.
  bool _isReported = false;

  /// Deleted cards are left out.
  Future<List<_Reviewed>> _load() async {
    final reviews = [
      for (final r in await widget.log.load(widget.deckId))
        if (r.cardId != widget.excludedCardId) r,
    ];
    if (reviews.isEmpty) return const [];
    final ids = {for (final r in reviews) r.cardId};
    final cards = {
      for (final c in await widget.repository.loadCards(
        widget.deckId,
        (c) => ids.contains(c.id),
      ))
        c.id: c,
    };
    final unconfirmed = _unconfirmed;
    final card = cards[unconfirmed?.cardId];
    final wasSaved =
        unconfirmed != null && card != null && unconfirmed.isLatestOf(card);
    if (wasSaved) {
      if (!_isReported) widget.onFoundSaved(unconfirmed.cardId);
      _isReported = true;
      await _updateLog(unconfirmed);
    }
    return [
      for (final r in reviews)
        if (cards[r.cardId] case final card?)
          (
            review: wasSaved && r.cardId == unconfirmed.cardId
                ? unconfirmed
                : r,
            card: card,
          ),
    ];
  }

  /// The card is saved by then, so a failure is only logged.
  Future<bool> _updateLog(RecentReview review) async {
    try {
      await widget.log.update(widget.deckId, review);
      return true;
    } catch (e, s) {
      logger.e('recent review not updated: $e', stackTrace: s);
      return false;
    }
  }

  void _show(_Reviewed item) => setState(() {
    _open = item;
    _interval = item.review.interval.toDouble();
  });

  Future<void> _correct(double value) async {
    final (:review, :card) = _open!;
    final interval = value.round();
    if (interval == review.interval) {
      setState(() => _open = null);
      return;
    }
    setState(() {
      _interval = value;
      _isSaving = true;
    });
    final saved = await widget.save(
      DeckStudySubmitRequest.correction(
        deckId: widget.deckId,
        card: card,
        intervalSeconds: interval,
      ),
    );
    final corrected = review.withInterval(interval);
    final isLogged = saved && await _updateLog(corrected);
    if (!mounted) return;
    // Back to the list, which loads again: it shows the new interval, or why
    // the card cannot be corrected any more.
    setState(() {
      _isSaving = false;
      _open = null;
      _unconfirmed = isLogged ? null : corrected;
      _isReported = saved;
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    if (_open case final open?) return _buildOpen(loc, open);
    return _LoadedList<_Reviewed>(
      load: _load,
      hint: loc.recentReviewsHint,
      empty: loc.recentReviewsEmpty,
      itemBuilder: (item) {
        final canCorrect = item.review.isLatestOf(item.card);
        final ago = _ago(loc, item.review);
        if (!canCorrect) {
          return _CardRow(
            card: item.card,
            note: loc.recentReviewChanged(ago),
            isDimmed: true,
          );
        }
        final theme = Theme.of(context);
        return _CardRow(
          card: item.card,
          note: loc.recentReviewAgo(ago),
          onTap: () => _show(item),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppThemeTokens.spaceXs,
            children: [
              Text(
                formatCountdownLabel(loc, item.review.interval),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOpen(AppLocalizations loc, _Reviewed open) {
    final textTheme = Theme.of(context).textTheme;
    final range = open.review.range;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppThemeTokens.spaceLg,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppIconButton(
            icon: LucideIcons.arrowLeft,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: _isSaving ? null : () => setState(() => _open = null),
          ),
        ),
        Text(
          _labelOf(loc, open.card.front),
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall,
        ),
        Text(
          _labelOf(loc, open.card.back),
          textAlign: TextAlign.center,
          style: textTheme.titleMedium,
        ),
        Text(
          _summary(loc, open.review),
          textAlign: TextAlign.center,
          style: textTheme.bodySmall,
        ),
        IntervalScale(
          min: range.minInterval,
          max: range.maxInterval,
          value: _interval,
          isDisabled: _isSaving,
          onChanged: (v) => setState(() => _interval = v),
          onCommit: ([v]) => _correct(v ?? _interval),
        ),
      ],
    );
  }

  static String _summary(AppLocalizations loc, RecentReview review) =>
      loc.recentReviewSummary(
        _ago(loc, review),
        formatCountdownLabel(loc, review.interval),
      );

  static String _ago(AppLocalizations loc, RecentReview review) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final seconds = now - review.reviewedAt;
    return formatCountdownLabel(loc, seconds < 0 ? 0 : seconds);
  }
}

/// The text of one side, null without any.
String? _textOf(List<CardSlot> side) {
  final texts = [
    for (final slot in side)
      for (final item in slot.items)
        if (item.type == 'text')
          WikiRubyMarkup.parse(item.value).composed.trim(),
  ]..removeWhere((text) => text.isEmpty);
  return texts.isEmpty ? null : texts.join(' · ');
}

/// The text of one side, or else the kinds of media on it.
String _labelOf(AppLocalizations loc, List<CardSlot> side) {
  if (_textOf(side) case final text?) return text;
  final types = {
    for (final slot in side)
      for (final item in slot.items) item.type,
  };
  final media = [
    if (types.contains('audio')) loc.addFactAttachAudio,
    if (types.contains('image')) loc.addFactAttachImage,
    if (types.contains('video')) loc.addFactAttachVideo,
  ];
  return media.isEmpty ? '—' : media.join(' · ');
}

/// The front on one line. A front without text cannot be told apart, so the
/// back follows.
String _titleOf(AppLocalizations loc, Card card) => [
  _labelOf(loc, card.front),
  if (_textOf(card.front) == null) ?_textOf(card.back),
].join(' · ');

/// A card of the lists, by its front only.
class _CardRow extends StatelessWidget {
  const _CardRow({
    required this.card,
    this.note,
    this.trailing,
    this.onTap,
    this.isDimmed = false,
  });

  final Card card;
  final String? note;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool isDimmed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      title: Text(
        _titleOf(AppLocalizations.of(context)!, card),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: isDimmed ? muted : theme.colorScheme.onSurface,
        ),
      ),
      subtitle: switch (note) {
        final note? => Text(
          note,
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        null => null,
      },
      trailing: trailing,
    );
  }
}

/// Loads its items once, with a retry when that fails.
class _LoadedList<T> extends StatefulWidget {
  const _LoadedList({
    required this.load,
    required this.hint,
    required this.empty,
    required this.itemBuilder,
    this.isShown,
  });

  final Future<List<T>> Function() load;
  final String hint;
  final String empty;
  final Widget Function(T item) itemBuilder;
  final bool Function(T item)? isShown;

  @override
  State<_LoadedList<T>> createState() => _LoadedListState<T>();
}

class _LoadedListState<T> extends State<_LoadedList<T>> {
  late Future<List<T>> _items = widget.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<T>>(
      future: _items,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final loc = AppLocalizations.of(context)!;
        if (snapshot.hasError) {
          return Center(
            child: Column(
              spacing: AppThemeTokens.spaceMd,
              children: [
                Text(loc.cardListLoadFailed),
                AppButton(
                  label: loc.retry,
                  onPressed: () => setState(() {
                    _items = widget.load();
                  }),
                  variant: AppButtonVariant.secondary,
                ),
              ],
            ),
          );
        }
        final items = [
          for (final item in snapshot.requireData)
            if (widget.isShown?.call(item) ?? true) item,
        ];
        if (items.isEmpty) return Center(child: Text(widget.empty));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.hint, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: AppThemeTokens.spaceSm),
            for (final (i, item) in items.indexed) ...[
              if (i > 0) const Divider(height: 1),
              widget.itemBuilder(item),
            ],
          ],
        );
      },
    );
  }
}
