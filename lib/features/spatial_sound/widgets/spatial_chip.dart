import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../equalizer/widgets/sound_chip.dart';
import '../cubit/spatial_sound_cubit.dart';
import '../cubit/spatial_sound_state.dart';

/// "3D" in the player while spatial sound is on.
class SpatialChip extends StatelessWidget {
  const SpatialChip({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocSelector<SpatialSoundCubit, SpatialSoundState, bool>(
        selector: (state) => state.isOn,
        builder: (context, on) {
          return on
              ? const SoundChip(label: '3D', tooltip: 'Spatial sound on')
              : const SizedBox.shrink();
        },
      );
}
