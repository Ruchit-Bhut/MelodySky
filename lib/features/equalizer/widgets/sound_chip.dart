import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/equalizer_cubit.dart';
import '../cubit/equalizer_state.dart';
import '../view/equalizer_page.dart';

/// A small "this effect is on" mark in the player; opens Sound effects.
class SoundChip extends StatelessWidget {
  const SoundChip({super.key, required this.label, required this.tooltip});

  final String label;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ActionChip(
      tooltip: tooltip,
      label: Text(label),
      labelStyle: TextStyle(color: colors.primary, fontWeight: FontWeight.w600),
      // The app's #EFEBE3 / #1F2329 container.
      backgroundColor: colors.secondaryContainer,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      onPressed: () => Navigator.of(context).push(EqualizerPage.route(context)),
    );
  }
}

/// "EQ" in the player while the equalizer is on.
class EqChip extends StatelessWidget {
  const EqChip({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocSelector<EqualizerCubit, EqualizerState, bool>(
        selector: (state) =>
            state.enabled && context.read<EqualizerCubit>().supported,
        builder: (context, on) => on
            ? const SoundChip(label: 'EQ', tooltip: 'Equalizer on')
            : const SizedBox.shrink(),
      );
}
