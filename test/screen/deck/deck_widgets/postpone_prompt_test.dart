import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/features/deck_study/deck_study.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/screen/deck/deck_view_screen.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_study_card_stage.dart';
import 'package:retentio/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart';
import 'package:retentio/screen/deck/deck_widgets/postpone_prompt.dart';
import 'package:retentio/screen/deck/providers/deck_scope.dart';
import 'package:retentio/widgets/app_button.dart';

import '../../../helpers/card_test_samples.dart';
import '../../../helpers/fake_deck_study_bloc.dart';
import '../../../helpers/test_wrapper.dart';

const _preview = PostponePreview(
  latestReview: 1000,
  breakSteps: 2,
  options: [
    PostponeOption(dueReviews: 800, dueNew: 76, oldestDueDays: 14),
    PostponeOption(dueReviews: 500, dueNew: 80, oldestDueDays: 9),
    PostponeOption(dueReviews: 240, dueNew: 81, oldestDueDays: 5),
    PostponeOption(dueReviews: 0, dueNew: 21),
  ],
);

const _onlyReviews = PostponePreview(
  latestReview: 1000,
  breakSteps: 1,
  options: [
    PostponeOption(dueReviews: 30, dueNew: 0, oldestDueDays: 4),
    PostponeOption(dueReviews: 10, dueNew: 0, oldestDueDays: 0),
  ],
);

void main() {
  late List<int> applied;
  late int declined;

  Widget prompt({
    PostponePreview preview = _preview,
    int? daysAway = 10,
    bool isBusy = false,
    String? tagName,
    Locale locale = const Locale('en'),
  }) => buildTestableWidget(
    Scaffold(
      body: PostponePrompt(
        preview: preview,
        daysAway: daysAway,
        isBusy: isBusy,
        tagName: tagName,
        onDecline: () => declined++,
        onApply: applied.add,
      ),
    ),
    locale: locale,
  );

  String handle(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const Key('postpone_due')))
      .textSpan!
      .toPlainText();

  Future<void> slideTo(WidgetTester tester, double value) async {
    tester.widget<Slider>(find.byType(Slider)).onChanged!(value);
    await tester.pump();
  }

  setUp(() {
    applied = [];
    declined = 0;
  });

  testWidgets('starts at the whole break, fewest due on the left', (
    tester,
  ) async {
    await tester.pumpWidget(prompt());

    expect(
      find.text(
        "You haven't reviewed for 10 days, and 876 cards have piled up.",
      ),
      findsOneWidget,
    );
    expect(
      find.text("You don't have to review them all today. Choose how many."),
      findsOneWidget,
    );
    expect(handle(tester), '321 cards');
    expect(find.text('240 due and 81 new'), findsOneWidget);
    expect(find.text('Start small and keep going.'), findsOneWidget);
    expect(find.textContaining('whole deck'), findsNothing);
    expect(
      tester.getCenter(find.text('21')).dx,
      lessThan(tester.getCenter(find.text('876')).dx),
    );
    final slider = tester.widget<Slider>(find.byType(Slider));
    expect((slider.value, slider.max, slider.divisions), (1, 3, 3));
  });

  testWidgets('starts at the fewest due without a break', (tester) async {
    await tester.pumpWidget(prompt(daysAway: null));

    expect(tester.widget<Slider>(find.byType(Slider)).value, 0);
    await tester.tap(find.text('Review 21 cards'));
    expect(applied, [3]);
  });

  testWidgets('sliding updates the numbers and sets the steps', (tester) async {
    await tester.pumpWidget(prompt());

    await slideTo(tester, 0);
    expect(handle(tester), '21 cards');
    await tester.tap(find.text('Review 21 cards'));
    expect(applied, [3]);

    await slideTo(tester, 3);
    expect(handle(tester), '876 cards');
    await tester.tap(find.text('Review 876 cards'));
    expect(declined, 1);
    expect(applied, [3]);
  });

  testWidgets('a drag moves the handle well before the middle', (tester) async {
    await tester.pumpWidget(
      prompt(
        daysAway: null,
        preview: PostponePreview(
          latestReview: 1000,
          breakSteps: 0,
          options: [
            for (var due = 156; due >= 52; due -= 13)
              PostponeOption(dueReviews: due, dueNew: 0),
          ],
        ),
      ),
    );
    expect(handle(tester), '52 cards');

    final track = tester.getRect(find.byType(Slider)).deflate(24);
    final finger = await tester.startGesture(track.centerLeft);
    await finger.moveTo(track.centerLeft + Offset(track.width / 4, 0));
    await tester.pump();
    expect(handle(tester), '78 cards');
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('arrow keys move one step and the value is announced', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(prompt());
    expect(find.semantics.byValue('321 cards'), findsOne);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();

    expect(handle(tester), '580 cards');
    semantics.dispose();
  });

  for (final locale in ['en', 'zh', 'ja']) {
    testWidgets('the number is larger than its unit in $locale', (
      tester,
    ) async {
      await tester.pumpWidget(prompt(locale: Locale(locale)));

      final text = tester.widget<Text>(find.byKey(const Key('postpone_due')));
      final sizes = <String, double>{};
      text.textSpan!.visitChildren((span) {
        final TextSpan(text: part, :style) = span as TextSpan;
        if (part?.trim().isNotEmpty ?? false) {
          sizes[part!.trim()] = (style ?? text.textSpan!.style)!.fontSize!;
        }
        return true;
      });
      expect(sizes, hasLength(2));
      final number = sizes.remove('321')!;
      expect(number, greaterThan(sizes.values.single * 1.5));
    });
  }

  for (final (locale, text) in [
    ('en', '876 cards have piled up.'),
    ('zh', '876张卡片积攒成堆。'),
    ('ja', '876 枚のカードがたまっています。'),
  ]) {
    testWidgets('mentions no time away without a break in $locale', (
      tester,
    ) async {
      await tester.pumpWidget(prompt(daysAway: null, locale: Locale(locale)));
      expect(find.text(text), findsOneWidget);
    });
  }

  testWidgets('hides the split without new cards', (tester) async {
    await tester.pumpWidget(prompt(preview: _onlyReviews));

    expect(find.textContaining(' new'), findsNothing);
  });

  testWidgets('every slider position changes the number', (tester) async {
    await tester.pumpWidget(
      prompt(
        preview: const PostponePreview(
          latestReview: 1000,
          breakSteps: 5,
          options: [
            PostponeOption(dueReviews: 1, dueNew: 119),
            PostponeOption(dueReviews: 1, dueNew: 119),
            PostponeOption(dueReviews: 1, dueNew: 119),
            PostponeOption(dueReviews: 1, dueNew: 60),
            PostponeOption(dueReviews: 1, dueNew: 60),
            PostponeOption(dueReviews: 1, dueNew: 22),
          ],
        ),
      ),
    );
    expect(tester.widget<Slider>(find.byType(Slider)).divisions, 2);
    expect(handle(tester), '23 cards');

    await slideTo(tester, 1);
    expect(handle(tester), '61 cards');
    await tester.tap(find.text('Review 61 cards'));
    expect(applied, [4]);

    await slideTo(tester, 2);
    expect(handle(tester), '120 cards');
    await tester.tap(find.text('Review 120 cards'));
    expect(declined, 1);
    expect(applied, [4]);
  });

  testWidgets('starts where cards move when the break moves none', (
    tester,
  ) async {
    await tester.pumpWidget(
      prompt(
        preview: const PostponePreview(
          latestReview: 1000,
          breakSteps: 1,
          options: [
            PostponeOption(dueReviews: 90, dueNew: 0),
            PostponeOption(dueReviews: 90, dueNew: 0),
            PostponeOption(dueReviews: 90, dueNew: 0),
            PostponeOption(dueReviews: 40, dueNew: 0),
            PostponeOption(dueReviews: 40, dueNew: 0),
          ],
        ),
      ),
    );

    await tester.tap(find.text('Review 40 cards'));
    expect(applied, [3]);
  });

  testWidgets('offers to move everything when nothing stays', (tester) async {
    await tester.pumpWidget(
      prompt(
        preview: const PostponePreview(
          latestReview: 1000,
          breakSteps: 1,
          options: [
            PostponeOption(dueReviews: 30, dueNew: 0),
            PostponeOption(dueReviews: 0, dueNew: 0),
          ],
        ),
      ),
    );

    await tester.tap(find.text('Move all to later'));
    expect(applied, [1]);
  });

  testWidgets('names the active tag', (tester) async {
    await tester.pumpWidget(prompt(tagName: 'Chapter 3'));

    expect(
      find.text('This changes the whole deck, not just Chapter 3.'),
      findsOneWidget,
    );
  });

  testWidgets('a new preview resets the slider, a rebuild does not', (
    tester,
  ) async {
    await tester.pumpWidget(prompt());
    await slideTo(tester, 0);
    await tester.pumpWidget(prompt(tagName: 'x'));
    expect(handle(tester), '21 cards');

    await tester.pumpWidget(prompt(preview: _onlyReviews));
    expect(handle(tester), '10 cards');
  });

  testWidgets('while busy nothing can be changed', (tester) async {
    await tester.pumpWidget(prompt(isBusy: true));

    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    await tester.tap(find.byType(AppButton));
    expect(declined, 0);
    expect(applied, []);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  for (final locale in ['en', 'zh', 'ja']) {
    testWidgets('fits a small phone with large text in $locale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        prompt(locale: Locale(locale), tagName: 'Chapter 3'),
      );

      expect(tester.takeException(), isNull);
    });
  }

  group('in the study screen', () {
    late FakeDeckStudyBlocHarness harness;
    late DateTime now;

    Future<void> openDeck(
      WidgetTester tester,
      List<DeckStudyLoadResult> results, {
      List<Tag> tags = const [],
    }) async {
      await setupTestEnvironment();
      harness = FakeDeckStudyBlocHarness(
        deckId: 'deck-test-1',
        loadResults: results,
        deckTags: tags,
        startImmediately: false,
        now: () => now,
      );
      harness.repository.postponePreview = () async => _preview;
      harness.bloc.add(const DeckStudyStarted());
      addTearDown(() async {
        await harness.dispose();
        tearDownTestEnvironment();
      });
      final deck = sampleDeck(cardsCount: 3);
      await tester.pumpWidget(
        buildTestableWidgetWithOverrides(
          DeckViewScreen(deck: deck),
          overrides: [
            currentDeckProvider.overrideWithValue(deck),
            deckStudyBlocProvider.overrideWithValue(harness.bloc),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    DeckStudyLoadResult loaded({required int daysAgo, required bool prompt}) =>
        DeckStudyLoadResult(
          cardDetail: sampleCardDetail(),
          latestReview:
              now.subtract(Duration(days: daysAgo)).millisecondsSinceEpoch ~/
              1000,
          postponeSuggested: prompt,
        );

    setUp(() => now = DateTime(2026, 12, 27, 9));

    testWidgets('takes the place of the first card until answered', (
      tester,
    ) async {
      await openDeck(tester, [loaded(daysAgo: 10, prompt: true)]);
      expect(find.byType(PostponePrompt), findsOneWidget);
      expect(find.byType(DeckStudyCardStage), findsNothing);

      await slideTo(tester, 3);
      await tester.tap(find.text('Review 876 cards'));
      await tester.pumpAndSettle();
      expect(find.byType(PostponePrompt), findsNothing);
      expect(find.byType(DeckStudyCardStage), findsOneWidget);
      expect(harness.repository.postponeRequests, isEmpty);
    });

    testWidgets('the review button sends the chosen steps', (tester) async {
      await openDeck(tester, [loaded(daysAgo: 10, prompt: true)]);
      final gate = Completer<PostponeOutcome>();
      harness.repository.postponeOutcome = () => gate.future;

      await tester.tap(find.text('Review 321 cards'));
      await tester.pump();
      expect(
        tester.widget<PostponePrompt>(find.byType(PostponePrompt)).isBusy,
        isTrue,
      );
      gate.complete(PostponeOutcome.applied);
      await tester.pumpAndSettle();

      expect(harness.repository.postponeRequests.single.steps, 2);
      expect(find.byType(DeckStudyCardStage), findsOneWidget);
    });

    testWidgets('a failed request shows an error and keeps the prompt', (
      tester,
    ) async {
      await openDeck(tester, [loaded(daysAgo: 10, prompt: true)]);
      harness.repository.postponeOutcome = () async => PostponeOutcome.failed;

      await tester.tap(find.text('Review 321 cards'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text("Couldn't move your cards. Try again."), findsOneWidget);
      expect(find.byType(PostponePrompt), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('appears when the app is opened again after days', (
      tester,
    ) async {
      await openDeck(
        tester,
        [
          loaded(daysAgo: 0, prompt: false),
          loaded(daysAgo: 0, prompt: false),
          loaded(daysAgo: 0, prompt: true),
        ],
        tags: const [Tag(id: 't1', name: 'Chapter 3', description: '')],
      );
      harness.bloc.add(const DeckStudyTagFilterChanged('t1'));
      await tester.pumpAndSettle();
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      now = now.add(const Duration(days: 4));
      for (final s in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pumpAndSettle();

      expect(find.byType(PostponePrompt), findsOneWidget);
      expect(find.textContaining('not just Chapter 3.'), findsOneWidget);
    });

    testWidgets('offers a retry when the local cards are outdated', (
      tester,
    ) async {
      await openDeck(tester, [
        const DeckStudyLoadResult(cardDetail: null, localCopyOutdated: true),
        loaded(daysAgo: 0, prompt: false),
      ]);
      expect(
        find.text("Connect to the internet to update this deck's schedule"),
        findsOneWidget,
      );

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byType(DeckStudyCardStage), findsOneWidget);
    });
  });
}
