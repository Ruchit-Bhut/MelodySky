import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/glow_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/utils/format.dart';
import '../../library/cubit/library_cubit.dart';
import '../../library/cubit/library_state.dart';
import '../cubit/fix_names_cubit.dart';
import '../cubit/tag_batch_cubit.dart';
import '../data/name_fix.dart';
import '../data/tag_repository.dart';
import '../widgets/batch_dialog.dart';
import '../widgets/batch_edit_sheet.dart';

/// Reviews cleaned-up names before they are written, and sets one value on
/// several songs.
class FixNamesPage extends StatelessWidget {
  const FixNamesPage({super.key, required this.title, required this.select});

  final String title;
  final List<Song> Function(List<Song> library) select;

  /// Every row with a suggestion starts checked; [checked] replaces that.
  static Route<void> route(
    BuildContext context, {
    required String title,
    required List<Song> Function(List<Song> library) select,
    Set<String>? checked,
  }) {
    final songs = select(context.read<LibraryCubit>().state.songs);
    return MaterialPageRoute<void>(
      builder: (_) => BlocProvider(
        create: (_) => FixNamesCubit(
          checked ??
              {
                for (final song in songs)
                  if (_hasFix(song)) song.id,
              },
        ),
        child: FixNamesPage(title: title, select: select),
      ),
    );
  }

  static bool _hasFix(Song song) {
    final fix = suggestFix(song);
    return TagRepository.supports(song) &&
        (fix.title != null || fix.artist != null);
  }

  @override
  Widget build(BuildContext context) {
    final selection = context.read<FixNamesCubit>();
    return GlowPage(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(title),
          actions: [
            BlocSelector<TagBatchCubit, TagBatchState, bool>(
              selector: (state) => state.canUndo,
              builder: (context, canUndo) => canUndo
                  ? IconButton(
                      tooltip: 'Undo the last batch',
                      icon: const Icon(PhosphorIconsRegular.arrowArcLeft),
                      onPressed: () async {
                        final batch = context.read<TagBatchCubit>();
                        final messenger = ScaffoldMessenger.of(context);
                        await batch.undo();
                        messenger.showSnackBar(
                          SnackBar(content: Text(batch.state.message ?? '')),
                        );
                      },
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
        body: BlocBuilder<LibraryCubit, LibraryState>(
          builder: (context, library) {
            final songs = [
              for (final song in select(library.songs))
                if (TagRepository.supports(song)) song,
            ];
            // Songs with something to fix come first.
            songs.sort((a, b) => (_hasFix(a) ? 0 : 1) - (_hasFix(b) ? 0 : 1));
            if (songs.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No files here can be edited.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            return BlocBuilder<FixNamesCubit, Set<String>>(
              builder: (context, checked) {
                final chosen = [
                  for (final song in songs)
                    if (checked.contains(song.id)) song,
                ];
                final fixes = chosen.where(_hasFix).toList();
                return Column(
                  children: [
                    CheckboxListTile(
                      controlAffinity: ListTileControlAffinity.leading,
                      tristate: true,
                      value: chosen.isEmpty
                          ? false
                          : chosen.length == songs.length
                          ? true
                          : null,
                      title: Text(
                        chosen.length == songs.length
                            ? 'Select none'
                            : 'Select all',
                      ),
                      subtitle: Text('${chosen.length} of ${songs.length}'),
                      onChanged: (_) => chosen.length == songs.length
                          ? selection.selectNone()
                          : selection.selectAll(songs.map((s) => s.id)),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView.builder(
                        itemCount: songs.length,
                        itemBuilder: (context, i) => _Row(
                          song: songs[i],
                          checked: checked.contains(songs[i].id),
                        ),
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton(
                              onPressed: chosen.isEmpty
                                  ? null
                                  : () => showBatchEdit(context, chosen),
                              child: const Text('Set artist, album…'),
                            ),
                            FilledButton(
                              onPressed: fixes.isEmpty
                                  ? null
                                  : () => runBatch(context, [
                                      for (final song in fixes) _change(song),
                                    ]),
                              child: Text(
                                'Fix ${counted(fixes.length, 'name')}',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  static TagChange _change(Song song) {
    final fix = suggestFix(song);
    return (
      song: song,
      fields: {
        if (fix.title case final title?) 'TITLE': [title],
        if (fix.artist case final artist?) 'ARTIST': [artist],
      },
      art: null,
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.song, required this.checked});

  final Song song;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final stored = storedNames(song);
    final fix = suggestFix(song);
    return CheckboxListTile(
      controlAffinity: ListTileControlAffinity.leading,
      value: checked,
      onChanged: (_) => context.read<FixNamesCubit>().toggle(song.id),
      title: Text(
        fix.title == null ? stored.title : '${stored.title} → ${fix.title}',
      ),
      subtitle: Text(
        fix.artist == null
            ? stored.artist ?? 'Unknown artist'
            : '${stored.artist ?? 'Unknown artist'} → ${fix.artist}',
      ),
    );
  }
}
