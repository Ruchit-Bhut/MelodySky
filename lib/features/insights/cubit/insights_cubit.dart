import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/song.dart';
import '../../../core/utils/display_name.dart';
import '../../history/data/play_history.dart';
import '../../library/cubit/library_cubit.dart';
import '../../stats/cubit/listening_stats.dart';
import '../../wrapped/models/wrapped_period.dart';
import 'insights_state.dart';

/// Songs that look like the same recording: one cleaned title and lengths
/// within two seconds.
List<String> duplicatesIn(List<Song> songs) {
  final named = <String, List<Song>>{};
  for (final song in songs) {
    // The title is already the cleaned one.
    (named[song.title.toLowerCase()] ??= []).add(song);
  }
  return [
    for (final same in named.values)
      if (same.length > 1)
        for (final song in same)
          if (same.any(
            (other) =>
                other != song &&
                (other.duration - song.duration).abs() <=
                    const Duration(seconds: 2),
          ))
            song.id,
  ];
}

ListeningStats _statsOf(
  (List<PlayRecord> records, DateTime now, DateTime? from) input,
) => ListeningStats.of(input.$1, now: input.$2, from: input.$3);

class InsightsCubit extends Cubit<InsightsState> {
  InsightsCubit(
    this._history,
    this._library,
    this._artwork, {
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now,
       super(const InsightsState()) {
    _songs = _library.stream
        .map((s) => s.songs)
        .distinct()
        .listen((_) => refresh());
    refresh();
  }

  final PlayHistory _history;
  final LibraryCubit _library;
  final Future<Uint8List?> Function(Song song) _artwork;
  final DateTime Function() _now;
  late final StreamSubscription<List<Song>> _songs;

  List<PlayRecord> _records = const [];

  /// Song id to whether it has art. Asked once while the app runs.
  final _hasArt = <String, bool>{};
  bool _checking = false;

  /// Longer histories are counted away from the screen's thread.
  static const _big = 5000;

  /// Reads the history and the library again.
  void refresh() {
    final songs = _library.state.songs;
    final byId = {for (final song in songs) song.id: song};
    _records = [for (final record in _history.all()) _named(record, byId)];
    final now = _now();
    bool ready(WrappedPeriod period) =>
        !_history.wasSeen(_dismissed(period)) &&
        _records
                .where(
                  (r) =>
                      !r.skipped &&
                      !r.startedAt.isBefore(period.from) &&
                      r.startedAt.isBefore(period.to),
                )
                .length >=
            WrappedPeriod.minPlays;
    emit(
      state.copyWith(
        hasHistory: _records.isNotEmpty,
        totalSongs: songs.length,
        health: LibraryHealth(
          noArt: _missingArt(songs),
          unchecked: songs.where((s) => !_hasArt.containsKey(s.id)).length,
          unknownArtist: [
            for (final song in songs)
              if (song.artistMissing) song.id,
          ],
          messyNames: [
            for (final song in songs)
              if (song.rawTitle != null) song.id,
          ],
          duplicates: duplicatesIn(songs),
        ),
        wrapped: [
          WrappedPeriod.lastMonth(now),
          WrappedPeriod.lastYear(now),
        ].where(ready).toList(),
      ),
    );
    _count();
  }

  /// A record kept the names of its day; show the ones used now.
  PlayRecord _named(PlayRecord record, Map<String, Song> byId) {
    final song = byId[record.songId];
    final name = song != null
        ? (title: song.title, artist: song.artist)
        : DisplayNameFormatter.format(
            title: record.title,
            artist: record.artist,
            folder: record.folderPath,
          );
    return PlayRecord(
      songId: record.songId,
      title: name.title,
      artist: name.artist,
      folderPath: record.folderPath,
      startedAt: record.startedAt,
      listened: record.listened,
      skipped: record.skipped,
    );
  }

  Future<void> _count() async {
    final period = state.period;
    final now = _now();
    final input = (_records, now, period.start(now));
    if (_records.length < _big) {
      return emit(state.copyWith(stats: _statsOf(input)));
    }
    final stats = await compute(_statsOf, input);
    // Another period may have been picked meanwhile.
    if (!isClosed && state.period == period) {
      emit(state.copyWith(stats: stats));
    }
  }

  void select(InsightsPeriod period) {
    emit(state.copyWith(period: period));
    _count();
  }

  static String _dismissed(WrappedPeriod period) => 'insights:${period.id}';

  Future<void> dismissWrapped(WrappedPeriod period) async {
    await _history.markSeen(_dismissed(period));
    emit(
      state.copyWith(
        wrapped: [
          for (final other in state.wrapped)
            if (other != period) other,
        ],
      ),
    );
  }

  List<String> _missingArt(List<Song> songs) => [
    for (final song in songs)
      if (_hasArt[song.id] == false) song.id,
  ];

  // shortcut: opens every file once per app run; ask MediaStore for a flag or
  // keep the answers on disk if large libraries make this slow.
  Future<void> checkArtwork() async {
    if (_checking) return;
    _checking = true;
    final songs = _library.state.songs;
    final todo = [
      for (final song in songs)
        if (!_hasArt.containsKey(song.id)) song,
    ];
    for (var i = 0; i < todo.length && !isClosed; i++) {
      try {
        _hasArt[todo[i].id] = await _artwork(todo[i]) != null;
      } catch (error, stackTrace) {
        // A file that cannot be read is not counted as missing art.
        _hasArt[todo[i].id] = true;
        if (!isClosed) addError(error, stackTrace);
      }
      if (!isClosed && (i % 50 == 49 || i == todo.length - 1)) {
        emit(
          state.copyWith(
            health: state.health.copyWith(
              noArt: _missingArt(songs),
              unchecked: todo.length - 1 - i,
            ),
          ),
        );
      }
    }
    _checking = false;
  }

  @override
  Future<void> close() async {
    await _songs.cancel();
    return super.close();
  }
}
