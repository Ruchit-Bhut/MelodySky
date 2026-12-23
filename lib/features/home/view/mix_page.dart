import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/glow_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/utils/format.dart';
import '../../library/cubit/library_cubit.dart';
import '../../library/cubit/library_state.dart';
import '../../library/widgets/song_list.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_event.dart';
import '../models/mixes.dart';

/// A mix's songs, with one button to play them all.
class MixPage extends StatelessWidget {
  const MixPage({super.key, required this.mix});

  final Mix mix;

  @override
  Widget build(BuildContext context) => GlowPage(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(mix.name)),
      body: BlocBuilder<LibraryCubit, LibraryState>(
        builder: (context, state) {
          final byId = {for (final song in state.songs) song.id: song};
          final songs = [for (final id in mix.songIds) ?byId[id]];
          return SongList(
            songs: songs,
            header: SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              sliver: SliverList.list(
                children: [
                  Text('${mix.description} · ${counted(songs.length, 'song')}'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: const Icon(PhosphorIconsFill.play),
                    label: const Text('Play'),
                    onPressed: songs.isEmpty
                        ? null
                        : () => context.read<PlayerBloc>().add(
                            SongsPlayRequested(songs, 0),
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}
