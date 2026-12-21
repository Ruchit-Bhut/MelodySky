import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/equalizer_bars.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../../core/widgets/song_artwork.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_event.dart';
import '../../player/bloc/player_state.dart';
import '../../player/widgets/player_launch.dart';
import '../../player/widgets/player_options_sheet.dart';

/// Songs of a folder, album or artist. Tapping one plays from there.
class SongList extends StatelessWidget {
  const SongList({
    super.key,
    required this.songs,
    this.header,
    this.padding = EdgeInsets.zero,
    this.emptyText = 'No songs here.',
    this.onRemove,
  });

  final List<Song> songs;

  /// A sliver shown above the songs.
  final Widget? header;
  final EdgeInsets padding;
  final String emptyText;

  /// Adds a remove button to every row.
  final ValueChanged<Song>? onRemove;

  @override
  Widget build(BuildContext context) {
    return StaggerScope(
      child: CustomScrollView(
        slivers: [
          ?header,
          if (songs.isEmpty)
            SliverFillRemaining(child: Center(child: Text(emptyText)))
          else
            SliverPadding(
              padding: padding,
              sliver: SliverList.builder(
                itemCount: songs.length,
                itemBuilder: (context, index) {
                  return StaggerIn(
                    index: index,
                    child: SongRow(
                      songs: songs,
                      index: index,
                      trailing: onRemove == null
                          ? Text(formatTime(songs[index].duration))
                          : IconButton(
                              tooltip: 'Remove ${songs[index].title}',
                              icon: const Icon(
                                PhosphorIconsRegular.minusCircle,
                              ),
                              onPressed: () => onRemove!(songs[index]),
                            ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// A song with its cover. Tapping it plays [songs] from there.
class SongRow extends StatelessWidget {
  const SongRow({
    super.key,
    required this.songs,
    required this.index,
    this.trailing,
  });

  final List<Song> songs;
  final int index;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final song = songs[index];
    return PlayerLaunchTile(
      song: song,
      onTap: () =>
          context.read<PlayerBloc>().add(SongsPlayRequested(songs, index)),
      builder: (context, open) => ListTile(
        leading: SizedBox.square(
          dimension: 48,
          child: LaunchArtwork(
            radius: 8,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SongArtwork(song: song),
                // Moving bars over the cover of the playing song.
                BlocSelector<PlayerBloc, PlayerState, bool?>(
                  selector: (state) =>
                      state.currentSong?.id == song.id ? state.isPlaying : null,
                  builder: (context, playing) => playing == null
                      ? const SizedBox.shrink()
                      : ColoredBox(
                          color: Theme.of(context).cardColor
                              .withValues(alpha: 0.75),
                          child: Center(child: EqualizerBars(playing: playing)),
                        ),
                ),
              ],
            ),
          ),
        ),
        title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          song.artist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: trailing,
        onTap: open,
        onLongPress: () => showSongMenu(context, song),
      ),
    );
  }
}
