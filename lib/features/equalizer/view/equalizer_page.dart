import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/motion_widgets.dart';
import '../../spatial_sound/widgets/spatial_sound_controls.dart';
import '../../vinyl_crackle/widgets/vinyl_crackle_controls.dart';
import '../cubit/equalizer_cubit.dart';
import '../cubit/equalizer_state.dart';
import '../models/presets.dart';
import '../widgets/band_sliders.dart';

class EqualizerPage extends StatelessWidget {
  const EqualizerPage({super.key});

  static Route<void> route(BuildContext context) =>
      sharedAxisRoute<void>(context, (_) => const EqualizerPage());

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<EqualizerCubit>();
    return Scaffold(
      appBar: AppBar(title: const Text('Sound effects')),
      body: SafeArea(
        // Scrolls, so a small or landscape screen still reaches everything.
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (!cubit.supported)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'The equalizer works on Android phones only.',
                  textAlign: TextAlign.center,
                ),
              )
            else
              BlocBuilder<EqualizerCubit, EqualizerState>(
                builder: (context, state) => _Controls(state: state),
              ),
            const Divider(height: 32),
            const SpatialSoundControls(),
            const VinylCrackleControls(),
          ],
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.state});

  final EqualizerState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<EqualizerCubit>();
    final bands = state.bands;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        SwitchListTile(
          title: const Text('Equalizer'),
          value: state.enabled,
          onChanged: cubit.setEnabled,
        ),
        if (bands == null)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Text(
              'Play a song to set up the equalizer.',
              textAlign: TextAlign.center,
            ),
          )
        else ...[
          _Presets(selected: state.presetName, enabled: state.enabled),
          const SizedBox(height: 16),
          SizedBox(
            height: 300,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: BandSliders(
                frequencies: bands.frequencies,
                gains: state.gains,
                min: bands.min,
                max: bands.max,
                onChanged: state.enabled ? cubit.setBandGain : null,
              ),
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
          child: Text(
            'Loudness boost  +${state.loudnessGain.toStringAsFixed(1)} dB',
          ),
        ),
        Slider(
          value: state.loudnessGain,
          max: EqualizerState.maxLoudness,
          divisions: 16,
          semanticFormatterCallback: (value) =>
              'Loudness boost ${value.toStringAsFixed(1)} decibels',
          onChanged: cubit.setLoudness,
        ),
      ],
    );
  }
}

class _Presets extends StatelessWidget {
  const _Presets({required this.selected, required this.enabled});

  final String selected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final cubit = context.read<EqualizerCubit>();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 8,
        children: [
          for (final name in [...presetCurves.keys, customPreset])
            ChoiceChip(
              label: Text(name),
              selected: name == selected,
              showCheckmark: false,
              // Charcoal on light, cream on dark, like the nav bar.
              selectedColor: colors.onSurface,
              labelStyle: TextStyle(
                color: name == selected && enabled
                    ? colors.surface
                    : colors.onSurface,
              ),
              onSelected: enabled ? (_) => cubit.selectPreset(name) : null,
            ),
        ],
      ),
    );
  }
}
