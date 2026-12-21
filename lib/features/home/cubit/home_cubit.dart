import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

import '../../../core/models/song.dart';
import '../../history/cubit/history_cubit.dart';
import '../../history/data/play_history.dart';
import '../../library/cubit/library_cubit.dart';
import '../models/home_summary.dart';
import '../models/mixes.dart';
import 'home_state.dart';

typedef _Input = ({
  List<Song> songs,
  HistoryState history,
  List<PlayRecord> records,
  MixCache? cache,
  DateTime now,
});

/// A top-level function, so it can run in another isolate.
HomeLoaded _build(_Input input) {
  final (:songs, :history, :records, :cache, :now) = input;
  final day = HistoryState.dayKey(now);
  // An empty day is tried again: the first listens may have happened since.
  final kept = cache != null && cache.day == day && cache.mixes.isNotEmpty
      ? cache
      : MixCache(day, buildMixes(songs, history.plays, records, now));
  final byId = {for (final song in songs) song.id: song};
  return HomeLoaded(HomeSummary.from(songs, history, now), [
    for (final mix in kept.mixes)
      if ([for (final id in mix.songIds) ?byId[id]] case final found
          when found.isNotEmpty)
        (mix: mix, songs: found),
  ], kept);
}

/// Builds every Home section, again when the library or the plays change.
class HomeCubit extends HydratedCubit<HomeState> {
  HomeCubit(
    this._library,
    this._history,
    this._records, {
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now,
       super(const HomeLoading()) {
    _subscriptions = [
      _library.stream.map((s) => s.songs).distinct().listen((_) => refresh()),
      // Not on every saved position, only when what is shown changes.
      _history.stream
          .map((s) => (s.recentIds, s.plays, s.lastSongId))
          .distinct()
          .listen((_) => refresh()),
    ];
    refresh();
  }

  /// From this many songs the work leaves the UI isolate.
  static const _background = 5000;

  final LibraryCubit _library;
  final HistoryCubit _history;
  final PlayHistory _records;
  final DateTime Function() _now;
  late final List<StreamSubscription<Object?>> _subscriptions;
  int _latest = 0;

  Future<void> refresh() async {
    final run = ++_latest;
    final songs = _library.state.songs;
    if (songs.isEmpty) return emit(HomeLoading(state.cache));
    final _Input input = (
      songs: songs,
      history: _history.state,
      records: _records.all(),
      cache: state.cache,
      now: _now(),
    );
    final loaded = songs.length >= _background
        ? await compute(_build, input)
        : _build(input);
    if (!isClosed && run == _latest) emit(loaded);
  }

  @override
  HomeState fromJson(Map<String, dynamic> json) {
    final day = json['day'];
    final mixes = json['mixes'];
    return HomeLoading(
      day is String && mixes is List
          ? MixCache(day, [for (final mix in mixes) ?Mix.fromJson(mix)])
          : null,
    );
  }

  @override
  Map<String, dynamic> toJson(HomeState state) {
    final cache = state.cache;
    return cache == null
        ? {}
        : {
            'day': cache.day,
            'mixes': [for (final mix in cache.mixes) mix.toJson()],
          };
  }

  @override
  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    return super.close();
  }
}
