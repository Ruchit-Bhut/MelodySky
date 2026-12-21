import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/utils/format.dart';
import '../../../core/widgets/collapsing_search_app_bar.dart';
import '../../../core/widgets/container_transform.dart';
import '../../../core/widgets/floating_nav_bar.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../albums/cubit/albums_cubit.dart';
import '../../albums/widgets/album_rows.dart';
import '../../albums/widgets/albums_header.dart';
import '../../albums/widgets/letter_index.dart';
import '../../library/cubit/library_cubit.dart';
import '../../memories/view/memories_page.dart';
import '../../library/cubit/library_state.dart';
import '../../search/data/search_scope.dart';
import '../../shell/widgets/tab_scroll_controller.dart';
import '../cubit/playlists_cubit.dart';
import '../widgets/new_playlist_dialog.dart';
import 'playlist_page.dart';

/// The Library tab: the user's playlists and albums.
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, required this.index});

  final int index;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final _geometry = AlbumRowGeometry();

  void _open(BuildContext context, VoidCallback open) {
    final library = context.read<LibraryCubit>();
    if (library.state.status != LibraryStatus.loaded) library.load();
    open();
  }

  Future<void> _create(BuildContext context) async {
    final cubit = context.read<PlaylistsCubit>();
    final name = await askPlaylistName(context);
    if (name != null) cubit.create(name);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: TabScrollController(
        index: widget.index,
        snap: CollapsingSearchAppBar.collapseRange(context),
        builder: (context, controller) =>
            BlocBuilder<PlaylistsCubit, PlaylistsState>(
              builder: (context, state) {
                final songs = state.playlists.fold(
                  0,
                  (total, p) => total + p.songIds.length,
                );
                final showAlbums = context.select(
                  (AlbumsCubit c) => c.state.showAlbums,
                );
                return StaggerScope(
                  child: Stack(
                    children: [
                      CustomScrollView(
                        controller: controller,
                        slivers: [
                          CollapsingSearchAppBar(
                            title: 'Library',
                            hint: 'Search your library',
                            scope: SearchScope.playlists,
                            subtitle: state.playlists.isEmpty
                                ? 'No playlists yet'
                                : '${counted(state.playlists.length, 'playlist')} · '
                                      '${counted(songs, 'song')}',
                            icon: PhosphorIconsRegular.musicNotes,
                          ),
                          const SliverToBoxAdapter(child: AlbumsHeader()),
                          if (showAlbums)
                            SliverPadding(
                              padding: const EdgeInsets.only(
                                bottom: kFloatingNavBarSpace,
                              ),
                              sliver: AlbumRows(geometry: _geometry),
                            )
                          else
                            SliverPadding(
                              padding: const EdgeInsets.only(
                                bottom: kFloatingNavBarSpace,
                              ),
                              sliver: SliverList.list(
                                children: [
                                  ListTile(
                                    leading: const Icon(
                                      PhosphorIconsRegular.note,
                                    ),
                                    title: const Text('Memories'),
                                    onTap: () =>
                                        Navigator.of(context)
                                            .push(MemoriesPage.route()),
                                  ),
                                  PressScale(
                                    child: ListTile(
                                      leading: const Icon(
                                        PhosphorIconsRegular.plus,
                                      ),
                                      title: const Text('New playlist'),
                                      onTap: () => _create(context),
                                    ),
                                  ),
                                  for (final (i, playlist)
                                      in state.playlists.indexed)
                                    StaggerIn(
                                      key: ValueKey(playlist.id),
                                      index: i,
                                      child: ContainerTransform(
                                        page: (_) =>
                                            PlaylistPage(id: playlist.id),
                                        closed: (context, open) => ListTile(
                                          leading: const Icon(
                                            PhosphorIconsRegular.queue,
                                          ),
                                          title: Text(playlist.name),
                                          subtitle: Text(
                                            counted(
                                              playlist.songIds.length,
                                              'song',
                                            ),
                                          ),
                                          onTap: () => _open(context, open),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      LetterIndex(controller: controller, geometry: _geometry),
                    ],
                  ),
                );
              },
            ),
      ),
    );
  }
}
