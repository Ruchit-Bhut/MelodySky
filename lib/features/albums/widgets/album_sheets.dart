import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/utils/format.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_event.dart';
import '../models/album.dart';

/// The album's facts and a Play button. Pops true for Play.
Future<bool?> showAlbumSheet(BuildContext context, Album album) =>
    showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: .start,
            children: [
              Text(album.name, style: Theme.of(context).textTheme.titleLarge),
              Text(album.artist),
              const SizedBox(height: 4),
              Text(
                '${counted(album.songs.length, 'song')} · '
                '${album.duration.inMinutes} min',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, true),
                icon: const Icon(PhosphorIconsFill.play),
                label: const Text('Play'),
              ),
            ],
          ),
        ),
      ),
    );

/// Long press: put the album in the queue.
// shortcut: no "edit info" or "go to artist"; the tag editor works on songs
// and there is no artist page yet.
Future<void> showAlbumMenu(BuildContext context, Album album) {
  final player = context.read<PlayerBloc>();
  final messenger = ScaffoldMessenger.of(context);
  void queue({required bool next}) {
    final state = player.state;
    if (state.queue.isEmpty) {
      player.add(SongsPlayRequested(album.songs, 0));
      return;
    }
    final start = next ? 0 : state.upNext.length;
    for (final (i, song) in album.songs.indexed) {
      player.add(QueueItemRestored(start + i, song));
    }
    messenger.showSnackBar(
      SnackBar(content: Text('Added ${counted(album.songs.length, 'song')}')),
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text(album.name), subtitle: Text(album.artist)),
          ListTile(
            leading: const Icon(PhosphorIconsRegular.playlist),
            title: const Text('Play next'),
            onTap: () {
              Navigator.pop(context);
              queue(next: true);
            },
          ),
          ListTile(
            leading: const Icon(PhosphorIconsRegular.queue),
            title: const Text('Add to queue'),
            onTap: () {
              Navigator.pop(context);
              queue(next: false);
            },
          ),
        ],
      ),
    ),
  );
}
