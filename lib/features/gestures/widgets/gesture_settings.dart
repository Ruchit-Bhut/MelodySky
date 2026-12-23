import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../settings/widgets/settings_section.dart';
import '../../settings/widgets/settings_tile.dart';
import '../cubit/gesture_cubit.dart';
import '../../../core/widgets/squash_switch.dart';

/// Settings > Gestures. Every gesture is off until turned on here.
class GestureSettings extends StatelessWidget {
  const GestureSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<GestureCubit>();
    Widget tile(
      IconData icon,
      String title,
      String subtitle,
      bool Function(GestureState) pick,
      void Function(bool) set, {
      bool enabled = true,
    }) => BlocSelector<GestureCubit, GestureState, bool>(
      selector: pick,
      builder: (context, on) => SettingsTile(
        icon: icon,
        title: title,
        subtitle: subtitle,
        onTap: enabled ? () => set(!on) : null,
        trailing: SquashSwitch(value: on, onChanged: enabled ? set : null),
      ),
    );
    return BlocBuilder<GestureCubit, GestureState>(
      buildWhen: (a, b) => a.flipToPause != b.flipToPause,
      builder: (context, state) => SettingsSection(
        header: 'Gestures',
        children: [
          tile(
            PhosphorIconsRegular.deviceRotate,
            'Flip to pause',
            'Lay the phone face down to fade out and pause',
            (s) => s.flipToPause,
            cubit.setFlipToPause,
          ),
          tile(
            PhosphorIconsRegular.flipHorizontal,
            'Flip back to resume',
            'Turning it face up plays again',
            (s) => s.flipBackToResume,
            cubit.setFlipBackToResume,
            enabled: state.flipToPause,
          ),
          tile(
            PhosphorIconsRegular.vibrate,
            'Shake to shuffle',
            'A hard shake jumps to a random song in the queue',
            (s) => s.shakeToShuffle,
            cubit.setShakeToShuffle,
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text(
              'Sensors listen only while music plays. Some phones limit '
              'them when the screen is off.',
            ),
          ),
        ],
      ),
    );
  }
}
