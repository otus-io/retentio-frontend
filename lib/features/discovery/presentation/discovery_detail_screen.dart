import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/features/auth/presentation/bloc/auth_bloc.dart'
    as feature_auth;
import 'package:retentio/features/auth/presentation/bloc/auth_state.dart';
import 'package:retentio/features/discovery/bloc/discovery_detail_cubit.dart';
import 'package:retentio/features/discovery/data/discovery_favorites_repository.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/models/catalog_deck.dart';
import 'package:retentio/providers/main_tab_provider.dart';
import 'package:retentio/routers/routers.dart';
import 'package:retentio/services/apis/deck_service.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/utils/contribution_kinds.dart';
import 'package:retentio/utils/deck_share_link.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/app_icon_button.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:retentio/core/di/app_service_locator.dart';
import 'package:retentio/widgets/qa_verified_badge.dart';

class DiscoveryDetailScreen extends StatefulWidget {
  const DiscoveryDetailScreen({super.key, required this.sourceDeckId});

  final String sourceDeckId;

  @override
  State<DiscoveryDetailScreen> createState() => _DiscoveryDetailScreenState();
}

class _DiscoveryDetailScreenState extends State<DiscoveryDetailScreen> {
  late final DiscoveryDetailCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = DiscoveryDetailCubit(
      favoritesRepository: DiscoveryFavoritesRepository(),
    );
    _cubit.load(widget.sourceDeckId);
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  bool get _isLoggedIn {
    if (!sl.isRegistered<feature_auth.AuthBloc>()) return false;
    return sl<feature_auth.AuthBloc>().state.status == AuthStatus.authenticated;
  }

  Future<void> _onImportTap(AppLocalizations loc) async {
    if (!_isLoggedIn) {
      final goToLogin = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(loc.discoveryLoginRequiredTitle),
          content: Text(loc.discoveryLoginToImport),
          actions: [
            AppButton(
              label: loc.cancel,
              onPressed: () => Navigator.of(dialogContext).pop(false),
              variant: AppButtonVariant.ghost,
            ),
            AppButton(
              label: loc.login,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        ),
      );
      if (goToLogin != true || !mounted) return;
      final deckPath = AppRoutes.discoveryDetail.path.replaceFirst(
        ':id',
        widget.sourceDeckId,
      );
      context.push(
        Uri(
          path: AppRoutes.login.path,
          queryParameters: {'from': deckPath},
        ).toString(),
      );
      return;
    }
    _cubit.importDeck();
  }

  void _backToDiscoveryTab() {
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(selectedTabIndexProvider.notifier).setIndex(1);
    context.go(AppRoutes.main.path);
  }

  void _showImportSuccess(BuildContext context, AppLocalizations loc) {
    AppToast.success(context, loc.discoveryImportSuccess);
    // Refresh deck list immediately so it's up-to-date when user navigates back.
    final container = ProviderScope.containerOf(context, listen: false);
    container.read(deckListRefreshSignalProvider.notifier).increment();
  }

  Future<void> _goToImportedDeckStudy() async {
    final importResult = _cubit.state.importResult;
    if (!mounted) return;

    final container = ProviderScope.containerOf(context, listen: false);
    container.read(selectedTabIndexProvider.notifier).setIndex(0);

    if (importResult != null) {
      try {
        final deck = await DeckService.of.getDeckDetail(importResult.id);
        if (!mounted) return;
        context.push(AppRoutes.study.path, extra: {'deck': deck});
        return;
      } catch (_) {
        // Fall through to deck list on error.
      }
    }

    if (!mounted) return;
    context.go(AppRoutes.main.path);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return BlocProvider<DiscoveryDetailCubit>.value(
      value: _cubit,
      child: BlocListener<DiscoveryDetailCubit, DiscoveryDetailState>(
        listenWhen: (prev, curr) =>
            prev.importStatus != curr.importStatus &&
            curr.importStatus == ImportStatus.imported,
        listener: (context, state) => _showImportSuccess(context, loc),
        child: Scaffold(
          appBar: AppBar(
            scrolledUnderElevation: 0,
            leading: context.canPop()
                ? null
                : BackButton(onPressed: _backToDiscoveryTab),
            actions: [
              Builder(
                builder: (buttonContext) => AppIconButton(
                  icon: LucideIcons.share2,
                  tooltip: loc.shareDeckLink,
                  onPressed: () =>
                      shareDeckLink(buttonContext, widget.sourceDeckId),
                ),
              ),
              BlocBuilder<DiscoveryDetailCubit, DiscoveryDetailState>(
                buildWhen: (p, c) => p.isFavorite != c.isFavorite,
                builder: (context, state) {
                  return AppIconButton(
                    icon: LucideIcons.heart,
                    color: state.isFavorite
                        ? scheme.error
                        : scheme.onSurface.withValues(alpha: 0.4),
                    tooltip: state.isFavorite
                        ? loc.discoveryUnfavorite
                        : loc.discoveryFavorite,
                    onPressed: _cubit.toggleFavorite,
                  );
                },
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: BlocBuilder<DiscoveryDetailCubit, DiscoveryDetailState>(
            builder: (context, state) {
              if (state.isLoading) {
                return Center(
                  child: CircularProgressIndicator(color: scheme.primary),
                );
              }

              if (state.error != null || state.deck == null) {
                return _ErrorView(
                  message: ApiErrorMessages.resolve(
                    state.error,
                    loc,
                    offline: (l) => l.discoveryOffline,
                  ),
                  onRetry: () => _cubit.load(widget.sourceDeckId),
                  loc: loc,
                  scheme: scheme,
                );
              }

              return _DetailBody(
                deck: state.deck!,
                importState: state,
                loc: loc,
                theme: theme,
                scheme: scheme,
                onImportTap: () => _onImportTap(loc),
                onGoStudy: _goToImportedDeckStudy,
              );
            },
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _DetailBody extends StatelessWidget {
  const _DetailBody({
    required this.deck,
    required this.importState,
    required this.loc,
    required this.theme,
    required this.scheme,
    required this.onImportTap,
    required this.onGoStudy,
  });

  final CatalogDeck deck;
  final DiscoveryDetailState importState;
  final AppLocalizations loc;
  final ThemeData theme;
  final ColorScheme scheme;
  final VoidCallback onImportTap;
  final Future<void> Function() onGoStudy;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 标题
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        deck.name,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (deck.qaVerified) ...[
                      const SizedBox(width: 6),
                      const QaVerifiedBadge(size: 28),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                // 作者
                Row(
                  children: [
                    Icon(
                      LucideIcons.user,
                      size: 14,
                      color: scheme.onSurface.withValues(alpha: 0.5),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        deck.ownerLabel,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // 统计行
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _MetaChip(
                      icon: LucideIcons.layersPlus,
                      label: loc.discoveryDetailFactCount(deck.cardTotal),
                      scheme: scheme,
                      theme: theme,
                    ),
                    _MetaChip(
                      icon: LucideIcons.download,
                      label: loc.discoveryDetailImportCount(deck.importCount),
                      scheme: scheme,
                      theme: theme,
                    ),
                    if (deck.contributorCount > 0)
                      _MetaChip(
                        icon: LucideIcons.users,
                        label: loc.discoveryDetailContributorCount(
                          deck.contributorCount,
                        ),
                        scheme: scheme,
                        theme: theme,
                      ),
                    _MetaChip(
                      icon: LucideIcons.clock,
                      label: deck.publishedAt != null
                          ? _formatDate(deck.publishedAt!)
                          : '—',
                      scheme: scheme,
                      theme: theme,
                    ),
                    _MetaChip(
                      icon: LucideIcons.globe,
                      label: 'v${deck.publishedVersion}',
                      scheme: scheme,
                      theme: theme,
                    ),
                  ],
                ),
                if (deck.fields.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _SectionLabel(
                    label: loc.discoveryDetailFields,
                    theme: theme,
                    scheme: scheme,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: deck.fields
                        .map(
                          (f) =>
                              _FieldPill(name: f, scheme: scheme, theme: theme),
                        )
                        .toList(),
                  ),
                ],
                if (deck.deckTagNames.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _SectionLabel(label: loc.tags, theme: theme, scheme: scheme),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: deck.deckTagNames
                        .map(
                          (t) =>
                              _TagPill(name: t, scheme: scheme, theme: theme),
                        )
                        .toList(),
                  ),
                ],
                if ((deck.description ?? '').isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _SectionLabel(
                    label: loc.discoveryDetailDescription,
                    theme: theme,
                    scheme: scheme,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    deck.description!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.75),
                      height: 1.6,
                    ),
                  ),
                ],
                if (deck.contributors.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _SectionLabel(
                    label: loc.discoveryContributorsTitle,
                    theme: theme,
                    scheme: scheme,
                  ),
                  const SizedBox(height: 8),
                  _ContributorsSection(deck: deck),
                ],
              ],
            ),
          ),
        ),
        // ── 底部主按钮 ───────────────────────────────────────────────────────
        _BottomAction(
          importState: importState,
          loc: loc,
          scheme: scheme,
          theme: theme,
          onImportTap: onImportTap,
          onGoStudy: onGoStudy,
        ),
      ],
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}'
        '-${dt.day.toString().padLeft(2, '0')}';
  }
}

// ── Bottom action bar ─────────────────────────────────────────────────────────

class _BottomAction extends StatelessWidget {
  const _BottomAction({
    required this.importState,
    required this.loc,
    required this.scheme,
    required this.theme,
    required this.onImportTap,
    required this.onGoStudy,
  });

  final DiscoveryDetailState importState;
  final AppLocalizations loc;
  final ColorScheme scheme;
  final ThemeData theme;
  final VoidCallback onImportTap;
  final VoidCallback onGoStudy;

  @override
  Widget build(BuildContext context) {
    final isImported = importState.importStatus == ImportStatus.imported;
    final isImporting = importState.importStatus == ImportStatus.importing;

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          top: BorderSide(
            color: scheme.outline.withValues(alpha: 0.15),
            width: 1,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (importState.importError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _errorText(importState.importError!, loc),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.error,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          AppButton(
            label: isImported
                ? loc.discoveryGoStudy
                : isImporting
                ? loc.discoveryImporting
                : loc.discoveryImport,
            isLoading: isImporting,
            fullWidth: true,
            onPressed: isImporting
                ? null
                : isImported
                ? () => onGoStudy()
                : onImportTap,
          ),
        ],
      ),
    );
  }

  String _errorText(String error, AppLocalizations loc) {
    return ApiErrorMessages.resolve(
      error,
      loc,
      offline: (l) => l.discoveryOffline,
    );
  }
}

// ── Small reusable widgets ────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.label,
    required this.theme,
    required this.scheme,
  });

  final String label;
  final ThemeData theme;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: theme.textTheme.labelMedium?.copyWith(
        color: scheme.onSurface.withValues(alpha: 0.5),
        letterSpacing: 0.4,
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.label,
    required this.scheme,
    required this.theme,
  });

  final IconData icon;
  final String label;
  final ColorScheme scheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: AppThemeTokens.borderRadiusSm,
        border: Border.all(
          color: scheme.outline.withValues(alpha: 0.18),
          width: AppThemeTokens.borderWidthHairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: scheme.onSurface.withValues(alpha: 0.5)),
          const SizedBox(width: 5),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldPill extends StatelessWidget {
  const _FieldPill({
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.6),
        borderRadius: AppThemeTokens.borderRadiusPill,
      ),
      child: Text(
        name,
        style: theme.textTheme.labelMedium?.copyWith(
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: AppThemeTokens.borderRadiusPill,
      ),
      child: Text(
        name,
        style: theme.textTheme.labelMedium?.copyWith(
          color: scheme.onSecondaryContainer,
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.onRetry,
    required this.loc,
    required this.scheme,
  });

  final String message;
  final VoidCallback onRetry;
  final AppLocalizations loc;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.triangleAlert, size: 48, color: scheme.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            AppButton(label: loc.discoveryRetry, onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}

/// Credits importers whose contributions the author accepted, with what each
/// contributed. Shows the top few until expanded.
class _ContributorsSection extends StatefulWidget {
  const _ContributorsSection({required this.deck});

  final CatalogDeck deck;

  @override
  State<_ContributorsSection> createState() => _ContributorsSectionState();
}

class _ContributorsSectionState extends State<_ContributorsSection> {
  static const _collapsedCount = 3;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final deck = widget.deck;
    final names = deck.contributors;
    final shown = _expanded ? names : names.take(_collapsedCount).toList();
    final unlisted = deck.contributorCount - names.length;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurface.withValues(alpha: 0.65),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final name in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: deck.contributorLabel(name),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_kindsLine(loc, deck.contributorCounts[name])
                      case final kinds?)
                    TextSpan(text: '  $kinds', style: muted),
                ],
              ),
            ),
          ),
        if (shown.length == names.length && unlisted > 0)
          Text(loc.discoveryContributorsOthers(unlisted), style: muted),
        if (!_expanded && names.length > _collapsedCount)
          AppButton(
            label: loc.discoveryContributorsShowAll,
            size: AppButtonSize.sm,
            variant: AppButtonVariant.ghost,
            onPressed: () => setState(() => _expanded = true),
          ),
      ],
    );
  }

  /// "New clips 2 · Text edits 1"; `null` when nothing beyond the total is
  /// known.
  static String? _kindsLine(AppLocalizations loc, Map<String, int>? counts) {
    if (counts == null) return null;
    final parts = [
      for (final kind in contributionKindOrder)
        if (kind != 'total' && counts[kind] != null)
          '${contributionKindLabel(loc, kind)} ${counts[kind]}',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}
