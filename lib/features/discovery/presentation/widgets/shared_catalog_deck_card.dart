import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/catalog_deck.dart';
import 'package:retentio/screen/decks/deck_text_styles.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/widgets/app_icon_button.dart';
import 'package:retentio/widgets/qa_verified_badge.dart';

/// 社区共享卡组列表卡片（v2 — 4行固定骨架，无语言方向）。
///
/// 行结构：
///   ① [已导入/已下架?] 标题               [♡]
///   ② {N}词 · {相对时间}
///   ③ @{owner}
///   ④ 标签行 OR 描述兜底（可选）   chevron ›
class SharedCatalogDeckCard extends StatelessWidget {
  const SharedCatalogDeckCard({
    super.key,
    required this.deck,
    required this.isFavorite,
    required this.onFavoriteToggle,
    required this.onTap,
    this.isImported = false,
    this.isUnavailable = false,
  });

  final CatalogDeck deck;
  final bool isFavorite;

  /// 用户已导入该卡组。
  final bool isImported;

  /// 收藏筛选专用：卡组已从 catalog 下架（404）。
  final bool isUnavailable;

  final VoidCallback onFavoriteToggle;
  final VoidCallback onTap;

  // ── helpers ──────────────────────────────────────────────────────────────

  String _relativeTime(AppLocalizations loc) {
    final dt = deck.publishedAt;
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inDays >= 365) {
      return loc.discoveryYearsAgo((diff.inDays / 365).floor());
    }
    if (diff.inDays >= 30) {
      return loc.discoveryMonthsAgo((diff.inDays / 30).floor());
    }
    if (diff.inDays >= 1) return loc.discoveryDaysAgo(diff.inDays);
    if (diff.inHours >= 1) return loc.discoveryHoursAgo(diff.inHours);
    return loc.discoveryJustNow;
  }

  // ── build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final time = _relativeTime(loc);
    final mutedColor = isUnavailable
        ? scheme.onSurface.withValues(alpha: 0.65)
        : scheme.onSurfaceVariant;

    return Semantics(
      label: loc.discoveryCardSemantics(
        deck.name,
        loc.discoveryDetailFactCount(deck.cardTotal),
        deck.ownerName,
      ),
      button: true,
      child: InkWell(
        onTap: isUnavailable ? null : onTap,
        borderRadius: AppThemeTokens.borderRadiusXl,
        splashColor: scheme.primary.withValues(alpha: 0.07),
        highlightColor: scheme.primary.withValues(alpha: 0.05),
        splashFactory: InkRipple.splashFactory,
        child: Ink(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          decoration: BoxDecoration(
            borderRadius: AppThemeTokens.borderRadiusXl,
            color: scheme.surfaceContainerHighest,
            border: Border.all(
              color: (isImported ? scheme.primary : scheme.outline).withValues(
                alpha: AppThemeTokens.deckCardBorderAlpha,
              ),
              width: AppThemeTokens.borderWidthHairline,
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Row ①: badge + title + favorite ──────────────────────────
              Row(
                children: [
                  if (isImported || isUnavailable) ...[
                    _StatusBadge(
                      label: isUnavailable
                          ? loc.discoveryDeckUnavailable
                          : loc.discoveryImported,
                      semanticsLabel: isUnavailable
                          ? loc.discoveryUnavailableBadgeSemantics
                          : loc.discoveryImportedBadgeSemantics,
                      isImported: isImported,
                      scheme: scheme,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            deck.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DeckTextStyles.deckTitle(theme)?.copyWith(
                              color: isUnavailable
                                  ? scheme.onSurface.withValues(alpha: 0.65)
                                  : null,
                            ),
                          ),
                        ),
                        if (deck.qaVerified) ...[
                          const SizedBox(width: 4),
                          const QaVerifiedBadge(size: 22),
                        ],
                      ],
                    ),
                  ),
                  _FavoriteButton(
                    // Keeps the animation with its deck when the list changes.
                    key: ValueKey(deck.id),
                    isFavorite: isFavorite,
                    onToggle: onFavoriteToggle,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // ── Row ②: fact count · relative time ────────────────────────
              Text(
                [
                  loc.discoveryDetailFactCount(deck.cardTotal),
                  if (time.isNotEmpty) time,
                ].join(' · '),
                style: theme.textTheme.labelMedium?.copyWith(color: mutedColor),
              ),
              const SizedBox(height: 3),
              // ── Row ③: @owner ─────────────────────────────────────────────
              Text(
                deck.ownerLabel,
                style: theme.textTheme.labelMedium?.copyWith(color: mutedColor),
              ),
              // ── Row ④ (optional): tags / description / chevron ───────────
              if (deck.deckTagNames.isNotEmpty) ...[
                const SizedBox(height: 8),
                _BottomRow(
                  tagNames: deck.deckTagNames,
                  mutedColor: mutedColor,
                  scheme: scheme,
                  theme: theme,
                ),
              ] else if ((deck.description ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        deck.description!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: mutedColor,
                        ),
                      ),
                    ),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Private helpers
// ─────────────────────────────────────────────────────────────────────────────

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.semanticsLabel,
    required this.isImported,
    required this.scheme,
  });

  final String label;
  final String semanticsLabel;
  final bool isImported;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final bg = isImported
        ? scheme.primaryContainer
        : scheme.outline.withValues(alpha: 0.14);
    final fg = isImported ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;

    return Semantics(
      label: semanticsLabel,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppThemeTokens.borderRadiusPill,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w500,
            color: fg,
            height: 1.4,
          ),
        ),
      ),
    );
  }
}

class _BottomRow extends StatelessWidget {
  const _BottomRow({
    required this.tagNames,
    required this.mutedColor,
    required this.scheme,
    required this.theme,
  });

  static const int _maxVisible = 2;

  final List<String> tagNames;
  final Color mutedColor;
  final ColorScheme scheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final visible = tagNames.take(_maxVisible).toList();
    final overflow = tagNames.length - _maxVisible;

    return Row(
      children: [
        ...visible.map(
          (name) => Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _StringTagChip(name: name, scheme: scheme, theme: theme),
          ),
        ),
        if (overflow > 0) ...[
          Text(
            '+$overflow',
            style: theme.textTheme.labelSmall?.copyWith(color: mutedColor),
          ),
        ],
        const Spacer(),
        Icon(
          LucideIcons.chevronRight,
          size: 14,
          color: scheme.onSurfaceVariant,
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

class _StringTagChip extends StatelessWidget {
  const _StringTagChip({
    required this.name,
    required this.scheme,
    required this.theme,
  });

  final String name;
  final ColorScheme scheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: AppThemeTokens.borderRadiusPill,
      ),
      child: Text(
        name,
        style: theme.textTheme.labelMedium?.copyWith(
          color: scheme.onSecondaryContainer,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Heart that gives a small pop when the deck becomes a favorite.
class _FavoriteButton extends StatefulWidget {
  const _FavoriteButton({
    super.key,
    required this.isFavorite,
    required this.onToggle,
  });

  final bool isFavorite;
  final VoidCallback onToggle;

  @override
  State<_FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<_FavoriteButton>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  );
  late final _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.4,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.4,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 60,
    ),
  ]).animate(_controller);

  @override
  void didUpdateWidget(_FavoriteButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isFavorite &&
        !oldWidget.isFavorite &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return ScaleTransition(
      scale: _scale,
      child: AppIconButton(
        variant: AppIconButtonVariant.subtle,
        icon: LucideIcons.heart,
        color: widget.isFavorite
            ? scheme.error
            : scheme.onSurface.withValues(alpha: 0.5),
        tooltip: widget.isFavorite
            ? loc.discoveryUnfavorite
            : loc.discoveryFavorite,
        onPressed: widget.onToggle,
        size: 18,
      ),
    );
  }
}
