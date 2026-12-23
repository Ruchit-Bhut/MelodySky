import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/glow_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/utils/format.dart';
import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';

class HiddenFoldersPage extends StatelessWidget {
  const HiddenFoldersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return GlowPage(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Hidden folders')),
        body: BlocBuilder<SettingsCubit, SettingsState>(
          buildWhen: (previous, current) =>
              previous.excludedFolders != current.excludedFolders,
          builder: (context, state) {
            if (state.excludedFolders.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No hidden folders. Long-press any folder to hide it.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            return ListView(
              children: [
                for (final folder in state.excludedFolders)
                  ListTile(
                    leading: const Icon(PhosphorIconsRegular.folderDashed),
                    title: Text(folderName(folder)),
                    subtitle: Text(folder),
                    trailing: IconButton(
                      tooltip: 'Show this folder again',
                      icon: const Icon(PhosphorIconsRegular.x),
                      onPressed: () => context
                          .read<SettingsCubit>()
                          .removeExcludedFolder(folder),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
