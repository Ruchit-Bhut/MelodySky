import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/repositories/music_repository.dart';
import '../../../core/theme/motion.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../library/cubit/library_cubit.dart';
import '../cubit/tag_batch_cubit.dart';
import '../data/tag_repository.dart';

/// Applies [changes] behind a progress bar, then offers to undo them.
Future<void> runBatch(BuildContext context, List<TagChange> changes) async {
  final batch = context.read<TagBatchCubit>()..reset();
  final messenger = ScaffoldMessenger.of(context);
  unawaited(batch.apply(changes));
  await showMotionDialog<void>(
    context: context,
    builder: (_) => const _BatchDialog(),
  );
  final state = batch.state;
  if (state.status != TagBatchStatus.done || !state.canUndo) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(state.message!),
      persist: false,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          await batch.undo();
          messenger.showSnackBar(
            SnackBar(content: Text(batch.state.message ?? 'Undone')),
          );
        },
      ),
    ),
  );
}

class _BatchDialog extends StatelessWidget {
  const _BatchDialog();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<TagBatchCubit, TagBatchState>(
        builder: (context, state) {
          final running =
              state.status == TagBatchStatus.idle ||
              state.status == TagBatchStatus.running;
          return PopScope(
            canPop: !running,
            child: AlertDialog(
              title: Text(running ? 'Updating your songs' : 'Finished'),
              content: AnimatedSize(
                duration: Motion.of(context).normal,
                child: running
                    ? Column(
                        mainAxisSize: .min,
                        spacing: 12,
                        children: [
                          LinearProgressIndicator(
                            value: state.total == 0
                                ? null
                                : state.done / state.total,
                          ),
                          Text('${state.done} of ${state.total}'),
                        ],
                      )
                    : Text(state.message ?? ''),
              ),
              actions: running
                  ? null
                  : [
                      if (state.canUndo)
                        TextButton(
                          onPressed: context.read<TagBatchCubit>().undo,
                          child: const Text('Undo'),
                        ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ],
            ),
          );
        },
      );
}

/// Gives every song in [folder] that has no cover the picture lying there.
Future<void> useFolderImage(BuildContext context, String folder) async {
  final tags = context.read<TagRepository>();
  final repository = context.read<MusicRepository>();
  final messenger = ScaffoldMessenger.of(context);
  final library = context.read<LibraryCubit>();
  void say(String text) =>
      messenger.showSnackBar(SnackBar(content: Text(text)));
  try {
    final art = await tags.folderImage(folder);
    if (art == null) return say('No cover picture in this folder.');
    await library.load();
    final songs = [
      for (final song in library.state.songs)
        if (song.folder == folder &&
            TagRepository.supports(song) &&
            await repository.artwork(song) == null)
          song,
    ];
    if (songs.isEmpty) return say('Every song here has a cover already.');
    if (!context.mounted) return;
    final add = await showMotionDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Use folder image?'),
        content: Column(
          mainAxisSize: .min,
          spacing: 12,
          children: [
            Image.memory(art, height: 160),
            Text(
              'It will be saved into ${counted(songs.length, 'song')} '
              'without a cover.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Use it'),
          ),
        ],
      ),
    );
    if (add != true || !context.mounted) return;
    await runBatch(context, [
      for (final song in songs) (song: song, fields: {}, art: art),
    ]);
  } catch (_) {
    say('Could not use the folder image.');
  }
}
