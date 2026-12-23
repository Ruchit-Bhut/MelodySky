import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/widgets/glow_page.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../../core/widgets/squash_switch.dart';
import '../../spatial_sound/widgets/spatial_sound_controls.dart';
import '../../vinyl_crackle/cubit/vinyl_crackle_cubit.dart';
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
    return GlowPage(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Sound effects')),
        body: SafeArea(
          // Scrolls, so a small or landscape screen still reaches everything.
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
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
                  builder: (context, state) => Column(
                    crossAxisAlignment: .stretch,
                    spacing: 16,
                    children: [
                      _Equalizer(state: state),
                      _Loudness(state: state),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              const _Card(child: SpatialSoundControls()),
              const _VinylCard(),
            ],
          ),
        ),
      ),
    );
  }
}

/// A section on a rounded panel, one step off the page.
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainer,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: colors.outline.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: child,
      ),
    );
  }
}

/// Only while the crackle sound file is there.
class _VinylCard extends StatelessWidget {
  const _VinylCard();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<VinylCrackleCubit, VinylCrackleState>(
        buildWhen: (a, b) => a.available != b.available,
        builder: (context, state) => state.available
            ? const Padding(
                padding: EdgeInsets.only(top: 16),
                child: _Card(child: VinylCrackleControls()),
              )
            : const SizedBox.shrink(),
      );
}

/// Icon in a tinted tile, a title with a line under it, and what is on the
/// right.
class _Header extends StatelessWidget {
  const _Header({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        spacing: 12,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: SizedBox.square(
              dimension: 44,
              child: Icon(icon, color: colors.primary),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

class _Equalizer extends StatelessWidget {
  const _Equalizer({required this.state});

  final EqualizerState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<EqualizerCubit>();
    final bands = state.bands;
    return _Card(
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          _Header(
            icon: PhosphorIconsRegular.equalizer,
            title: 'Equalizer',
            subtitle: state.enabled ? state.presetName : 'Off',
            trailing: SquashSwitch(
              value: state.enabled,
              onChanged: cubit.setEnabled,
            ),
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
            const SizedBox(height: 16),
            _Presets(selected: state.presetName, enabled: state.enabled),
            const SizedBox(height: 16),
            // Dimmed while off, so it is clear nothing is being shaped.
            AnimatedOpacity(
              opacity: state.enabled ? 1 : 0.5,
              duration: const Duration(milliseconds: 250),
              child: SizedBox(
                height: 300,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: BandSliders(
                    frequencies: bands.frequencies,
                    gains: state.gains,
                    min: bands.min,
                    max: bands.max,
                    onChanged: state.enabled ? cubit.setBandGain : null,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _Loudness extends StatelessWidget {
  const _Loudness({required this.state});

  final EqualizerState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final cubit = context.read<EqualizerCubit>();
    return _Card(
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          _Header(
            icon: PhosphorIconsRegular.speakerHigh,
            title: 'Loudness boost',
            subtitle: 'Makes quiet songs louder',
            trailing: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Text(
                  '+${state.loudnessGain.toStringAsFixed(1)} dB',
                  style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Slider(
              value: state.loudnessGain,
              max: EqualizerState.maxLoudness,
              divisions: 16,
              label: '+${state.loudnessGain.toStringAsFixed(1)} dB',
              semanticFormatterCallback: (value) =>
                  'Loudness boost ${value.toStringAsFixed(1)} decibels',
              onChanged: cubit.setLoudness,
            ),
          ),
        ],
      ),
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
              backgroundColor: colors.onSurface.withValues(alpha: 0.06),
              selectedColor: colors.primary.withValues(alpha: 0.22),
              side: BorderSide(
                color: name == selected && enabled
                    ? colors.primary
                    : colors.outline,
              ),
              labelStyle: TextStyle(
                fontWeight: name == selected ? FontWeight.w700 : null,
                color: name == selected && enabled
                    ? colors.primary
                    : colors.onSurface,
              ),
              onSelected: enabled ? (_) => cubit.selectPreset(name) : null,
            ),
        ],
      ),
    );
  }
}
