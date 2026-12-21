import 'package:equatable/equatable.dart';

import '../../../core/models/song.dart';
import '../../history/cubit/history_cubit.dart';

typedef FolderSongs = ({String path, List<Song> songs});

/// What the Home screen shows, worked out from the library and the history.
class HomeSummary extends Equatable {
  const HomeSummary._({
    required this.songs,
    required this.lastSong,
    required this.recentlyPlayed,
    required this.mostPlayed,
    required this.recentlyAdded,
    required this.folders,
  });

  factory HomeSummary.from(
    List<Song> songs,
    HistoryState history,
    DateTime now,
  ) {
    final byId = {for (final song in songs) song.id: song};
    int plays(Song song) => history.plays[song.id] ?? 0;

    final mostPlayed = [
      for (final song in songs)
        if (plays(song) > 0) song,
    ]..sort((a, b) => plays(b).compareTo(plays(a)));

    final monthAgo = now.subtract(const Duration(days: 30));
    final added = [
      for (final song in songs)
        if (song.dateAdded?.isAfter(monthAgo) ?? false) song,
    ]..sort((a, b) => b.dateAdded!.compareTo(a.dateAdded!));

    final grouped = <String, List<Song>>{};
    final played = <String, int>{};
    for (final song in songs) {
      final folder = song.folder;
      if (folder == null) continue;
      (grouped[folder] ??= []).add(song);
      played[folder] = (played[folder] ?? 0) + plays(song);
    }
    String name(String path) => path.split('/').last.toLowerCase();
    // Most listened to first, then the biggest.
    final folders =
        [
          for (final MapEntry(:key, :value) in grouped.entries)
            (path: key, songs: value),
        ]..sort((a, b) {
          var order = played[b.path]!.compareTo(played[a.path]!);
          if (order == 0) order = b.songs.length.compareTo(a.songs.length);
          return order != 0 ? order : name(a.path).compareTo(name(b.path));
        });

    return HomeSummary._(
      songs: songs,
      lastSong: byId[history.lastSongId],
      recentlyPlayed: [for (final id in history.recentIds) ?byId[id]],
      mostPlayed: mostPlayed.take(20).toList(),
      recentlyAdded: added,
      folders: folders,
    );
  }

  final List<Song> songs;
  final Song? lastSong;
  final List<Song> recentlyPlayed;
  final List<Song> mostPlayed;
  final List<Song> recentlyAdded;
  final List<FolderSongs> folders;

  @override
  List<Object?> get props => [
    songs,
    lastSong,
    recentlyPlayed,
    mostPlayed,
    recentlyAdded,
    folders,
  ];

  /// What plays on from [song]: its folder, or the whole library.
  ({List<Song> songs, int index}) queueFor(Song song) {
    final folder = folders.where((f) => f.path == song.folder).firstOrNull;
    final queue = folder?.songs ?? songs;
    return (songs: queue, index: queue.indexWhere((s) => s.id == song.id));
  }
}

/// 0m, 45m, 3h 20m.
String listeningTime(Duration time) => time.inHours == 0
    ? '${time.inMinutes}m'
    : '${time.inHours}h ${time.inMinutes % 60}m';
