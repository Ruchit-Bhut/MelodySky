import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../equalizer/widgets/sound_chip.dart';
import '../cubit/vinyl_crackle_cubit.dart';
import '../../../core/widgets/squash_switch.dart';

/// On the Sound effects page. Hidden while the sound file is missing.
class VinylCrackleControls extends StatelessWidget {
  const VinylCrackleControls({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<VinylCrackleCubit>();
    return BlocBuilder<VinylCrackleCubit, VinylCrackleState>(
      builder: (context, state) => state.available
          ? Column(
              crossAxisAlignment: .stretch,
              children: [
                SquashSwitchTile(
                  title: const Text('Vinyl crackle'),
                  subtitle: const Text('A soft record hiss under the music'),
                  value: state.enabled,
                  onChanged: cubit.setEnabled,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text('Intensity  ${state.intensity}%'),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Slider(
                        value: state.intensity.toDouble(),
                        max: 100,
                        divisions: 20,
                        semanticFormatterCallback: (v) =>
                            'Crackle intensity ${v.round()} percent',
                        onChanged: (v) => cubit.setIntensity(v.round()),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: OutlinedButton(
                        onPressed: cubit.preview,
                        child: const Text('Preview'),
                      ),
                    ),
                  ],
                ),
              ],
            )
          : const SizedBox.shrink(),
    );
  }
}

/// "VINYL" in the player while the crackle is on.
class VinylChip extends StatelessWidget {
  const VinylChip({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocSelector<VinylCrackleCubit, VinylCrackleState, bool>(
        selector: (state) => state.enabled && state.available,
        builder: (context, on) => on
            ? const SoundChip(label: 'VINYL', tooltip: 'Vinyl crackle on')
            : const SizedBox.shrink(),
      );
}
