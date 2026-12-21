import 'package:equatable/equatable.dart';

import '../../../core/models/song.dart';
import '../../history/data/play_history.dart';
import '../../memories/models/memory.dart';

class OnThisDay extends Equatable {
  const OnThisDay({
    this.label = '',
    this.songs = const [],
    this.memories = const [],
  });

  /// "A year ago", "2 years ago", "6 months ago".
  final String label;
  final List<Song> songs;

  /// Memories dated on this day, of any year.
  final List<Memory> memories;

  bool get isEmpty => songs.isEmpty && memories.isEmpty;

  @override
  List<Object?> get props => [label, songs, memories];
}

const maxSongs = 5;

/// What was played on this date in earlier years, or if there is none, six
/// months ago; plus the memories dated today.
// shortcut: only the nearest year with plays is shown, and "6 months ago" is
// the same day of the month then, not a week around it.
OnThisDay onThisDay({
  required List<PlayRecord> records,
  required Map<String, Song> songs,
  required List<Memory> memories,
  required DateTime now,
}) {
  List<Song> playedOn(DateTime day) {
    final counts = <String, int>{};
    for (final r in records) {
      final t = r.startedAt;
      if (!r.skipped &&
          t.year == day.year &&
          t.month == day.month &&
          t.day == day.day &&
          songs.containsKey(r.songId)) {
        counts[r.songId] = (counts[r.songId] ?? 0) + 1;
      }
    }
    final ids = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return [for (final id in ids.take(maxSongs)) songs[id]!];
  }

  var label = '';
  var found = <Song>[];
  final oldest = records.fold<int>(
    now.year,
    (year, r) => r.startedAt.year < year ? r.startedAt.year : year,
  );
  for (var ago = 1; ago <= now.year - oldest && found.isEmpty; ago++) {
    found = playedOn(DateTime(now.year - ago, now.month, now.day));
    label = ago == 1 ? 'A year ago' : '$ago years ago';
  }
  if (found.isEmpty) {
    found = playedOn(DateTime(now.year, now.month - 6, now.day));
    label = '6 months ago';
  }
  return OnThisDay(
    label: found.isEmpty ? '' : label,
    songs: found,
    memories: [
      for (final m in memories)
        if (m.date != null &&
            m.date!.month == now.month &&
            m.date!.day == now.day)
          m,
    ],
  );
}
