import 'package:equatable/equatable.dart';

import '../../history/data/play_history.dart';

/// A song, artist or folder with how often it came up.
class Tally extends Equatable {
  const Tally(this.key, this.name, this.count, {this.detail = ''});

  /// The song id, artist name or folder path.
  final String key;
  final String name;
  final String detail;
  final int count;

  @override
  List<Object?> get props => [key, name, detail, count];
}

/// Everything the stats page and Wrapped show.
class ListeningStats extends Equatable {
  const ListeningStats({
    this.time = Duration.zero,
    this.plays = 0,
    this.uniqueSongs = 0,
    this.songs = const [],
    this.artists = const [],
    this.folders = const [],
    this.skipped = const [],
    this.byHour = const [],
    this.weekendPlays = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
  });

  /// Totals cover [from] up to [to]. Streaks always look at every record.
  factory ListeningStats.of(
    List<PlayRecord> records, {
    required DateTime now,
    DateTime? from,
    DateTime? to,
  }) {
    final inPeriod = [
      for (final record in records)
        if ((from == null || !record.startedAt.isBefore(from)) &&
            (to == null || record.startedAt.isBefore(to)))
          record,
    ];
    final played = [
      for (final record in inPeriod)
        if (!record.skipped) record,
    ];
    final byHour = List.filled(24, 0);
    for (final record in played) {
      byHour[record.startedAt.hour]++;
    }
    final (current, longest) = _streaks(records, now);
    return ListeningStats(
      // Time spent on skipped songs was still listening.
      time: inPeriod.fold(Duration.zero, (sum, r) => sum + r.listened),
      plays: played.length,
      uniqueSongs: {for (final record in played) record.songId}.length,
      songs: _top(played, 10, (r) => r.songId, (r) => r.title, (r) => r.artist),
      artists: _top(
        played,
        5,
        (r) => r.artist == 'Unknown artist' ? null : r.artist,
        (r) => r.artist,
      ),
      folders: _top(
        played,
        5,
        (r) => r.folderPath,
        (r) => r.folderPath!.split('/').last,
      ),
      skipped: _top(
        [
          for (final record in inPeriod)
            if (record.skipped) record,
        ],
        5,
        (r) => r.songId,
        (r) => r.title,
        (r) => r.artist,
      ),
      byHour: byHour,
      weekendPlays: played
          .where((r) => r.startedAt.weekday >= DateTime.saturday)
          .length,
      currentStreak: current,
      longestStreak: longest,
    );
  }

  final Duration time;
  final int plays;
  final int uniqueSongs;
  final List<Tally> songs;
  final List<Tally> artists;
  final List<Tally> folders;
  final List<Tally> skipped;

  /// Plays by the hour they started, 0 to 23.
  final List<int> byHour;

  /// Plays that started on a Saturday or Sunday.
  final int weekendPlays;
  final int currentStreak;
  final int longestStreak;

  /// The busiest hour, or null before anything is played.
  int? get peakHour {
    int? peak;
    for (final (hour, count) in byHour.indexed) {
      if (count > 0 && (peak == null || count > byHour[peak])) peak = hour;
    }
    return peak;
  }

  /// "Night owl" from 10 pm to 5 am, "Early riser" from 5 to 9 am, when at
  /// least 40% of plays fall there; else "Weekend listener" when half of them
  /// fall on the two weekend days.
  String get personality {
    var night = 0;
    var early = 0;
    for (final (hour, count) in byHour.indexed) {
      if (hour >= 22 || hour < 5) night += count;
      if (hour >= 5 && hour < 9) early += count;
    }
    if (plays > 0 && night >= early && night * 5 >= plays * 2) {
      return 'Night owl';
    }
    if (plays > 0 && early * 5 >= plays * 2) return 'Early riser';
    if (plays > 0 && weekendPlays * 2 >= plays) return 'Weekend listener';
    return 'All-day listener';
  }

  static List<Tally> _top(
    List<PlayRecord> records,
    int limit,
    String? Function(PlayRecord) key,
    String Function(PlayRecord) name, [
    String Function(PlayRecord)? detail,
  ]) {
    final counts = <String, int>{};
    final times = <String, Duration>{};
    final newest = <String, PlayRecord>{};
    for (final record in records) {
      final id = key(record);
      if (id == null || id.isEmpty) continue;
      counts[id] = (counts[id] ?? 0) + 1;
      times[id] = (times[id] ?? Duration.zero) + record.listened;
      final seen = newest[id];
      if (seen == null || record.startedAt.isAfter(seen.startedAt)) {
        newest[id] = record;
      }
    }
    // Ties go to the one listened to longer.
    final ids = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : times[b]!.compareTo(times[a]!);
      });
    return [
      for (final id in ids.take(limit))
        Tally(
          id,
          name(newest[id]!),
          counts[id]!,
          detail: detail?.call(newest[id]!) ?? '',
        ),
    ];
  }

  // Days are counted in UTC so a clock change never breaks a streak.
  static (int, int) _streaks(List<PlayRecord> records, DateTime now) {
    int day(DateTime at) =>
        DateTime.utc(at.year, at.month, at.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    final days = {
      for (final record in records)
        if (!record.skipped) day(record.startedAt),
    };
    var longest = 0;
    for (final start in days) {
      if (days.contains(start - 1)) continue;
      var length = 1;
      while (days.contains(start + length)) {
        length++;
      }
      if (length > longest) longest = length;
    }
    // Still running if today has no play yet but yesterday did.
    var end = day(now);
    if (!days.contains(end)) end--;
    var current = 0;
    while (days.contains(end - current)) {
      current++;
    }
    return (current, longest);
  }

  @override
  List<Object?> get props => [
    time,
    plays,
    uniqueSongs,
    songs,
    artists,
    folders,
    skipped,
    byHour,
    weekendPlays,
    currentStreak,
    longestStreak,
  ];
}
