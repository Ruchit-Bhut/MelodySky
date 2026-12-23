import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/glow_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/theme/motion.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../../core/widgets/skeletons.dart';
import '../../library/cubit/library_cubit.dart';
import '../../library/cubit/library_state.dart';
import '../../library/widgets/song_list.dart';
import '../cubit/playlists_cubit.dart';

class PlaylistPage extends StatelessWidget {
  const PlaylistPage({super.key, required this.id});

  final String id;

  Future<void> _delete(BuildContext context, String name) async {
    final cubit = context.read<PlaylistsCubit>();
    final navigator = Navigator.of(context);
    final delete = await showMotionDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "$name"?'),
        content: const Text('The songs stay on your phone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (delete != true) return;
    navigator.pop();
    cubit.delete(id);
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<PlaylistsCubit, PlaylistsState, Playlist?>(
      selector: (state) => state.byId(id),
      builder: (context, playlist) {
        if (playlist == null) return const Scaffold();
        return GlowPage(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: Text(playlist.name),
              actions: [
                IconButton(
                  tooltip: 'Delete playlist',
                  icon: const Icon(PhosphorIconsRegular.trash),
                  onPressed: () => _delete(context, playlist.name),
                ),
              ],
            ),
            body: BlocBuilder<LibraryCubit, LibraryState>(
              builder: (context, library) {
                Widget crossfade(Widget child) => AnimatedSwitcher(
                  duration: Motion.of(context).normal,
                  child: child,
                );
                if (library.status == LibraryStatus.loading) {
                  return crossfade(const ListSkeleton());
                }
                final byId = {for (final song in library.songs) song.id: song};
                // Songs that are gone or hidden are left out, not deleted.
                final songs = <Song>[
                  for (final songId in playlist.songIds) ?byId[songId],
                ];
                return crossfade(
                  SongList(
                    songs: songs,
                    emptyText: 'Add songs from the player menu.',
                    onRemove: (song) =>
                        context.read<PlaylistsCubit>().removeSong(id, song.id),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
