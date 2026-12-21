import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../settings/cubit/settings_state.dart';
import '../cubit/lyrics_cubit.dart';
import '../cubit/lyrics_state.dart';

import 'lyrics_search.dart';

/// Text size, sync, refresh and remove for the lyrics on screen.
Future<void> showLyricsMenu(BuildContext context, Song song) {
  final cubit = context.read<LyricsCubit>();
  final settings = context.read<SettingsCubit>();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).cardColor,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: .min,
          children: [
            ListTile(
              leading: const Icon(PhosphorIconsRegular.textAa),
              title: const Text('Text size'),
              trailing: BlocSelector<SettingsCubit, SettingsState, LyricsSize>(
                bloc: settings,
                selector: (state) => state.lyricsSize,
                builder: (context, size) => SegmentedButton<LyricsSize>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: LyricsSize.small, label: Text('S')),
                    ButtonSegment(value: LyricsSize.medium, label: Text('M')),
                    ButtonSegment(value: LyricsSize.large, label: Text('L')),
                  ],
                  selected: {size},
                  onSelectionChanged: (picked) =>
                      settings.setLyricsSize(picked.first),
                ),
              ),
            ),
            BlocBuilder<LyricsCubit, LyricsState>(
              bloc: cubit,
              builder: (context, state) => state is LyricsSynced
                  ? _Sync(cubit: cubit, offset: state.offset)
                  : const SizedBox.shrink(),
            ),
            ListTile(
              leading: const Icon(PhosphorIconsRegular.arrowsClockwise),
              title: const Text('Refresh lyrics'),
              onTap: () {
                Navigator.pop(sheet);
                cubit.refresh();
              },
            ),
            ListTile(
              leading: const Icon(PhosphorIconsRegular.magnifyingGlass),
              title: const Text('Search lyrics'),
              onTap: () {
                Navigator.pop(sheet);
                showLyricsSearch(context, cubit, song);
              },
            ),
            ListTile(
              leading: const Icon(PhosphorIconsRegular.trash),
              title: const Text('Remove lyrics'),
              onTap: () {
                Navigator.pop(sheet);
                cubit.remove();
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// Moves this song's lyrics half a second at a time. The change is saved.
class _Sync extends StatelessWidget {
  const _Sync({required this.cubit, required this.offset});

  final LyricsCubit cubit;
  final Duration offset;

  static const _step = Duration(milliseconds: 500);

  @override
  Widget build(BuildContext context) {
    final seconds = offset.inMilliseconds / 1000;
    return ListTile(
      leading: const Icon(PhosphorIconsRegular.arrowsClockwise),
      title: const Text('Sync offset'),
      subtitle: Text(
        '${seconds > 0 ? '+' : ''}${seconds.toStringAsFixed(1)} s',
      ),
      trailing: Row(
        mainAxisSize: .min,
        children: [
          IconButton(
            tooltip: 'Lyrics 0.5 seconds earlier',
            icon: const Icon(PhosphorIconsRegular.minus),
            onPressed: () => cubit.shift(-_step),
          ),
          IconButton(
            tooltip: 'Lyrics 0.5 seconds later',
            icon: const Icon(PhosphorIconsRegular.plus),
            onPressed: () => cubit.shift(_step),
          ),
        ],
      ),
    );
  }
}
