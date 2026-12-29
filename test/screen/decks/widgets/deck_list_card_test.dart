import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/routers/routers.dart';
import 'package:retentio/widgets/qa_verified_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/core/network/network.dart';
import 'package:retentio/features/offline_learning/data/offline_package_downloader.dart';
import 'package:retentio/features/discovery/presentation/widgets/shared_catalog_deck_card.dart';
import 'package:retentio/models/catalog_deck.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/screen/deck/deck_widgets/contributions_inbox_sheet.dart';
import 'package:retentio/screen/deck/deck_widgets/shared_suggestions_sheet.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';
import 'package:retentio/screen/decks/bloc/deck_sharing_status_cubit.dart';
import 'package:retentio/screen/decks/widgets/badged_app_icon_button.dart';
import 'package:retentio/screen/decks/widgets/contribution_feedback_sheet.dart';
import 'package:retentio/screen/decks/widgets/deck_list_card.dart';
import 'package:retentio/services/apis/api_service.dart';
import 'package:retentio/theme/app_theme.dart';
import 'package:retentio/theme/theme_tokens.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_my_contributions_adapter.dart';
import '../../../helpers/test_wrapper.dart';

class _EmptyContributionsAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode({
        'code': 0,
        'msg': 'ok',
        'data': {'contributions': <Map<String, dynamic>>[]},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Answers the publish preview and the publish itself.
class _PublishAdapter implements HttpClientAdapter {
  int publishes = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final publishing = options.method == 'POST';
    if (publishing) publishes++;
    return ResponseBody.fromString(
      jsonEncode({
        'code': 0,
        'msg': 'ok',
        'data': publishing
            ? {'published_version': 3}
            : {'has_unpublished_changes': true},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Counts deck list refreshes without hitting the network.
class _CountingDeckListCubit extends DeckListCubit {
  int refreshes = 0;

  @override
  Future<void> onRefresh() async => refreshes++;

  int refreshesAfterStudy = 0;

  @override
  Future<void> refreshAfterStudy() async => refreshesAfterStudy++;
}

class _ProgressDownloader implements OfflinePackageDownloader {
  final progress = ValueNotifier<double?>(0.3);

  @override
  ValueListenable<double?> progressOf(String deckId) => progress;

  @override
  ValueListenable<bool> failedOf(String deckId) => ValueNotifier(false);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SuggestionsOnlyAdapter implements HttpClientAdapter {
  bool open = true;
  bool withContribution = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode({
        'code': 0,
        'msg': 'ok',
        'data': {
          if (options.path.endsWith('/shared-suggestions'))
            'items': [
              {
                'fact_id': 'f1',
                'label': 'Front',
                'aspect': 'audio',
                'kind': 'add',
                'before': {'audio': false},
                'after': {'audio': true},
              },
            ],
          if (options.path.endsWith('/accept')) 'accepted': [{}],
          'contributions': [
            if (open && options.path.endsWith('/contributions'))
              {
                'contribution_id': 'shared-s1',
                'type': 'shared_suggestion',
                'status': 'open',
              },
            if (withContribution && options.path.endsWith('/contributions'))
              {'contribution_id': 'c1', 'type': 'edit_fact', 'status': 'open'},
          ],
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Widget _wrapCard(Deck deck, {DeckSharingStatusCubit? cubit}) {
  return buildTestableWidgetWithoutProvider(
    BlocProvider(
      create: (_) => cubit ?? DeckSharingStatusCubit(),
      child: Scaffold(body: DeckListCard(deck: deck)),
    ),
  );
}

void main() {
  group('DeckListCard', () {
    testWidgets('shows two decimals when cumulative progress is below 1%', (
      tester,
    ) async {
      final deck = Deck.fromJson({
        'id': 'deck-test-1',
        'name': 'Tiny Progress',
        'stats': {
          'cards_count': 2387,
          'unseen_cards': 2381,
          'due_cards': 0,
          'facts_count': 10,
          'reviewed_cards': 6,
          'hidden_cards': 0,
          'new_cards_today': 0,
          'last_reviewed_at': 0,
        },
        'rate': 10,
        'min_interval': 60,
        'def_interval': 300,
        'max_interval': 86400,
        'owner': {'username': 'u', 'email': 'u@t.com'},
        'fields': ['Front', 'Back'],
      });

      await tester.pumpWidget(_wrapCard(deck));

      expect(find.text('6/2387 (0.25%)'), findsOneWidget);
    });

    testWidgets('reloads the list after returning from study', (tester) async {
      final list = _CountingDeckListCubit();
      addTearDown(list.close);
      final deck = Deck.fromJson({
        'id': 'd1',
        'name': 'N5',
        'fields': ['F'],
      });
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => MultiBlocProvider(
              providers: [
                BlocProvider<DeckListCubit>.value(value: list),
                BlocProvider(create: (_) => DeckSharingStatusCubit()),
              ],
              child: Scaffold(body: DeckListCard(deck: deck)),
            ),
          ),
          GoRoute(
            path: AppRoutes.study.path,
            builder: (_, _) => const Text('studying'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('N5'));
      await tester.pumpAndSettle();
      expect(find.text('studying'), findsOneWidget);
      expect(list.refreshesAfterStudy, 0);

      router.pop();
      await tester.pumpAndSettle();
      expect(list.refreshesAfterStudy, 1);
    });

    testWidgets('shows reviews done today and mastered cards', (tester) async {
      final deck = Deck.fromJson({
        'id': 'deck-test-cards',
        'name': 'Two-way',
        'stats': {
          'cards_count': 200,
          'facts_count': 100,
          'unseen_cards': 50,
          'remembered_cards': 70,
          'total_reviews': 900,
          'total_reviews_today': 12,
        },
        'owner': {'username': 'u', 'email': 'u@t.com'},
        'fields': ['Front', 'Back'],
      });

      await tester.pumpWidget(_wrapCard(deck));

      for (final (label, value) in [
        ('Reviewed Today', '12'),
        ('Mastered', '70'),
      ]) {
        final box = find.ancestor(
          of: find.text(label),
          matching: find.byType(Column),
        );
        expect(
          find.descendant(of: box.first, matching: find.text(value)),
          findsOneWidget,
        );
      }
      expect(find.text('900'), findsNothing);
      expect(find.text('Cards'), findsNothing);
      expect(find.text('Studied'), findsOneWidget);
      expect(find.textContaining('150/200'), findsOneWidget);
    });

    for (final (name, theme) in [
      ('dark', AppTheme.dark()),
      ('forest', AppTheme.sepia()),
    ]) {
      testWidgets('each count has its own readable color on $name', (
        tester,
      ) async {
        const labels = ['Reviewed Today', 'Due', 'Mastered'];
        final scheme = theme.colorScheme;

        Future<(List<Color>, List<Color>)> colors(int count) async {
          final deck = Deck.fromJson({
            'id': 'deck-colors',
            'name': 'Colors',
            'stats': {
              'cards_count': 200,
              'due_cards': count,
              'remembered_cards': count,
              'total_reviews_today': count,
            },
          });
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: BlocProvider(
                create: (_) => DeckSharingStatusCubit(),
                child: Scaffold(body: DeckListCard(deck: deck)),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final numbers = <Color>[];
          final fills = <Color>[];
          for (final label in labels) {
            final box = find
                .ancestor(
                  of: find.text(label),
                  matching: find.byType(Container),
                )
                .first;
            final number = find.descendant(
              of: box,
              matching: find.text('$count'),
            );
            numbers.add(tester.widget<Text>(number).style!.color!);
            final decoration = tester.widget<Container>(box).decoration!;
            fills.add((decoration as BoxDecoration).color!);
          }
          return (numbers, fills);
        }

        final (numbers, fills) = await colors(7);
        expect(numbers, [scheme.primary, scheme.error, scheme.secondary]);
        expect(fills.toSet(), hasLength(3));
        for (var i = 0; i < labels.length; i++) {
          for (final ink in [numbers[i], scheme.onSurfaceVariant]) {
            final a = ink.computeLuminance() + 0.05;
            final b = fills[i].computeLuminance() + 0.05;
            expect(a > b ? a / b : b / a, greaterThanOrEqualTo(4.5));
          }
        }

        // The studied bar has the color of the statistics bars.
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .valueColor!
              .value,
          AppThemeTokens.verified(theme.brightness),
        );

        final (zeroNumbers, zeroFills) = await colors(0);
        expect(zeroNumbers.toSet(), {scheme.onSurfaceVariant});
        expect(zeroFills.toSet(), hasLength(3));
      });
    }

    testWidgets('has the same border as a discovery card', (tester) async {
      Color border(Type card) {
        final ink = tester.widget<Ink>(
          find.descendant(of: find.byType(card), matching: find.byType(Ink)),
        );
        final decoration = ink.decoration! as BoxDecoration;
        return (decoration.border! as Border).top.color;
      }

      Widget catalogCard({required bool isImported}) =>
          buildTestableWidgetWithoutProvider(
            Scaffold(
              body: SharedCatalogDeckCard(
                deck: const CatalogDeck(
                  id: 'src-1',
                  name: 'N5',
                  owner: 'alice',
                  fields: ['A', 'B'],
                  publishedVersion: 1,
                  factCount: 3,
                  deckTagNames: [],
                ),
                isImported: isImported,
                isFavorite: false,
                onFavoriteToggle: () {},
                onTap: () {},
              ),
            ),
          );

      await tester.pumpWidget(
        _wrapCard(Deck.fromJson({'id': 'deck-border', 'name': 'N5'})),
      );
      final deckBorder = border(DeckListCard);

      await tester.pumpWidget(catalogCard(isImported: false));
      expect(border(SharedCatalogDeckCard), deckBorder);

      // Imported decks are tinted, at the same strength.
      await tester.pumpWidget(catalogCard(isImported: true));
      expect(border(SharedCatalogDeckCard), isNot(deckBorder));
      expect(border(SharedCatalogDeckCard).a, deckBorder.a);
    });

    testWidgets('never-published deck shows no publish or inbox icon', (
      tester,
    ) async {
      final deck = Deck.fromJson({
        'id': 'deck-private-1',
        'name': 'Private Deck',
        'stats': {
          'cards_count': 1,
          'unseen_cards': 1,
          'due_cards': 0,
          'facts_count': 1,
          'reviewed_cards': 0,
          'hidden_cards': 0,
          'new_cards_today': 0,
          'last_reviewed_at': 0,
        },
        'rate': 10,
        'min_interval': 60,
        'def_interval': 300,
        'max_interval': 86400,
        'owner': {'username': 'u', 'email': 'u@t.com'},
        'fields': ['Front', 'Back'],
      });

      // Even when flagged, a first publish stays in the deck menu.
      // _wrapCard's BlocProvider owns and closes the cubit.
      final cubit = DeckSharingStatusCubit()..markDirty(deck.id);
      await tester.pumpWidget(_wrapCard(deck, cubit: cubit));

      expect(find.byIcon(LucideIcons.share2), findsNothing);
      expect(find.byIcon(LucideIcons.inbox), findsNothing);
    });

    testWidgets('shows the QA badge only on fully verified decks', (
      tester,
    ) async {
      Deck deck({required bool verified}) => Deck.fromJson({
        'id': 'deck-qa-$verified',
        'name': 'QA Deck',
        'stats': <String, dynamic>{},
        'owner': {'username': 'u', 'email': 'u@t.com'},
        'fields': ['Front', 'Back'],
        'qa_verified': verified,
      });

      await tester.pumpWidget(_wrapCard(deck(verified: true)));
      expect(find.byType(QaVerifiedBadge), findsOneWidget);
      final nameLeft = tester.getTopLeft(find.text('QA Deck')).dx;
      final badgeLeft = tester.getTopLeft(find.byType(QaVerifiedBadge)).dx;
      expect(badgeLeft - nameLeft, lessThan(120));

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_wrapCard(deck(verified: false)));
      expect(find.byType(QaVerifiedBadge), findsNothing);
    });

    testWidgets(
      'shows check-updates refresh for imported decks with an update',
      (tester) async {
        final deck = Deck.fromJson({
          'id': 'deck-imported-1',
          'name': 'Imported Deck',
          'source_deck_id': 'source-123',
          'stats': {
            'cards_count': 10,
            'unseen_cards': 5,
            'due_cards': 2,
            'facts_count': 4,
            'reviewed_cards': 5,
            'hidden_cards': 0,
            'new_cards_today': 0,
            'last_reviewed_at': 0,
          },
          'rate': 30,
          'min_interval': 60,
          'def_interval': 300,
          'max_interval': 86400,
          'owner': {'username': 'u', 'email': 'u@t.com'},
          'fields': ['Front', 'Back'],
        });

        await tester.pumpWidget(_wrapCard(deck));

        expect(find.byTooltip('Publish Deck'), findsNothing);
        expect(find.byTooltip('Inbox'), findsNothing);
        // The sync button only shows once the original deck has an update.
        expect(find.byTooltip('Check updates'), findsNothing);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _wrapCard(deck, cubit: DeckSharingStatusCubit()..markDirty(deck.id)),
        );
        expect(find.byTooltip('Check updates'), findsOneWidget);
      },
    );

    testWidgets('shows no marker for decks that are available offline', (
      tester,
    ) async {
      final deck = Deck.fromJson({'id': 'deck-offline-1', 'name': 'Offline'});

      await tester.pumpWidget(_wrapCard(deck));
      expect(find.byTooltip('Available offline'), findsNothing);

      await tester.pumpWidget(
        buildTestableWidgetWithoutProvider(
          BlocProvider(
            create: (_) => DeckSharingStatusCubit(),
            child: Scaffold(
              body: DeckListCard(deck: deck, availableOffline: true),
            ),
          ),
        ),
      );
      expect(find.byTooltip('Available offline'), findsNothing);
      expect(find.byIcon(LucideIcons.circleCheck), findsNothing);
    });

    testWidgets('shows the download state of the deck', (tester) async {
      final deck = Deck.fromJson({'id': 'deck-dl', 'name': 'Downloading'});
      final downloader = _ProgressDownloader();

      await tester.pumpWidget(
        buildTestableWidgetWithoutProvider(
          BlocProvider(
            create: (_) => DeckSharingStatusCubit(),
            child: Scaffold(
              body: DeckListCard(deck: deck, downloader: downloader),
            ),
          ),
        ),
      );
      expect(find.byTooltip('Downloading for offline study…'), findsOneWidget);

      downloader.progress.value = null;
      await tester.pump();
      expect(find.byTooltip('Downloading for offline study…'), findsNothing);
    });

    testWidgets('shows the publish icon only for unpublished changes', (
      tester,
    ) async {
      final deck = Deck.fromJson({
        'id': 'deck-published-1',
        'name': 'Published Deck',
        'published_version': 2,
        'visibility': 'public',
        'stats': {
          'cards_count': 10,
          'unseen_cards': 5,
          'due_cards': 2,
          'facts_count': 4,
          'reviewed_cards': 5,
          'hidden_cards': 0,
          'new_cards_today': 0,
          'last_reviewed_at': 0,
        },
        'rate': 30,
        'min_interval': 60,
        'def_interval': 300,
        'max_interval': 86400,
        'owner': {'username': 'u', 'email': 'u@t.com'},
        'fields': ['Front', 'Back'],
      });

      final cubit = DeckSharingStatusCubit();
      await tester.pumpWidget(
        buildTestableWidgetWithoutProvider(
          BlocProvider.value(
            value: cubit,
            child: Scaffold(body: DeckListCard(deck: deck)),
          ),
        ),
      );

      // Up to date, no contributions: nothing to act on.
      expect(find.byTooltip('Publish Changes'), findsNothing);
      expect(find.byTooltip('Inbox'), findsNothing);

      cubit.markDirty(deck.id);
      await tester.pump();

      expect(find.byTooltip('Publish Changes'), findsOneWidget);
      expect(find.byTooltip('Inbox'), findsNothing);
      expect(find.byTooltip('Check updates'), findsNothing);
      await cubit.close();
    });

    testWidgets('publishing from the card clears the icon and reloads decks', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await ApiService.clearToken();
      networkDioClient.configure(
        baseUrl: 'http://localhost',
        options: BaseOptions(),
      );
      final adapter = _PublishAdapter();
      networkDioClient.dio.httpClientAdapter = adapter;

      final deck = Deck.fromJson({
        'id': 'deck-published-3',
        'name': 'Changed Deck',
        'published_version': 2,
        'fields': ['Front', 'Back'],
      });

      final status = DeckSharingStatusCubit()..markDirty(deck.id);
      final decks = _CountingDeckListCubit();
      addTearDown(status.close);
      addTearDown(decks.close);
      await tester.pumpWidget(
        buildTestableWidgetWithoutProvider(
          MultiBlocProvider(
            providers: [
              BlocProvider<DeckSharingStatusCubit>.value(value: status),
              BlocProvider<DeckListCubit>.value(value: decks),
            ],
            child: Scaffold(body: DeckListCard(deck: deck)),
          ),
        ),
      );
      final refreshesBefore = decks.refreshes;

      await tester.tap(find.byTooltip('Publish Changes'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Publish Changes'));
      await tester.pumpAndSettle();

      expect(adapter.publishes, 1);
      expect(status.state.shouldFlash(deck.id), isFalse);
      expect(decks.refreshes, refreshesBefore + 1);
      // Nothing left to publish, so the card icon is gone.
      expect(find.byTooltip('Publish Changes'), findsNothing);
    });

    testWidgets('badges contribution inbox when open contributions exist', (
      tester,
    ) async {
      final deck = Deck.fromJson({
        'id': 'deck-published-2',
        'name': 'Inbox Deck',
        'published_version': 1,
        'stats': {
          'cards_count': 1,
          'unseen_cards': 1,
          'due_cards': 0,
          'facts_count': 1,
          'reviewed_cards': 0,
          'hidden_cards': 0,
          'new_cards_today': 0,
          'last_reviewed_at': 0,
        },
        'rate': 10,
        'min_interval': 60,
        'def_interval': 300,
        'max_interval': 86400,
        'owner': {'username': 'u', 'email': 'u@t.com'},
        'fields': ['Front', 'Back'],
      });

      final cubit = DeckSharingStatusCubit()..markOpenContributions(deck.id);
      addTearDown(cubit.close);
      await tester.pumpWidget(
        buildTestableWidgetWithoutProvider(
          BlocProvider.value(
            value: cubit,
            child: Scaffold(body: DeckListCard(deck: deck)),
          ),
        ),
      );

      expect(
        find.byWidgetPredicate(
          (w) =>
              w is BadgedAppIconButton &&
              w.icon == LucideIcons.inbox &&
              w.showBadge,
        ),
        findsOneWidget,
      );
    });

    testWidgets('opens contributions inbox sheet from list card', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await ApiService.clearToken();
      networkDioClient.configure(
        baseUrl: 'http://localhost',
        options: BaseOptions(),
      );
      networkDioClient.dio.httpClientAdapter = _EmptyContributionsAdapter();

      final deck = Deck.fromJson({
        'id': 'deck-inbox-open',
        'name': 'Open Inbox',
        'published_version': 1,
        'stats': {
          'cards_count': 1,
          'unseen_cards': 1,
          'due_cards': 0,
          'facts_count': 1,
          'reviewed_cards': 0,
          'hidden_cards': 0,
          'new_cards_today': 0,
          'last_reviewed_at': 0,
        },
        'rate': 10,
        'min_interval': 60,
        'def_interval': 300,
        'max_interval': 86400,
        'owner': {'username': 'u', 'email': 'u@t.com'},
        'fields': ['Front', 'Back'],
      });

      final cubit = DeckSharingStatusCubit(isOnline: () async => true)
        ..markOpenContributions(deck.id);
      cubit.setDecks([deck]);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        buildTestableWidgetWithoutProvider(
          BlocProvider.value(
            value: cubit,
            child: Scaffold(body: DeckListCard(deck: deck)),
          ),
        ),
      );

      await tester.tap(find.byTooltip('Inbox'));
      await tester.pumpAndSettle();

      expect(find.text('No open contributions'), findsOneWidget);
      final inbox = tester.widget<ContributionsInboxSheet>(
        find.byType(ContributionsInboxSheet),
      );
      expect(inbox.fields, ['Front', 'Back']);

      // Dismiss sheet (barrier tap) so onPressed awaits refresh.
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();

      expect(cubit.state.hasOpenContributions(deck.id), isFalse);
      expect(find.byTooltip('Inbox'), findsNothing);
    });

    testWidgets('a suggestions badge opens the suggestions sheet', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await ApiService.clearToken();
      networkDioClient.configure(
        baseUrl: 'http://localhost',
        options: BaseOptions(),
      );
      final adapter = _SuggestionsOnlyAdapter();
      networkDioClient.dio.httpClientAdapter = adapter;
      final deck = Deck.fromJson({
        'id': 's1',
        'name': 'Suggested',
        'published_version': 1,
        'fields': ['Front', 'Back'],
      });
      final cubit = DeckSharingStatusCubit(isOnline: () async => true)
        ..setDecks([deck]);
      addTearDown(cubit.close);
      await tester.runAsync(cubit.refresh);
      final decks = _CountingDeckListCubit();
      addTearDown(decks.close);

      await tester.pumpWidget(
        buildTestableWidgetWithoutProvider(
          MultiBlocProvider(
            providers: [
              BlocProvider<DeckSharingStatusCubit>.value(value: cubit),
              BlocProvider<DeckListCubit>.value(value: decks),
            ],
            child: Scaffold(body: DeckListCard(deck: deck)),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Inbox'));
      await tester.pumpAndSettle();
      expect(find.byType(SharedSuggestionsSheet), findsOneWidget);

      final refreshesBefore = decks.refreshes;
      adapter.open = false;
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();

      // Nothing was accepted, so the deck list is not reloaded.
      expect(decks.refreshes, refreshesBefore);
      expect(find.byTooltip('Inbox'), findsNothing);
    });

    testWidgets('accepting from the suggestions badge reloads the list', (
      tester,
    ) async {
      // Tall enough to show the Accept button.
      tester.view.physicalSize = const Size(800, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await ApiService.clearToken();
      networkDioClient.configure(
        baseUrl: 'http://localhost',
        options: BaseOptions(),
      );
      final adapter = _SuggestionsOnlyAdapter();
      networkDioClient.dio.httpClientAdapter = adapter;
      final deck = Deck.fromJson({
        'id': 's1',
        'name': 'Suggested',
        'published_version': 1,
        'fields': ['Front', 'Back'],
      });
      final cubit = DeckSharingStatusCubit(isOnline: () async => true)
        ..setDecks([deck]);
      addTearDown(cubit.close);
      await tester.runAsync(cubit.refresh);
      final decks = _CountingDeckListCubit();
      addTearDown(decks.close);

      await tester.pumpWidget(
        buildTestableWidgetWithoutProvider(
          MultiBlocProvider(
            providers: [
              BlocProvider<DeckSharingStatusCubit>.value(value: cubit),
              BlocProvider<DeckListCubit>.value(value: decks),
            ],
            child: Scaffold(body: DeckListCard(deck: deck)),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Inbox'));
      await tester.pumpAndSettle();
      expect(find.byType(SharedSuggestionsSheet), findsOneWidget);

      final refreshesBefore = decks.refreshes;
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();
      AppToast.dismiss();
      await tester.pump();
      adapter.open = false;
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();

      expect(decks.refreshes, refreshesBefore + 1);
      expect(find.byTooltip('Inbox'), findsNothing);
    });

    testWidgets('one inbox icon opens one screen with both sections', (
      tester,
    ) async {
      await ApiService.clearToken();
      networkDioClient.configure(
        baseUrl: 'http://localhost',
        options: BaseOptions(),
      );
      final adapter = _SuggestionsOnlyAdapter()..withContribution = true;
      networkDioClient.dio.httpClientAdapter = adapter;
      final deck = Deck.fromJson({
        'id': 's1',
        'name': 'Both',
        'published_version': 1,
        'fields': ['Front', 'Back'],
      });
      final cubit = DeckSharingStatusCubit(isOnline: () async => true)
        ..setDecks([deck]);
      addTearDown(cubit.close);
      await tester.runAsync(cubit.refresh);

      await tester.pumpWidget(
        buildTestableWidgetWithoutProvider(
          BlocProvider.value(
            value: cubit,
            child: Scaffold(body: DeckListCard(deck: deck)),
          ),
        ),
      );
      expect(find.byIcon(LucideIcons.inbox), findsOneWidget);

      await tester.tap(find.byIcon(LucideIcons.inbox));
      await tester.pumpAndSettle();

      expect(find.byType(SharedSuggestionsSheet), findsOneWidget);
      expect(find.byType(ContributionsInboxSheet), findsOneWidget);
      expect(find.text('Verified matches'), findsOneWidget);
      expect(find.text('From learners'), findsOneWidget);
    });

    testWidgets('an imported deck shows its contributions box only for news', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await ApiService.clearToken();
      networkDioClient.configure(
        baseUrl: 'http://localhost',
        options: BaseOptions(),
      );
      final adapter = FakeMyContributionsAdapter(
        mine: {
          'outcomes': [outcomeJson(id: 'a', preview: '猫', at: 'T1')],
          'unseen': 1,
          'unseen_by_deck': {'src-1': 1},
        },
      );
      networkDioClient.dio.httpClientAdapter = adapter;
      final deck = Deck.fromJson({
        'id': 'imp-1',
        'name': 'Imported',
        'source_deck_id': 'src-1',
        'stats': <String, dynamic>{},
        'rate': 10,
        'fields': ['Front'],
        'owner': {'username': 'u', 'email': 'u@t.com'},
      });
      final cubit = DeckSharingStatusCubit(isOnline: () async => true);
      cubit.setDecks([deck]);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        buildTestableWidgetWithoutProvider(
          BlocProvider.value(
            value: cubit,
            child: Scaffold(body: DeckListCard(deck: deck)),
          ),
        ),
      );
      expect(find.byTooltip('Inbox'), findsNothing);

      await tester.runAsync(cubit.refresh);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Inbox'));
      await tester.pumpAndSettle();

      expect(find.byType(ContributionFeedbackSheet), findsOneWidget);
      expect(find.textContaining('猫'), findsOneWidget);
      expect(adapter.seenDeckIds, ['src-1']);

      adapter.mine = {'outcomes': <Object>[], 'unseen': 0};
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();

      expect(cubit.state.hasContributionFeedback(deck.id), isFalse);
      expect(find.byTooltip('Inbox'), findsNothing);
    });

    testWidgets('a stuck seen mark delays the badge refresh only briefly', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await ApiService.clearToken();
      networkDioClient.configure(
        baseUrl: 'http://localhost',
        options: BaseOptions(),
      );
      final hold = Completer<void>();
      final adapter = FakeMyContributionsAdapter(
        mine: {
          'outcomes': [outcomeJson(id: 'a', at: 'T1')],
          'unseen': 1,
          'unseen_by_deck': {'src-1': 1},
        },
      )..seenHold = hold.future;
      networkDioClient.dio.httpClientAdapter = adapter;
      final deck = Deck.fromJson({
        'id': 'imp-2',
        'name': 'Imported',
        'source_deck_id': 'src-1',
        'stats': <String, dynamic>{},
        'rate': 10,
        'fields': ['Front'],
        'owner': {'username': 'u', 'email': 'u@t.com'},
      });
      final cubit = DeckSharingStatusCubit(isOnline: () async => true);
      cubit.setDecks([deck]);
      addTearDown(cubit.close);
      await tester.pumpWidget(
        buildTestableWidgetWithoutProvider(
          BlocProvider.value(
            value: cubit,
            child: Scaffold(body: DeckListCard(deck: deck)),
          ),
        ),
      );
      await tester.runAsync(cubit.refresh);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Inbox'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      adapter.mine = {'outcomes': <Object>[], 'unseen': 0};
      await tester.tapAt(const Offset(8, 8));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(cubit.state.hasContributionFeedback(deck.id), isFalse);
      hold.complete();
      await tester.pumpAndSettle();
    });
  });
}
