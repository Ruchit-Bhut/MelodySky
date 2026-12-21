import 'package:equatable/equatable.dart';

import '../../../core/models/song.dart';

enum AlbumSort {
  artist('Artist'),
  title('Title'),
  recent('Recently added'),
  mostPlayed('Most played');

  const AlbumSort(this.label);

  final String label;

  /// The letter index fits only the sorts by name.
  bool get indexed => this == artist || this == title;
}

class Album extends Equatable {
  const Album({
    required this.name,
    required this.artist,
    required this.songs,
    this.addedAt,
    this.plays = 0,
  });

  final String name;
  final String artist;
  final List<Song> songs;
  final DateTime? addedAt;
  final int plays;

  Duration get duration =>
      songs.fold(Duration.zero, (total, s) => total + s.duration);

  /// The letter the list is indexed under; one bucket for the rest.
  String letter(AlbumSort sort) {
    final text = (sort == AlbumSort.artist ? artist : name).trim();
    final first = text.isEmpty ? '#' : text[0].toUpperCase();
    return RegExp('[A-Z]').hasMatch(first) ? first : '#';
  }

  @override
  List<Object?> get props => [name, artist, songs, addedAt, plays];
}

// shortcut: songs group by album name alone and keep library order, as songs
// carry no track number or album artist; add them to the model if albums
// with the same name from different artists ever collide.
List<Album> buildAlbums(
  List<Song> songs,
  Map<String, int> plays,
  AlbumSort sort,
) {
  final groups = <String, List<Song>>{};
  for (final song in songs) {
    final name = song.album?.trim() ?? '';
    if (name.isEmpty) continue;
    (groups[name.toLowerCase()] ??= []).add(song);
  }
  final albums = [
    for (final group in groups.values)
      Album(
        name: group.first.album!.trim(),
        artist: group.map((s) => s.artist.toLowerCase()).toSet().length == 1
            ? group.first.artist
            : 'Various artists',
        songs: group,
        addedAt: group
            .map((s) => s.dateAdded)
            .whereType<DateTime>()
            .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a),
        plays: group.fold(0, (total, s) => total + (plays[s.id] ?? 0)),
      ),
  ];
  int byName(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());
  albums.sort(
    (a, b) => switch (sort) {
      AlbumSort.artist =>
        byName(a.artist, b.artist) != 0
            ? byName(a.artist, b.artist)
            : byName(a.name, b.name),
      AlbumSort.title => byName(a.name, b.name),
      AlbumSort.recent => (b.addedAt ?? DateTime(0)).compareTo(
        a.addedAt ?? DateTime(0),
      ),
      AlbumSort.mostPlayed => b.plays.compareTo(a.plays),
    },
  );
  return albums;
}
