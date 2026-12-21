import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../settings/cubit/settings_cubit.dart';
import '../cubit/albums_cubit.dart';
import '../models/album.dart';

/// Playlists | Albums, then the sort and Grid | Shelf for albums.
class AlbumsHeader extends StatelessWidget {
  const AlbumsHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final albums = context.read<AlbumsCubit>();
    final settings = context.read<SettingsCubit>();
    final showAlbums = context.select((AlbumsCubit c) => c.state.showAlbums);
    final sort = context.select((AlbumsCubit c) => c.state.sort);
    final shelf = context.select((SettingsCubit c) => c.state.albumShelf);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('Playlists')),
              ButtonSegment(value: true, label: Text('Albums')),
            ],
            selected: {showAlbums},
            onSelectionChanged: (s) => albums.setShowAlbums(s.first),
          ),
          if (showAlbums)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Flexible(
                    child: PopupMenuButton<AlbumSort>(
                      tooltip: 'Sort albums',
                      initialValue: sort,
                      onSelected: albums.setSort,
                      itemBuilder: (_) => [
                        for (final s in AlbumSort.values)
                          PopupMenuItem(value: s, child: Text(s.label)),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(PhosphorIconsRegular.sortAscending),
                            const SizedBox(width: 8),
                            Flexible(child: Text(sort.label)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: false,
                        icon: Icon(PhosphorIconsRegular.squaresFour),
                        tooltip: 'Grid',
                      ),
                      ButtonSegment(
                        value: true,
                        icon: Icon(PhosphorIconsRegular.books),
                        tooltip: 'Shelf',
                      ),
                    ],
                    selected: {shelf},
                    onSelectionChanged: (s) => settings.setAlbumShelf(s.first),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
