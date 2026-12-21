import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

import '../../../core/models/song.dart';
import '../../../core/repositories/music_repository.dart';
import '../data/play_history.dart';

class HistoryState extends Equatable {
  const HistoryState({
    this.recentIds = const [],
    this.plays = const {},
    this.secondsByDay = const {},
    this.lastSongId,
    this.lastPosition = Duration.zero,
  });

  /// Newest first.
  final List<String> recentIds;

  /// Song id to the number of times it was played.
  final Map<String, int> plays;

  /// Listening time per day, keyed like 2026-12-14.
  final Map<String, int> secondsByDay;

  /// What "Continue listening" goes back to.
  final String? lastSongId;
  final Duration lastPosition;

  /// Since Monday.
  Duration timeThisWeek(DateTime now) {
    var seconds = 0;
    for (var back = 0; back < now.weekday; back++) {
      seconds += secondsByDay[dayKey(now, back)] ?? 0;
    }
    return Duration(seconds: seconds);
  }

  static String dayKey(DateTime now, [int daysBack = 0]) => DateTime(
    now.year,
    now.month,
    now.day - daysBack,
  ).toIso8601String().substring(0, 10);

  HistoryState copyWith({
    List<String>? recentIds,
    Map<String, int>? plays,
    Map<String, int>? secondsByDay,
    String? lastSongId,
    Duration? lastPosition,
  }) => HistoryState(
    recentIds: recentIds ?? this.recentIds,
    plays: plays ?? this.plays,
    secondsByDay: secondsByDay ?? this.secondsByDay,
    lastSongId: lastSongId ?? this.lastSongId,
    lastPosition: lastPosition ?? this.lastPosition,
  );

  @override
  List<Object?> get props => [
    recentIds,
    plays,
    secondsByDay,
    lastSongId,
    lastPosition,
  ];
}

/// Watches what actually plays. A play counts after 30 seconds of listening,
/// or half of a shorter song. Leaving a song before that is logged as a skip.
class HistoryCubit extends HydratedCubit<HistoryState> {
  HistoryCubit(
    MusicRepository repository, {
    this.history,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now,
       super(const HistoryState()) {
    _subscriptions = [
      repository.currentSong.listen(_onSong, onError: addError),
      repository.isPlaying.listen(_onPlaying, onError: addError),
      repository.position.listen(_onPosition, onError: addError),
    ];
  }

  static const _recentLimit = 20;
  static const _countAfter = Duration(seconds: 30);

  /// How close to either end a jump back means the song started over.
  static const _edge = Duration(seconds: 3);

  /// A bigger jump between two positions is a seek, not listening.
  static const _maxStep = Duration(seconds: 3);
  static const _saveEvery = Duration(seconds: 5);

  final PlayHistory? history;
  final DateTime Function() _now;
  late final List<StreamSubscription<Object?>> _subscriptions;

  Song? _song;
  bool _playing = false;
  bool _counted = false;
  DateTime? _startedAt;
  Duration _position = Duration.zero;
  Duration _listened = Duration.zero;

  /// Listening not yet written to the state.
  Duration _unsaved = Duration.zero;

  void _onSong(Song? song) {
    if (song?.id == _song?.id) return;
    _finish();
    _song = song;
    _position = Duration.zero;
  }

  /// Ends one listen of the current song, ready for the next.
  void _finish() {
    _save();
    if (!_counted && _listened > Duration.zero) _record(skipped: true);
    _counted = false;
    _startedAt = null;
    _listened = _unsaved = Duration.zero;
  }

  void _record({bool skipped = false}) {
    final song = _song;
    final startedAt = _startedAt;
    if (song == null || startedAt == null) return;
    history
        ?.save(
          PlayRecord(
            songId: song.id,
            title: song.title,
            artist: song.artist,
            folderPath: song.folder,
            startedAt: startedAt,
            listened: _listened,
            skipped: skipped,
          ),
        )
        .catchError(addError);
  }

  void _onPlaying(bool playing) {
    _playing = playing;
    if (!playing) _save();
  }

  void _onPosition(Duration position) {
    final previous = _position;
    final step = position - previous;
    _position = position;
    final song = _song;
    if (song == null) return;
    // Repeating one song: each time round is its own listen.
    if (song.duration > Duration.zero &&
        position < _edge &&
        previous >= song.duration - _edge &&
        step < Duration.zero) {
      _finish();
    }
    if (!_playing || step <= Duration.zero || step > _maxStep) return;
    _startedAt ??= _now();
    _listened += step;
    _unsaved += step;
    final half = song.duration ~/ 2;
    final needed = half > Duration.zero && half < _countAfter
        ? half
        : _countAfter;
    if (!_counted && _listened >= needed) {
      _counted = true;
      emit(
        state.copyWith(
          recentIds: [
            song.id,
            for (final id in state.recentIds)
              if (id != song.id) id,
          ].take(_recentLimit).toList(),
          plays: {...state.plays, song.id: (state.plays[song.id] ?? 0) + 1},
        ),
      );
      _save();
    } else if (_unsaved >= _saveEvery) {
      _save();
    }
  }

  // Keeps disk writes to one every few seconds.
  void _save() {
    final song = _song;
    final seconds = _unsaved.inSeconds;
    if (song == null || !_counted && seconds == 0) return;
    if (_counted) _record();
    _unsaved -= Duration(seconds: seconds);
    final now = _now();
    final today = HistoryState.dayKey(now);
    final week = {
      for (var back = 0; back < 7; back++) HistoryState.dayKey(now, back),
    };
    emit(
      state.copyWith(
        lastSongId: _counted ? song.id : null,
        lastPosition: _counted ? _position : null,
        secondsByDay: {
          for (final MapEntry(:key, :value) in state.secondsByDay.entries)
            if (week.contains(key)) key: value,
          if (seconds > 0) today: (state.secondsByDay[today] ?? 0) + seconds,
        },
      ),
    );
  }

  @override
  HistoryState fromJson(Map<String, dynamic> json) {
    Map<String, int> counts(Object? value) => value is Map
        ? {
            for (final MapEntry(:key, :value) in value.entries)
              if (key is String && value is int) key: value,
          }
        : const {};
    final recent = json['recent'];
    final last = json['lastSong'];
    final position = json['lastPositionMs'];
    return HistoryState(
      recentIds: recent is List
          ? recent.whereType<String>().toList()
          : const [],
      plays: counts(json['plays']),
      secondsByDay: counts(json['seconds']),
      lastSongId: last is String ? last : null,
      lastPosition: Duration(milliseconds: position is int ? position : 0),
    );
  }

  @override
  Map<String, dynamic> toJson(HistoryState state) => {
    'recent': state.recentIds,
    'plays': state.plays,
    'seconds': state.secondsByDay,
    'lastSong': state.lastSongId,
    'lastPositionMs': state.lastPosition.inMilliseconds,
  };

  @override
  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    return super.close();
  }
}
