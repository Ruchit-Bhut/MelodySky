import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../settings/cubit/settings_cubit.dart';
import '../../settings/cubit/settings_state.dart';
import '../../settings/widgets/settings_tile.dart';
import '../../../core/widgets/squash_switch.dart';

/// The festivals that can be turned off one by one.
const festivalNames = {
  'navratri': 'Navratri',
  'diwali': 'Diwali',
  'uttarayan': 'Uttarayan',
  'holi': 'Holi',
  'christmas': 'Christmas',
  'newyear': 'New Year',
};

/// Settings > Appearance: all decorations, and each festival.
class FestivalSettings extends StatelessWidget {
  const FestivalSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsCubit>();
    return Column(
      children: [
        BlocSelector<SettingsCubit, SettingsState, bool>(
          selector: (state) => state.festivalDecorations,
          builder: (context, on) => SettingsTile(
            icon: PhosphorIconsRegular.confetti,
            title: 'Festival decorations',
            subtitle: 'Small touches on the festival days',
            onTap: () => settings.setFestivalDecorations(!on),
            trailing: SquashSwitch(
              value: on,
              onChanged: settings.setFestivalDecorations,
            ),
          ),
        ),
        BlocSelector<SettingsCubit, SettingsState, bool>(
          selector: (state) => state.festivalDecorations,
          builder: (context, on) => SettingsTile(
            icon: PhosphorIconsRegular.listChecks,
            title: 'Choose festivals',
            onTap: on
                ? () => showModalBottomSheet<void>(
                    context: context,
                    builder: (_) => BlocProvider.value(
                      value: settings,
                      child: const _FestivalList(),
                    ),
                  )
                : null,
            trailing: const Icon(PhosphorIconsRegular.caretRight),
          ),
        ),
      ],
    );
  }
}

class _FestivalList extends StatelessWidget {
  const _FestivalList();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<SettingsCubit, SettingsState>(
        buildWhen: (a, b) => a.disabledFestivals != b.disabledFestivals,
        builder: (context, state) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final MapEntry(:key, :value) in festivalNames.entries)
                SquashSwitchTile(
                  title: Text(value),
                  value: !state.disabledFestivals.contains(key),
                  onChanged: (on) =>
                      context.read<SettingsCubit>().setFestivalEnabled(key, on),
                ),
            ],
          ),
        ),
      );
}
