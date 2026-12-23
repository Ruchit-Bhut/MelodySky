import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../settings/widgets/settings_dropdown_tile.dart';
import '../../settings/widgets/settings_tile.dart';
import '../cubit/spatial_sound_cubit.dart';
import '../cubit/spatial_sound_state.dart';
import '../data/spatial_sound_platform.dart';
import '../../../core/widgets/squash_switch.dart';

/// The switch, intensity and room, the same in Settings and in the player.
class SpatialSoundControls extends StatelessWidget {
  const SpatialSoundControls({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SpatialSoundCubit>();
    final hintStyle = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return BlocBuilder<SpatialSoundCubit, SpatialSoundState>(
      builder: (context, state) => Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        children: [
          SettingsTile(
            icon: PhosphorIconsRegular.speakerHifi,
            title: 'Spatial sound',
            subtitle: state.isSupported
                ? 'Wider, more immersive sound. Best with earphones.'
                : 'Not supported on this device',
            onTap: state.isSupported
                ? () => cubit.setEnabled(!state.enabled)
                : null,
            trailing: SquashSwitch(
              value: state.isOn,
              onChanged: state.isSupported ? cubit.setEnabled : null,
            ),
          ),
          if (!state.isSupported && cubit.hasSoundSettings)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 44, bottom: 4),
                child: TextButton(
                  onPressed: cubit.openSoundSettings,
                  child: const Text('Open phone sound settings'),
                ),
              ),
            ),
          if (state.isOn) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(56, 4, 16, 0),
              child: Row(
                mainAxisAlignment: .spaceBetween,
                children: [
                  const Text('Intensity'),
                  Text('${state.strength}%', style: hintStyle),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: Slider(
                value: state.strength.toDouble(),
                max: 100,
                semanticFormatterCallback: (value) =>
                    'Intensity ${value.round()}%',
                onChanged: (value) => cubit.setStrength(value.round()),
              ),
            ),
            SettingsDropdownTile<ReverbPreset>(
              icon: PhosphorIconsRegular.door,
              title: 'Room',
              value: state.reverbPreset,
              onSelected: cubit.setReverbPreset,
              options: [
                for (final preset in ReverbPreset.values)
                  (value: preset, label: preset.label, icon: null),
              ],
            ),
          ],
          if (state.isSupported && !state.hasEarphones)
            Padding(
              padding: const EdgeInsets.fromLTRB(56, 0, 16, 12),
              child: Text(
                'Connect earphones for the best effect',
                style: hintStyle,
              ),
            ),
        ],
      ),
    );
  }
}
