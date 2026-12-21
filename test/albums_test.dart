import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/albums/models/album.dart';

Song song(String id, String album, String artist, {DateTime? added}) => Song(
  id: id,
  title: 't$id',
  artist: artist,
  album: album,
  duration: const Duration(minutes: 3),
  dateAdded: added,
);

void main() {
  final songs = [
    song('1', 'Zed', 'Beta', added: DateTime(2026, 1, 1)),
    song('2', 'Alpha', 'Gamma', added: DateTime(2026, 3, 1)),
    song('3', 'alpha ', 'Delta', added: DateTime(2026, 2, 1)),
    song('4', '', 'None'),
  ];

  test('groups by album name, skips songs without one', () {
    final albums = buildAlbums(songs, {'1': 5}, AlbumSort.title);
    expect(albums.map((a) => a.name), ['Alpha', 'Zed']);
    expect(albums.first.songs, hasLength(2));
    expect(albums.first.artist, 'Various artists');
    expect(albums.last.artist, 'Beta');
  });

  test('sorts by artist, recent and most played', () {
    expect(
      buildAlbums(songs, {}, AlbumSort.artist).map((a) => a.name),
      ['Zed', 'Alpha'], // Beta before Various artists
    );
    expect(buildAlbums(songs, {}, AlbumSort.recent).map((a) => a.name), [
      'Alpha',
      'Zed',
    ]);
    expect(
      buildAlbums(songs, {'1': 5}, AlbumSort.mostPlayed).first.name,
      'Zed',
    );
  });

  test('letters fall into one bucket for names that do not start with one', () {
    final a = buildAlbums([song('1', '1989', 'X')], {}, AlbumSort.title).single;
    expect(a.letter(AlbumSort.title), '#');
    expect(a.letter(AlbumSort.artist), 'X');
  });
}
