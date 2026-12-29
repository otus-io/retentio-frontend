import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:retentio/features/contributions/pending_contributions_store.dart';
import 'package:retentio/features/deck_study/domain/repositories/deck_study_repository.dart';
import 'package:retentio/features/tags/tag_manager_cubit.dart';
import 'package:retentio/features/tags/widgets/tag_chip.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/deck/card_widgets/card_audio.dart';
import 'package:retentio/screen/deck/bloc/fact_submit_guard_cubit.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/fact_add_composer/entry_row.dart';
import 'package:retentio/screen/deck/fact_widgets/fact_edit.dart';
import 'package:retentio/screen/deck/providers/deck_scope.dart';
import 'package:retentio/screen/decks/bloc/deck_create_cubit.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/app_toast.dart';

import '../../helpers/card_test_samples.dart';
import '../../helpers/connectivity_mock.dart';
import '../../helpers/fake_deck_study_bloc.dart';
import '../../helpers/fake_fact_api_interceptor.dart';
import '../../helpers/test_wrapper.dart';

void main() {
  group('FactEdit', () {
    testWidgets('loads fact and saves edits', (tester) async {
      await setupTestEnvironment();
      final interceptor = attachFakeFactApiInterceptor();
      var saved = false;
      final harness = FakeDeckStudyBlocHarness(
        deckId: sampleDeck().id,
        loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
      );
      addTearDown(() async {
        detachFakeFactApiInterceptor(interceptor);
        await harness.dispose();
        tearDownTestEnvironment();
      });

      final router = GoRouter(
        initialLocation: '/base',
        routes: [
          GoRoute(
            path: '/base',
            builder: (_, _) => const Scaffold(body: Text('base')),
          ),
          GoRoute(
            path: '/edit',
            builder: (_, _) => Scaffold(
              body: FactEdit(
                deck: sampleDeck(),
                factId: 'fact-test-1',
                onTagsSaved: () => fail('no tag changed'),
                onSaved: () async {
                  saved = true;
                },
              ),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentDeckProvider.overrideWithValue(sampleDeck()),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
          child: BlocProvider(
            create: (_) => DeckCreateCubit(
              name: '',
              rate: kDeckEditorRateDefault,
              deckId: '',
              cardType: DeckCardType.add,
            ),
            child: MaterialApp.router(
              locale: const Locale('en'),
              supportedLocales: const [
                Locale('en'),
                Locale('zh'),
                Locale('ja'),
              ],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              theme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: Colors.blue,
                  brightness: Brightness.light,
                ),
              ),
              routerConfig: router,
            ),
          ),
        ),
      );

      router.push('/edit');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(find.text('Front'), findsOneWidget);
      // Full-strength outline: a faded one is too faint to see.
      for (final row in tester.widgetList<AddFactEntryRow>(
        find.byType(AddFactEntryRow),
      )) {
        expect(row.outlineColor, row.theme.colorScheme.outline);
      }
      expect(
        find.text('Your edit will be sent to the author for review.'),
        findsNothing,
      );
      expect(find.text('Back'), findsOneWidget);
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);

      final alphaField = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'Alpha',
      );
      expect(alphaField, findsOneWidget);
      await tester.enterText(alphaField, 'Alpha updated');
      await tester.pump();

      final saveButton = find.byType(AppButton);
      expect(saveButton, findsOneWidget);
      await tester.tap(saveButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(interceptor.patchFactCount, 1);
      expect(saved, isTrue);
    });

    testWidgets('offline shows a network message and skips the API', (
      tester,
    ) async {
      await setupTestEnvironment();
      ConnectivityMock.interfaces = const ['none'];
      final interceptor = attachFakeFactApiInterceptor();
      final harness = FakeDeckStudyBlocHarness(
        deckId: sampleDeck().id,
        loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
      );
      addTearDown(() async {
        AppToast.dismiss();
        detachFakeFactApiInterceptor(interceptor);
        await harness.dispose();
        tearDownTestEnvironment();
      });

      final router = GoRouter(
        initialLocation: '/base',
        routes: [
          GoRoute(
            path: '/base',
            builder: (_, _) => const Scaffold(body: Text('base')),
          ),
          GoRoute(
            path: '/edit',
            builder: (_, _) => Scaffold(
              body: FactEdit(
                deck: sampleDeck(),
                factId: 'fact-test-1',
                onSaved: () async {},
              ),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentDeckProvider.overrideWithValue(sampleDeck()),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
          child: MaterialApp.router(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: router,
          ),
        ),
      );

      router.push('/edit');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      final alphaField = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'Alpha',
      );
      await tester.enterText(alphaField, 'Alpha offline');
      await tester.pump();
      await tester.tap(find.byType(AppButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(interceptor.patchFactCount, 0);
      expect(
        find.text(
          'No network connection. Please check your internet settings.',
        ),
        findsOneWidget,
      );
      AppToast.dismiss();
    });

    testWidgets(
      'a pending connectivity check blocks re-saves and unmount skips the API',
      (tester) async {
        await setupTestEnvironment();
        final interceptor = attachFakeFactApiInterceptor();
        final harness = FakeDeckStudyBlocHarness(
          deckId: sampleDeck().id,
          loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
        );
        final gate = Completer<bool>();
        var checks = 0;
        final guard = FactSubmitGuardCubit(
          isOnline: () {
            checks++;
            return gate.future;
          },
        );
        addTearDown(() async {
          detachFakeFactApiInterceptor(interceptor);
          await guard.close();
          await harness.dispose();
          tearDownTestEnvironment();
        });

        final router = GoRouter(
          initialLocation: '/edit',
          routes: [
            GoRoute(
              path: '/edit',
              builder: (_, _) => Scaffold(
                body: FactEdit(
                  deck: sampleDeck(),
                  factId: 'fact-test-1',
                  onSaved: () async {},
                  submitGuard: guard,
                ),
              ),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentDeckProvider.overrideWithValue(sampleDeck()),
              deckStudyBlocProvider.overrideWithValue(harness.bloc),
            ],
            child: MaterialApp.router(
              locale: const Locale('en'),
              supportedLocales: const [Locale('en')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byType(AppButton));
        await tester.pump();
        await tester.tap(find.byType(AppButton), warnIfMissed: false);
        await tester.pump();
        expect(checks, 1);

        await tester.pumpWidget(const SizedBox());
        gate.complete(true);
        await tester.pumpAndSettle();

        expect(interceptor.patchFactCount, 0);
      },
    );

    testWidgets('plays pinned import audio and saves the raw media id', (
      tester,
    ) async {
      await setupTestEnvironment();
      const recordChannel = MethodChannel('com.llfbandit.record/messages');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(recordChannel, (_) async => null);
      addTearDown(
        () => messenger.setMockMethodCallHandler(recordChannel, null),
      );
      final interceptor = attachFakeFactApiInterceptor(
        factEntries: const [
          {'text': 'Alpha', 'audio': 'aud1'},
          {'text': 'Beta'},
        ],
        mediaVersions: const {'aud1': 1},
      );
      final harness = FakeDeckStudyBlocHarness(
        deckId: sampleDeck().id,
        loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
      );
      addTearDown(() async {
        detachFakeFactApiInterceptor(interceptor);
        await harness.dispose();
        tearDownTestEnvironment();
      });

      final router = GoRouter(
        initialLocation: '/base',
        routes: [
          GoRoute(
            path: '/base',
            builder: (_, _) => const Scaffold(body: Text('base')),
          ),
          GoRoute(
            path: '/edit',
            builder: (_, _) => Scaffold(
              body: FactEdit(
                deck: sampleDeck(),
                factId: 'fact-test-1',
                onSaved: () async {},
              ),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentDeckProvider.overrideWithValue(sampleDeck()),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
          child: MaterialApp.router(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: router,
          ),
        ),
      );
      router.push('/edit');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      final audio = tester.widget<CardAudio>(find.byType(CardAudio));
      expect(audio.audioUrl, '/api/media/aud1?v=1');

      await tester.ensureVisible(find.byType(AppButton));
      await tester.pumpAndSettle();
      final patched = Completer<void>();
      interceptor.onPatch = patched.complete;
      await tester.tap(find.byType(AppButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(patched.isCompleted, isTrue);

      expect(interceptor.patchFactCount, 1);
      final body = interceptor.lastPatchData as Map;
      final entries = body['entries'] as List;
      expect((entries.first as Map)['audio'], 'aud1');
    });

    testWidgets('imported deck auto-submits fact_edit on save', (tester) async {
      await setupTestEnvironment();
      final interceptor = attachFakeFactApiInterceptor();
      final imported = sampleDeck(sourceDeckId: 'src-deck-1');
      var saved = false;
      final harness = FakeDeckStudyBlocHarness(
        deckId: imported.id,
        loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
      );
      addTearDown(() async {
        AppToast.dismiss();
        detachFakeFactApiInterceptor(interceptor);
        await harness.dispose();
        tearDownTestEnvironment();
      });

      final router = GoRouter(
        initialLocation: '/base',
        routes: [
          GoRoute(
            path: '/base',
            builder: (_, _) => const Scaffold(body: Text('base')),
          ),
          GoRoute(
            path: '/edit',
            builder: (_, _) => Scaffold(
              body: BlocProvider(
                create: (_) =>
                    TagManagerCubit(usedOn: 'fact', deckId: imported.id),
                child: FactEdit(
                  deck: imported,
                  factId: 'fact-test-1',
                  contributionMessage: 'QA edit',
                  contributionEntryIndex: 0,
                  onSaved: () async {
                    saved = true;
                  },
                ),
              ),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentDeckProvider.overrideWithValue(imported),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
          child: MaterialApp.router(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: router,
          ),
        ),
      );

      router.push('/edit');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(
        find.text('Your edit will be sent to the author for review.'),
        findsOneWidget,
      );

      final alphaField = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'Alpha',
      );
      await tester.enterText(alphaField, 'Alpha contrib');
      await tester.pump();
      await tester.tap(find.byType(AppButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(interceptor.patchFactCount, 1);
      expect(interceptor.contributionEditCount, 1);
      expect(interceptor.lastContributionEditBody, {
        'message': 'QA edit',
        'entry_index': 0,
      });
      expect(saved, isTrue);
      expect(
        await PendingContributionsStore.of.listPending(imported.id),
        isEmpty,
      );
      expect(
        await PendingContributionsStore.of.listSent(imported.id),
        hasLength(1),
      );
      expect(find.text('Edit sent to the author'), findsOneWidget);
      AppToast.dismiss();
    });

    for (final addFails in [false, true]) {
      testWidgets('editing a local fact sends fact_add (fails: $addFails)', (
        tester,
      ) async {
        await setupTestEnvironment();
        final interceptor = attachFakeFactApiInterceptor()
          ..factLocal = true
          ..contributionAddFails = addFails;
        final imported = sampleDeck(sourceDeckId: 'src-deck-1');
        final harness = FakeDeckStudyBlocHarness(
          deckId: imported.id,
          loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
        );
        addTearDown(() async {
          AppToast.dismiss();
          detachFakeFactApiInterceptor(interceptor);
          await harness.dispose();
          tearDownTestEnvironment();
        });

        final router = GoRouter(
          initialLocation: '/base',
          routes: [
            GoRoute(
              path: '/base',
              builder: (_, _) => const Scaffold(body: Text('base')),
            ),
            GoRoute(
              path: '/edit',
              builder: (_, _) => Scaffold(
                body: BlocProvider(
                  create: (_) =>
                      TagManagerCubit(usedOn: 'fact', deckId: imported.id),
                  child: FactEdit(
                    deck: imported,
                    factId: 'fact-test-1',
                    contributionMessage: 'QA edit',
                    onSaved: () async {},
                  ),
                ),
              ),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentDeckProvider.overrideWithValue(imported),
              deckStudyBlocProvider.overrideWithValue(harness.bloc),
            ],
            child: MaterialApp.router(
              locale: const Locale('en'),
              supportedLocales: const [Locale('en')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              routerConfig: router,
            ),
          ),
        );

        router.push('/edit');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byWidgetPredicate(
            (w) => w is TextField && w.controller?.text == 'Alpha',
          ),
          'Alpha fixed',
        );
        await tester.pump();
        await tester.tap(find.byType(AppButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();

        expect(interceptor.patchFactCount, 1);
        expect(interceptor.contributionAddCount, 1);
        expect(interceptor.lastContributionAddBody, {'message': 'QA edit'});
        expect(interceptor.contributionEditCount, 0);
        final pending = await PendingContributionsStore.of.listPending(
          imported.id,
        );
        expect(pending, addFails ? hasLength(1) : isEmpty);
        if (addFails) expect(pending.single.message, 'QA edit');
        expect(
          find.text(
            addFails
                ? "Edit saved. Couldn't send it to the author yet; "
                      'retry from Contributions.'
                : 'Edit sent to the author',
          ),
          findsOneWidget,
        );
        AppToast.dismiss();
      });
    }

    for (final tagFails in [false, true]) {
      testWidgets(
        'a local fact saves its tags before its fact_add (tag fails: $tagFails)',
        (tester) async {
          await setupTestEnvironment();
          final interceptor =
              attachFakeFactApiInterceptor(
                  factTags: const [
                    {'id': 'tag-1', 'name': 'vocab', 'description': ''},
                  ],
                )
                ..factLocal = true
                ..tagRemoveDelay = const Duration(milliseconds: 100)
                ..tagRemoveFails = tagFails;
          final imported = sampleDeck(sourceDeckId: 'src-deck-1');
          final harness = FakeDeckStudyBlocHarness(
            deckId: imported.id,
            loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
          );
          addTearDown(() async {
            AppToast.dismiss();
            detachFakeFactApiInterceptor(interceptor);
            await harness.dispose();
            tearDownTestEnvironment();
          });

          final router = GoRouter(
            initialLocation: '/base',
            routes: [
              GoRoute(
                path: '/base',
                builder: (_, _) => const Scaffold(body: Text('base')),
              ),
              GoRoute(
                path: '/edit',
                builder: (_, _) => Scaffold(
                  body: BlocProvider(
                    create: (_) =>
                        TagManagerCubit(usedOn: 'fact', deckId: imported.id),
                    child: FactEdit(
                      deck: imported,
                      factId: 'fact-test-1',
                      onSaved: () async {},
                    ),
                  ),
                ),
              ),
            ],
          );

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                currentDeckProvider.overrideWithValue(imported),
                deckStudyBlocProvider.overrideWithValue(harness.bloc),
              ],
              child: MaterialApp.router(
                locale: const Locale('en'),
                supportedLocales: const [Locale('en')],
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                routerConfig: router,
              ),
            ),
          );

          router.push('/edit');
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          await tester.pumpAndSettle();

          await tester.tap(find.byIcon(Icons.close_rounded));
          await tester.pump();
          await tester.tap(find.byType(AppButton));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();

          // The fact_add snapshots the saved tags, so it goes only once the tag change is answered.
          expect(interceptor.events, ['tag-removed', 'contribution-add']);
          expect(interceptor.contributionTagsCount, 0);
          AppToast.dismiss();
        },
      );
    }

    testWidgets('imported deck auto-submits tag removal with the fact edit', (
      tester,
    ) async {
      await setupTestEnvironment();
      final interceptor = attachFakeFactApiInterceptor(
        factTags: const [
          {'id': 'tag-1', 'name': 'vocab', 'description': ''},
        ],
      )..tagRemoveDelay = const Duration(milliseconds: 100);
      final imported = sampleDeck(sourceDeckId: 'src-deck-1');
      final harness = FakeDeckStudyBlocHarness(
        deckId: imported.id,
        loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
      );
      addTearDown(() async {
        AppToast.dismiss();
        detachFakeFactApiInterceptor(interceptor);
        await harness.dispose();
        tearDownTestEnvironment();
      });

      final router = GoRouter(
        initialLocation: '/base',
        routes: [
          GoRoute(
            path: '/base',
            builder: (_, _) => const Scaffold(body: Text('base')),
          ),
          GoRoute(
            path: '/edit',
            builder: (_, _) => Scaffold(
              body: BlocProvider(
                create: (_) =>
                    TagManagerCubit(usedOn: 'fact', deckId: imported.id),
                child: FactEdit(
                  deck: imported,
                  factId: 'fact-test-1',
                  onSaved: () async => interceptor.events.add('saved'),
                  onTagsSaved: () => interceptor.events.add('tags-saved'),
                ),
              ),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentDeckProvider.overrideWithValue(imported),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
          child: MaterialApp.router(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: router,
          ),
        ),
      );

      router.push('/edit');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(find.text('vocab'), findsOneWidget);
      // The same line as on a deck: the button right after the tags.
      expect(
        tester.getTopLeft(find.widgetWithText(TextButton, 'Tag')).dx,
        tester.getTopRight(find.byType(TagChipRow)).dx,
      );
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.tap(find.byType(AppButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      // A slow tag change does not hold up the save.
      expect(find.byType(FactEdit), findsNothing);
      expect(interceptor.events, ['saved', 'tag-removed', 'tags-saved']);
      expect(interceptor.contributionEditCount, 1);
      expect(interceptor.contributionTagsCount, 1);
      expect(
        await PendingContributionsStore.of.listPending(imported.id),
        isEmpty,
      );
      AppToast.dismiss();
    });

    testWidgets('reopened while tags are saved, it waits for them', (
      tester,
    ) async {
      await setupTestEnvironment();
      final interceptor = attachFakeFactApiInterceptor(
        factTags: const [
          {'id': 'tag-1', 'name': 'vocab', 'description': ''},
        ],
      )..tagRemoveDelay = const Duration(seconds: 2);
      addTearDown(() {
        detachFakeFactApiInterceptor(interceptor);
        tearDownTestEnvironment();
      });
      final router = GoRouter(
        initialLocation: '/base',
        routes: [
          GoRoute(
            path: '/base',
            builder: (_, _) => const Scaffold(body: Text('base')),
          ),
          GoRoute(
            path: '/edit',
            builder: (_, _) => Scaffold(
              body: BlocProvider(
                create: (_) =>
                    TagManagerCubit(usedOn: 'fact', deckId: sampleDeck().id),
                child: FactEdit(
                  deck: sampleDeck(),
                  factId: 'fact-test-1',
                  onSaved: () async {},
                ),
              ),
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: router,
          ),
        ),
      );
      router.push('/edit');
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.tap(find.byType(AppButton));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(FactEdit), findsNothing);

      router.push('/edit');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(FactEdit), findsOneWidget);
      expect(find.text('Alpha'), findsNothing);
      expect(interceptor.events, isEmpty);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(interceptor.events, ['tag-removed']);
      expect(find.text('Alpha'), findsOneWidget);
    });

    testWidgets(
      'imported deck leaves pending row when contribution submit fails',
      (tester) async {
        await setupTestEnvironment();
        final interceptor = attachFakeFactApiInterceptor(
          contributionEditFails: true,
        );
        final imported = sampleDeck(sourceDeckId: 'src-deck-1');
        final harness = FakeDeckStudyBlocHarness(
          deckId: imported.id,
          loadResults: [DeckStudyLoadResult(cardDetail: sampleCardDetail())],
        );
        addTearDown(() async {
          AppToast.dismiss();
          detachFakeFactApiInterceptor(interceptor);
          await harness.dispose();
          tearDownTestEnvironment();
        });

        final router = GoRouter(
          initialLocation: '/base',
          routes: [
            GoRoute(
              path: '/base',
              builder: (_, _) => const Scaffold(body: Text('base')),
            ),
            GoRoute(
              path: '/edit',
              builder: (_, _) => Scaffold(
                body: BlocProvider(
                  create: (_) =>
                      TagManagerCubit(usedOn: 'fact', deckId: imported.id),
                  child: FactEdit(
                    deck: imported,
                    factId: 'fact-test-1',
                    onSaved: () async {},
                  ),
                ),
              ),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentDeckProvider.overrideWithValue(imported),
              deckStudyBlocProvider.overrideWithValue(harness.bloc),
            ],
            child: MaterialApp.router(
              locale: const Locale('en'),
              supportedLocales: const [Locale('en')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              routerConfig: router,
            ),
          ),
        );

        router.push('/edit');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();

        final alphaField = find.byWidgetPredicate(
          (w) => w is TextField && w.controller?.text == 'Alpha',
        );
        await tester.enterText(alphaField, 'Alpha fail');
        await tester.pump();
        await tester.tap(find.byType(AppButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();

        expect(interceptor.contributionEditCount, 1);
        expect(
          await PendingContributionsStore.of.listPending(imported.id),
          hasLength(1),
        );
        expect(
          await PendingContributionsStore.of.listSent(imported.id),
          isEmpty,
        );
        AppToast.dismiss();
      },
    );
  });
}
