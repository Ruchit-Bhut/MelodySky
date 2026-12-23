import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/theme/motion.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../../core/widgets/song_artwork.dart';
import '../bloc/player_bloc.dart';
import '../bloc/player_event.dart';
import '../bloc/player_state.dart';

/// The "Next songs" header and list, as slivers.
/// [limit] shows only that many, followed by a "Show all" row.
class UpNextList extends StatefulWidget {
  const UpNextList({super.key, this.limit, this.onShowAll, this.onPlayed});

  final int? limit;
  final VoidCallback? onShowAll;

  /// Called after a tap starts a song.
  final VoidCallback? onPlayed;

  @override
  State<UpNextList> createState() => _UpNextListState();
}

class _UpNextListState extends State<UpNextList> {
  /// The songs are fading away before they are cleared.
  bool _clearing = false;

  void _clear() {
    if (Motion.of(context).reduced) {
      context.read<PlayerBloc>().add(const QueueCleared());
    } else {
      setState(() => _clearing = true);
    }
  }

  void _cleared() {
    if (!_clearing) return;
    context.read<PlayerBloc>().add(const QueueCleared());
    setState(() => _clearing = false);
  }

  void _remove(BuildContext context, int index, Song song) {
    final bloc = context.read<PlayerBloc>()..add(QueueItemRemoved(index));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Removed "${song.title}"'),
          // With an action, snack bars otherwise stay until dismissed.
          persist: false,
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => bloc.add(QueueItemRestored(index, song)),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<PlayerBloc, PlayerState>(
      buildWhen: (previous, current) =>
          !listEquals(previous.queue, current.queue) ||
          previous.currentIndex != current.currentIndex,
      builder: (context, state) {
        final UpNextList(:limit, :onShowAll) = widget;
        final songs = state.upNext;
        final shown = limit == null || songs.length <= limit
            ? songs.length
            : limit;
        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: RouteReveal(
                order: 4,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            'Next songs',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 20,
                              fontWeight: FontWeight.w500,
                              fontVariations: const [
                                FontVariation('wght', 500),
                              ],
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.onSurface,
                        ),
                        onPressed: songs.isEmpty ? null : _clear,
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (songs.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'Nothing up next. Play a folder or playlist to fill your '
                    'queue.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              )
            else
              SliverAnimatedOpacity(
                opacity: _clearing ? 0 : 1,
                duration: Motion.of(context).normal,
                curve: Motion.exit,
                onEnd: _cleared,
                sliver: SliverReorderableList(
                  itemCount: shown,
                  // A dragged row lifts a little.
                  proxyDecorator: (child, _, animation) => ScaleTransition(
                    scale: animation.drive(
                      Tween(
                        begin: 1.0,
                        end: 1.03,
                      ).chain(CurveTween(curve: Motion.standard)),
                    ),
                    // Rows are see-through; the lifted one needs a backdrop.
                    child: Material(
                      color: theme.scaffoldBackgroundColor,
                      child: child,
                    ),
                  ),
                  onReorderItem: (oldIndex, newIndex) => context
                      .read<PlayerBloc>()
                      .add(QueueReordered(oldIndex, newIndex)),
                  itemBuilder: (context, index) {
                    final song = songs[index];
                    return ReorderableDelayedDragStartListener(
                      key: ValueKey(song.id),
                      index: index,
                      child: Dismissible(
                        key: ValueKey(song.id),
                        direction: DismissDirection.endToStart,
                        movementDuration: Motion.of(context).normal,
                        resizeDuration: Motion.of(context).normal,
                        onDismissed: (_) => _remove(context, index, song),
                        background: ColoredBox(
                          color: theme.colorScheme.secondaryContainer,
                          child: const Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: EdgeInsets.only(right: 24),
                              child: Icon(PhosphorIconsRegular.trash),
                            ),
                          ),
                        ),
                        child: _QueueTile(
                          song: song,
                          index: index,
                          onPlayed: widget.onPlayed,
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (songs.length > shown && onShowAll != null)
              SliverToBoxAdapter(
                child: ListTile(
                  title: Text('Show all (${songs.length})'),
                  trailing: const Icon(PhosphorIconsRegular.caretRight),
                  onTap: onShowAll,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _QueueTile extends StatelessWidget {
  const _QueueTile({
    required this.song,
    required this.index,
    required this.onPlayed,
  });

  final Song song;
  final int index;
  final VoidCallback? onPlayed;

  @override
  Widget build(BuildContext context) {
    // Its own Material, so the ripple and the drag handle have a surface.
    return Material(
      type: MaterialType.transparency,
      child: PressScale(
        child: ListTile(
          leading: SizedBox.square(
            dimension: 52,
            child: SongArtwork(song: song, radius: 10),
          ),
          title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            song.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Row(
            mainAxisSize: .min,
            children: [
              Text(formatTime(song.duration)),
              ReorderableDragStartListener(
                index: index,
                child: Semantics(
                  label: 'Drag to reorder ${song.title}',
                  child: const SizedBox.square(
                    dimension: 48,
                    child: Icon(PhosphorIconsRegular.dotsSixVertical),
                  ),
                ),
              ),
            ],
          ),
          contentPadding: const EdgeInsets.only(left: 24, right: 4),
          onTap: () {
            context.read<PlayerBloc>().add(QueueItemTapped(index));
            onPlayed?.call();
          },
        ),
      ),
    );
  }
}
