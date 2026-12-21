import '../../../core/models/song.dart';
import '../../../core/utils/display_name.dart';

/// What "Fix names" would write into a file. A null field stays as it is.
typedef NameFix = ({String? title, String? artist});

/// The title and artist the file holds now, as read by the library.
({String title, String? artist}) storedNames(Song song) => (
  title: song.rawTitle ?? song.title,
  artist: song.artistMissing ? null : song.rawArtist ?? song.artist,
);

/// The folder's name is only a guess, so it is never written into a file.
NameFix suggestFix(Song song) {
  final stored = storedNames(song);
  final clean = DisplayNameFormatter.format(
    title: stored.title,
    artist: stored.artist,
  );
  return (
    title: clean.title == stored.title ? null : clean.title,
    artist:
        clean.artist == DisplayNameFormatter.unknownArtist ||
            clean.artist == stored.artist
        ? null
        : clean.artist,
  );
}
