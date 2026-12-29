import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/features/tags/tag_manager_cubit.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/screen/decks/bloc/deck_create_cubit.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';
import 'package:retentio/screen/decks/bloc/deck_sharing_status_cubit.dart';
import 'package:retentio/screen/decks/deck_text_styles.dart';
import 'package:retentio/screen/decks/widgets/deck_create.dart';
import 'package:retentio/screen/decks/widgets/deck_screen_body.dart';
import 'package:retentio/widgets/draggable_fab.dart';

import '../../widgets/common_bottom_sheet.dart';

const double _kDeckListHorizontalPadding = 16;

class DeckListScreen extends StatefulWidget {
  const DeckListScreen({super.key, @visibleForTesting this.createCubit});

  final DeckListCubit Function()? createCubit;

  @override
  State<DeckListScreen> createState() => _DeckListScreenState();
}

class _DeckListScreenState extends State<DeckListScreen>
    with WidgetsBindingObserver {
  late final DeckListCubit _deckListCubit;
  late final DeckSharingStatusCubit _sharingStatusCubit;

  /// Whether the list can be seen. Its badges are only checked then.
  bool _visible = false;

  /// Whether to check the badges once the list is seen again. Not needed after
  /// a deck was open: closing it reloads the list, which checks them.
  bool _checkDue = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _deckListCubit = widget.createCubit?.call() ?? DeckListCubit();
    _sharingStatusCubit = DeckSharingStatusCubit();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final onTab = Visibility.of(context);
    if (!onTab) _checkDue = true;
    // Off below a page that covers the whole screen, on below a sheet.
    final visible = onTab && TickerMode.valuesOf(context).enabled;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) {
      _sharingStatusCubit.startWatching(checkNow: _checkDue);
      _checkDue = false;
    } else {
      _sharingStatusCubit.stopWatching();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sharingStatusCubit.close();
    _deckListCubit.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_visible) _sharingStatusCubit.startWatching(checkNow: true);
      _deckListCubit.refreshOnNewDay();
    } else if (state == AppLifecycleState.paused) {
      _sharingStatusCubit.stopWatching();
    }
  }

  void _openCreateSheet(BuildContext context, AppLocalizations loc) {
    showCommonBottomSheet(
      context: context,
      title: loc.createDeck,
      fullScreen: true,
      dragAsksPopScope: true,
      child: MultiBlocProvider(
        providers: [
          BlocProvider<DeckListCubit>.value(value: _deckListCubit),
          BlocProvider<DeckCreateCubit>(
            create: (_) => DeckCreateCubit(
              name: '',
              rate: kDeckEditorRateDefault,
              deckId: '',
              cardType: DeckCardType.add,
            ),
          ),
          BlocProvider<TagManagerCubit>(
            create: (_) => TagManagerCubit(usedOn: 'deck'),
          ),
        ],
        child: const DeckCreate(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Stack(
      children: [
        MultiBlocProvider(
          providers: [
            BlocProvider<DeckListCubit>.value(value: _deckListCubit),
            BlocProvider<DeckSharingStatusCubit>.value(
              value: _sharingStatusCubit,
            ),
          ],
          child: BlocListener<DeckListCubit, DeckListState>(
            // A failed reload keeps the decks, whose badges still need a check.
            listenWhen: (prev, next) =>
                prev.decks != next.decks || next.error != null,
            listener: (context, state) {
              _sharingStatusCubit.setDecks(state.decks);
              if (_visible) {
                _sharingStatusCubit.refresh();
              } else {
                _checkDue = true;
              }
            },
            child: Scaffold(
              appBar: AppBar(
                title: Text(loc.decks),
                scrolledUnderElevation: 0,
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(30),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        _kDeckListHorizontalPadding,
                        0,
                        _kDeckListHorizontalPadding,
                        10,
                      ),
                      child: Text(
                        loc.deckListSubtitle,
                        style: DeckTextStyles.pageSubtitle(theme),
                      ),
                    ),
                  ),
                ),
              ),
              body: const DeckScreenBody(),
            ),
          ),
        ),
        DraggableFab(
          onPressed: () => _openCreateSheet(context, loc),
          tooltip: loc.createDeck,
          storageKey: 'fab_decks',
        ),
      ],
    );
  }
}
