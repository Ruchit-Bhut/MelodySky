import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/widgets/round_press_button.dart';
import '../../../core/widgets/song_artwork.dart';
import '../../history/cubit/history_cubit.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_event.dart';
import '../../player/bloc/player_state.dart';
import '../../player/widgets/player_launch.dart';
import '../models/home_summary.dart';

/// The playing song, or the one to go back to, in one short card.
class ContinueCard extends StatelessWidget {
  const ContinueCard({super.key, required this.summary});

  final HomeSummary summary;

  void _resume(BuildContext context) {
    final song = summary.lastSong;
    if (song == null) return;
    final queue = summary.queueFor(song);
    context.read<PlayerBloc>().add(
      SongsPlayRequested(
        queue.songs,
        queue.index,
        from: context.read<HistoryCubit>().state.lastPosition,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final quiet = TextStyle(fontSize: 12, color: colors.onSurfaceVariant);
    const radius = BorderRadius.all(Radius.circular(24));
    return BlocSelector<PlayerBloc, PlayerState, (Song?, bool)>(
      selector: (state) => (state.currentSong, state.isPlaying),
      builder: (context, data) {
        final (current, isPlaying) = data;
        final song = current ?? summary.lastSong;
        if (song == null) return const SizedBox.shrink();
        Widget card(VoidCallback open) => Material(
          color: theme.cardColor,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            // A wash of the accent from the corner, so it is the hero card.
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors.primary.withValues(alpha: 0.28),
                  colors.primary.withValues(alpha: 0),
                ],
              ),
            ),
            child: InkWell(
              onTap: open,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 112),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      SizedBox.square(
                        dimension: 84,
                        child: LaunchArtwork(
                          radius: 16,
                          child: SongArtwork(song: song, radius: 16),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: .min,
                          crossAxisAlignment: .stretch,
                          children: [
                            Text(
                              'Continue listening',
                              style: quiet.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: colors.primary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              song.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: quiet,
                            ),
                            const SizedBox(height: 10),
                            _Progress(song: song, playing: current != null),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      RoundPressButton(
                        size: 52,
                        label: isPlaying ? 'Pause' : 'Play',
                        onPressed: () => current == null
                            ? _resume(context)
                            : context.read<PlayerBloc>().add(
                                const PlayPauseToggled(),
                              ),
                        child: Icon(
                          isPlaying
                              ? PhosphorIconsFill.pause
                              : PhosphorIconsFill.play,
                          color: theme.cardColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        return PlayerLaunchTile(
          song: song,
          onTap: () {
            if (current == null) _resume(context);
          },
          radius: radius,
          color: theme.cardColor,
          builder: (context, open) => card(open),
        );
      },
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.song, required this.playing});

  final Song song;

  /// Whether the player has it; otherwise the saved place is shown.
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget bar(double value) => LinearProgressIndicator(
      value: value.clamp(0, 1),
      minHeight: 4,
      borderRadius: BorderRadius.circular(2),
      color: colors.primary,
      backgroundColor: colors.outline,
      semanticsLabel: 'Progress',
    );
    final length = song.duration.inMilliseconds;
    return playing
        ? BlocSelector<PlayerBloc, PlayerState, double>(
            selector: (state) => state.progress,
            builder: (context, progress) => bar(progress),
          )
        : BlocSelector<HistoryCubit, HistoryState, Duration>(
            selector: (state) => state.lastPosition,
            builder: (context, position) =>
                bar(length == 0 ? 0 : position.inMilliseconds / length),
          );
  }
}
