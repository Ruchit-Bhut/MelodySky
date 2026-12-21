import 'song.dart';

enum RepeatMode { off, all, one }

/// The songs in the order they play, and which one is playing.
typedef PlayQueue = ({List<Song> songs, int index});

typedef PlayModes = ({bool shuffle, RepeatMode repeat});

/// Turning shuffle off: puts [upcoming] back in [original] order, continuing
/// from [current] and wrapping around.
List<Song> restoreOrder(
  List<Song> upcoming,
  List<Song> original,
  Song current,
) {
  final position = {
    for (final (index, song) in original.indexed) song.id: index,
  };
  final start = position[current.id] ?? -1;
  int rank(Song song) {
    final at = position[song.id] ?? original.length;
    return at > start ? at - start : at - start + original.length + 1;
  }

  return [...upcoming]..sort((a, b) => rank(a).compareTo(rank(b)));
}
