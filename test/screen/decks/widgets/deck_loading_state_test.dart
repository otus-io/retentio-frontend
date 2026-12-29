import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/screen/decks/bloc/deck_create_cubit.dart';
import 'package:retentio/screen/decks/widgets/deck_loading_state.dart';
import 'package:retentio/theme/app_theme.dart';
import 'package:retentio/widgets/app_button.dart';

class _StubCubit extends DeckCreateCubit {
  _StubCubit(DeckCreateLoadingState loading)
    : super(
        name: '',
        rate: kDeckEditorRateDefault,
        deckId: '',
        cardType: DeckCardType.add,
      ) {
    emit(state.copyWith(loadingState: loading));
  }
}

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light()),
    ('forest dark', AppTheme.dark()),
    ('forest', AppTheme.sepia()),
  ]) {
    for (final (state, icon) in [
      (DeckCreateLoadingState.error, LucideIcons.circleX),
      (DeckCreateLoadingState.loaded, LucideIcons.circleCheck),
    ]) {
      testWidgets('${state.name} icon matches the save label on $name', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: BlocProvider<DeckCreateCubit>(
              create: (_) => _StubCubit(state),
              child: Scaffold(
                body: AppButton(
                  label: 'Save',
                  leading: const DeckLoadingState(child: SizedBox()),
                  onPressed: () {},
                ),
              ),
            ),
          ),
        );

        final finder = find.byIcon(icon);
        expect(tester.widget<Icon>(finder).color, isNull);
        expect(
          IconTheme.of(tester.element(finder)).color,
          theme.colorScheme.onPrimary,
        );
      });
    }
  }
}
