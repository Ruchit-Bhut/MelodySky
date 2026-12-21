import 'package:equatable/equatable.dart';

import '../../../core/models/song.dart';
import '../../../core/utils/format.dart';
import '../../playlists/cubit/playlists_cubit.dart';
import 'search_scope.dart';

// shortcut: covers Latin accents only; add a Unicode folding package if other
// scripts need it.
const _accented =
    'àáâãäåāăąçćĉċčďđèéêëēĕėęěĝğġģĥħìíîïĩīĭįıĵķĺļľŀłñńņňòóôõöøōŏőŕŗřśŝşšţťŧùúûüũūŭůűųŵýÿŷźżž';
const _plain =
    'aaaaaaaaacccccddeeeeeeeeegggghhiiiiiiiiijklllllnnnnooooooooorrrsssstttuuuuuuuuuuwyyyzzz';

/// Lower case without accents, keeping for every kept character its place in
/// [text], so a match can be highlighted in the original.
(String, List<int>) foldWithPlaces(String text) {
  final folded = StringBuffer();
  final places = <int>[];
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    // Accents typed as separate marks.
    if (unit >= 0x300 && unit <= 0x36f) continue;
    var char = text[i].toLowerCase();
    // Lowering İ gives two characters.
    if (char.length != 1) char = char[0];
    final at = _accented.indexOf(char);
    folded.write(at < 0 ? char : _plain[at]);
    places.add(i);
  }
  return (folded.toString(), places);
}

String fold(String text) => foldWithPlaces(text).$1;

List<String> wordsOf(String query) =>
    fold(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

bool _startsAWord(String text, String word) {
  for (var at = text.indexOf(word); at >= 0; at = text.indexOf(word, at + 1)) {
    if (at == 0 || !_letterOrDigit.hasMatch(text[at - 1])) return true;
  }
  return false;
}

/// Higher is better; 0 is no match. Every word must be somewhere in [fields].
/// Starting with the query beats matching word starts, which beats containing
/// it; at equal rank a hit in the name (the first field) wins.
int score(List<String> fields, List<String> words) {
  if (words.isEmpty) return 0;
  for (final word in words) {
    if (!fields.any((f) => f.contains(word))) return 0;
  }
  final query = words.join(' ');
  final rank = fields.any((f) => f.startsWith(query))
      ? 3
      : words.every((w) => fields.any((f) => _startsAWord(f, w)))
      ? 2
      : 1;
  final inName = words.any(fields.first.contains);
  return rank * 2 + (inName ? 1 : 0);
}

/// A folder, artist, album or playlist that matched.
class SearchGroup extends Equatable {
  const SearchGroup({
    required this.kind,
    required this.id,
    required this.name,
    required this.count,
  });

  final SearchScope kind;

  /// The folder path, artist, album or playlist id.
  final String id;
  final String name;

  /// Songs in it.
  final int count;

  @override
  List<Object?> get props => [kind, id, name, count];
}

class SearchResults extends Equatable {
  const SearchResults({
    this.songs = const [],
    this.folders = const [],
    this.artists = const [],
    this.albums = const [],
    this.playlists = const [],
    this.top,
  });

  final List<Song> songs;
  final List<SearchGroup> folders;
  final List<SearchGroup> artists;
  final List<SearchGroup> albums;
  final List<SearchGroup> playlists;

  /// The best single match: a [Song] or a [SearchGroup].
  final Object? top;

  bool get isEmpty =>
      songs.isEmpty &&
      folders.isEmpty &&
      artists.isEmpty &&
      albums.isEmpty &&
      playlists.isEmpty;

  /// The sections shown for [scope]. A top result belongs to "All" only.
  SearchResults only(SearchScope scope) => scope == SearchScope.all
      ? this
      : SearchResults(
          songs: scope.includes(SearchScope.songs) ? songs : const [],
          folders: scope.includes(SearchScope.folders) ? folders : const [],
          artists: scope.includes(SearchScope.artists) ? artists : const [],
          albums: scope.includes(SearchScope.albums) ? albums : const [],
          playlists: scope.includes(SearchScope.playlists)
              ? playlists
              : const [],
        );

  @override
  List<Object?> get props => [songs, folders, artists, albums, playlists, top];
}

typedef SearchInput = ({
  List<Song> songs,
  List<Playlist> playlists,
  String query,
});

/// Sorted best first; equal matches keep their order.
List<T> _ranked<T>(Iterable<(int, T)> scored) {
  final list = [
    for (final (i, (score, item)) in scored.indexed)
      if (score > 0) (score, i, item),
  ]..sort((a, b) => a.$1 != b.$1 ? b.$1 - a.$1 : a.$2 - b.$2);
  return [for (final (_, _, item) in list) item];
}

/// A top-level function, so it can run in another isolate.
SearchResults search(SearchInput input) {
  final words = wordsOf(input.query);
  if (words.isEmpty) return const SearchResults();

  final folders = <String, int>{};
  final artists = <String, int>{};
  final albums = <String, int>{};
  final songs = <(int, Song)>[];
  for (final song in input.songs) {
    final folder = song.folder;
    final album = song.album;
    if (folder != null) folders[folder] = (folders[folder] ?? 0) + 1;
    artists[song.artist] = (artists[song.artist] ?? 0) + 1;
    if (album != null) albums[album] = (albums[album] ?? 0) + 1;
    songs.add((
      score([
        fold(song.title),
        fold(song.artist),
        fold(album ?? ''),
        fold(folder == null ? '' : folderName(folder)),
        fold(song.path?.split('/').last ?? ''),
      ], words),
      song,
    ));
  }

  final best = <(int, Object)>[];
  List<SearchGroup> groups(SearchScope kind, Iterable<SearchGroup> all) {
    final sorted = all.toList()
      ..sort((a, b) => fold(a.name).compareTo(fold(b.name)));
    final found = _ranked([
      for (final group in sorted) (score([fold(group.name)], words), group),
    ]);
    if (found.isNotEmpty) {
      best.add((score([fold(found.first.name)], words), found.first));
    }
    return found;
  }

  final foundSongs = _ranked(songs);
  if (foundSongs.isNotEmpty) {
    final first = foundSongs.first;
    best.add((songs.firstWhere((s) => s.$2 == first).$1, first));
  }
  final found = (
    folders: groups(SearchScope.folders, [
      for (final MapEntry(:key, :value) in folders.entries)
        SearchGroup(
          kind: SearchScope.folders,
          id: key,
          name: folderName(key),
          count: value,
        ),
    ]),
    artists: groups(SearchScope.artists, [
      for (final MapEntry(:key, :value) in artists.entries)
        SearchGroup(
          kind: SearchScope.artists,
          id: key,
          name: key,
          count: value,
        ),
    ]),
    albums: groups(SearchScope.albums, [
      for (final MapEntry(:key, :value) in albums.entries)
        SearchGroup(kind: SearchScope.albums, id: key, name: key, count: value),
    ]),
    playlists: groups(SearchScope.playlists, [
      for (final playlist in input.playlists)
        SearchGroup(
          kind: SearchScope.playlists,
          id: playlist.id,
          name: playlist.name,
          count: playlist.songIds.length,
        ),
    ]),
  );

  return SearchResults(
    songs: foundSongs,
    folders: found.folders,
    artists: found.artists,
    albums: found.albums,
    playlists: found.playlists,
    top: _ranked(best).firstOrNull,
  );
}
