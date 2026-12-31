import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/screen/deck/bloc/deck_audio_autoplay_cubit.dart';

/// Ticks which columns of a deck autoplay their audio.
class DeckAudioSheet extends StatelessWidget {
  const DeckAudioSheet({super.key, required this.columns});

  final List<String> columns;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<DeckAudioAutoplayCubit>();
    // Not a list: the sheet around this scrolls.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final column in columns)
          CheckboxListTile(
            title: Text(column),
            value: cubit.state.contains(column),
            onChanged: (ticked) => cubit.setColumn(column, ticked ?? false),
          ),
      ],
    );
  }
}
