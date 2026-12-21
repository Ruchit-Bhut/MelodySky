import 'package:equatable/equatable.dart';

import '../../stats/cubit/listening_stats.dart';
import '../../wrapped/models/wrapped_period.dart';

enum InsightsPeriod {
  week('Week'),
  month('Month'),
  year('Year'),
  all('All time');

  const InsightsPeriod(this.label);
  final String label;

  /// Weeks start on Monday.
  DateTime? start(DateTime now) => switch (this) {
    week => DateTime(now.year, now.month, now.day - now.weekday + 1),
    month => DateTime(now.year, now.month),
    year => DateTime(now.year),
    all => null,
  };
}

/// Songs that could do with tidying, by id.
class LibraryHealth extends Equatable {
  const LibraryHealth({
    this.noArt = const [],
    this.unknownArtist = const [],
    this.messyNames = const [],
    this.duplicates = const [],
    this.unchecked = 0,
  });

  final List<String> noArt;
  final List<String> unknownArtist;
  final List<String> messyNames;

  /// Copies sit next to each other.
  final List<String> duplicates;

  /// Songs whose art has not been looked at yet.
  final int unchecked;

  LibraryHealth copyWith({List<String>? noArt, int? unchecked}) =>
      LibraryHealth(
        noArt: noArt ?? this.noArt,
        unknownArtist: unknownArtist,
        messyNames: messyNames,
        duplicates: duplicates,
        unchecked: unchecked ?? this.unchecked,
      );

  @override
  List<Object?> get props => [
    noArt,
    unknownArtist,
    messyNames,
    duplicates,
    unchecked,
  ];
}

class InsightsState extends Equatable {
  const InsightsState({
    this.period = InsightsPeriod.week,
    this.stats = const ListeningStats(),
    this.hasHistory = false,
    this.totalSongs = 0,
    this.health = const LibraryHealth(),
    this.wrapped = const [],
  });

  final InsightsPeriod period;
  final ListeningStats stats;

  /// False until something has been played, in any period.
  final bool hasHistory;
  final int totalSongs;
  final LibraryHealth health;

  /// The Wrapped stories with enough listening behind them.
  final List<WrappedPeriod> wrapped;

  InsightsState copyWith({
    InsightsPeriod? period,
    ListeningStats? stats,
    bool? hasHistory,
    int? totalSongs,
    LibraryHealth? health,
    List<WrappedPeriod>? wrapped,
  }) => InsightsState(
    period: period ?? this.period,
    stats: stats ?? this.stats,
    hasHistory: hasHistory ?? this.hasHistory,
    totalSongs: totalSongs ?? this.totalSongs,
    health: health ?? this.health,
    wrapped: wrapped ?? this.wrapped,
  );

  @override
  List<Object?> get props => [
    period,
    stats,
    hasHistory,
    totalSongs,
    health,
    wrapped,
  ];
}
