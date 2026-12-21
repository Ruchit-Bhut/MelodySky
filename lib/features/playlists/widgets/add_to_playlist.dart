import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/theme/motion.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../cubit/playlists_cubit.dart';
import 'new_playlist_dialog.dart';

/// Lets the user pick a playlist for [song], or make one.
Future<void> showAddToPlaylist(BuildContext context, Song song) async {
  final cubit = context.read<PlaylistsCubit>();
  final messenger = ScaffoldMessenger.of(context);
  // An empty id means "make a new one".
  final picked = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      child: StaggerScope(
        step: Motion.of(context).sheetStagger,
        child: ListView(
          shrinkWrap: true,
          children: [
            StaggerIn(
              index: 0,
              child: ListTile(
                leading: const Icon(PhosphorIconsRegular.plus),
                title: const Text('New playlist'),
                onTap: () => Navigator.pop(context, ''),
              ),
            ),
            for (final (i, playlist) in cubit.state.playlists.indexed)
              StaggerIn(
                index: i + 1,
                child: ListTile(
                  leading: const Icon(PhosphorIconsRegular.queue),
                  title: Text(playlist.name),
                  onTap: () => Navigator.pop(context, playlist.id),
                ),
              ),
          ],
        ),
      ),
    ),
  );
  if (picked == null) return;

  var id = picked;
  if (id.isEmpty) {
    if (!context.mounted) return;
    final name = await askPlaylistName(context);
    final created = name == null ? null : cubit.create(name);
    if (created == null) return;
    id = created;
  }
  final added = cubit.addSong(id, song.id);
  final name = cubit.state.byId(id)?.name;
  messenger.showSnackBar(
    SnackBar(content: Text(added ? 'Added to $name' : 'Already in $name')),
  );
}
