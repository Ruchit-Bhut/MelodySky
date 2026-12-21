import 'dart:async';
import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce/hive.dart';

import '../../../core/models/song.dart';
import '../../../core/repositories/music_repository.dart';

/// A named stretch of a song.
class SavedLoop extends Equatable {
  const SavedLoop(this.name, this.a, this.b);

  static SavedLoop? fromMap(Object? map) {
    if (map case {
      'name': final String name,
      'a': final int a,
      'b': final int b,
    }) {
      return SavedLoop(
        name,
        Duration(milliseconds: a),
        Duration(milliseconds: b),
      );
    }
    return null;
  }

  final String name;
  final Duration a;
  final Duration b;

  Map<String, dynamic> toMap() => {
    'name': name,
    'a': a.inMilliseconds,
    'b': b.inMilliseconds,
  };

  @override
  List<Object?> get props => [name, a, b];
}

class PracticeState extends Equatable {
  const PracticeState({
    this.active = false,
    this.speed = 1,
    this.semitones = 0,
    this.a,
    this.b,
    this.loops = const [],
    this.keep = false,
    this.pitchSupported = true,
  });

  final bool active;
  final double speed;

  /// The key change, -6 to +6.
  final int semitones;

  /// The loop's ends; the loop runs when both are set.
  final Duration? a;
  final Duration? b;

  /// The saved loops of the current song.
  final List<SavedLoop> loops;

  /// Leaving practice mode keeps the speed and key.
  final bool keep;
  final bool pitchSupported;

  PracticeState copyWith({
    bool? active,
    double? speed,
    int? semitones,
    List<SavedLoop>? loops,
    bool? keep,
    bool? pitchSupported,
  }) => PracticeState(
    active: active ?? this.active,
    speed: speed ?? this.speed,
    semitones: semitones ?? this.semitones,
    a: a,
    b: b,
    loops: loops ?? this.loops,
    keep: keep ?? this.keep,
    pitchSupported: pitchSupported ?? this.pitchSupported,
  );

  /// Same, with the loop's ends replaced (null clears one).
  PracticeState withLoop(Duration? a, Duration? b) => PracticeState(
    active: active,
    speed: speed,
    semitones: semitones,
    a: a,
    b: b,
    loops: loops,
    keep: keep,
    pitchSupported: pitchSupported,
  );

  @override
  List<Object?> get props => [
    active,
    speed,
    semitones,
    a,
    b,
    loops,
    keep,
    pitchSupported,
  ];
}

/// Practice mode: an A-B loop, slower or faster playback, and a key change.
// shortcut: the loop is checked on the position stream, so it can run a
// fraction of a second past B before it jumps back; add a clipping source if
// that is heard.
class PracticeCubit extends Cubit<PracticeState> {
  PracticeCubit(this._repository, this._box, {required this.normalSpeed})
    : super(const PracticeState()) {
    _subscriptions = [
      _repository.currentSong.listen(_onSong),
      _repository.position.listen(_onPosition),
    ];
  }

  static const minGap = Duration(seconds: 1);
  static const minSpeed = 0.5;
  static const maxSpeed = 1.5;
  static const maxKey = 6;

  final MusicRepository _repository;

  /// Null keeps saved loops for this session only.
  final Box<dynamic>? _box;

  /// The speed from Settings, for when practice mode ends.
  final double Function() normalSpeed;

  late final List<StreamSubscription<Object?>> _subscriptions;
  String? _songId;
  DateTime _lastJump = DateTime.fromMillisecondsSinceEpoch(0);

  void enter() => emit(
    state.copyWith(
      active: true,
      speed: state.keep ? state.speed : normalSpeed(),
    ),
  );

  /// How fast the music plays now: the record turns at the same rate.
  double get playing =>
      state.active || state.keep ? state.speed : normalSpeed();

  Future<void> exit() async {
    if (!state.keep) {
      await _repository.setSpeed(normalSpeed());
      await _repository.setPitch(1);
      emit(state.copyWith(speed: 1, semitones: 0));
    }
    emit(state.copyWith(active: false).withLoop(null, null));
  }

  void setKeep(bool value) => emit(state.copyWith(keep: value));

  Future<void> setSpeed(double value) {
    // Steps of 0.05, as the slider shows them.
    final speed = ((value.clamp(minSpeed, maxSpeed) * 20).round() / 20);
    emit(state.copyWith(speed: speed));
    return _repository.setSpeed(speed);
  }

  Future<void> setSemitones(int value) async {
    final n = value.clamp(-maxKey, maxKey);
    emit(state.copyWith(semitones: n));
    if (!await _repository.setPitch(pow(2, n / 12).toDouble())) {
      emit(state.copyWith(semitones: 0, pitchSupported: false));
    }
  }

  void setA(Duration at) => emit(
    state.withLoop(
      at,
      state.b != null && state.b! - at >= minGap ? state.b : null,
    ),
  );

  void setB(Duration at) {
    final a = state.a ?? Duration.zero;
    if (at - a < minGap) return;
    emit(state.withLoop(a, at));
  }

  /// A flag dragged on the seek bar.
  void moveFlag({required bool a, required Duration to}) {
    final other = a ? state.b : state.a;
    if (other == null) return;
    final target = a
        ? Duration(
            milliseconds: to.inMilliseconds.clamp(
              0,
              (other - minGap).inMilliseconds,
            ),
          )
        : Duration(
            milliseconds: max(
              to.inMilliseconds,
              (other + minGap).inMilliseconds,
            ),
          );
    emit(a ? state.withLoop(target, state.b) : state.withLoop(state.a, target));
  }

  void clearLoop() => emit(state.withLoop(null, null));

  void saveLoop(String name) {
    final (a, b) = (state.a, state.b);
    final id = _songId;
    if (a == null || b == null || id == null) return;
    _store(id, [
      ...state.loops,
      SavedLoop(name.trim().isEmpty ? 'Loop' : name.trim(), a, b),
    ]);
  }

  void deleteLoop(SavedLoop loop) {
    final id = _songId;
    if (id != null) _store(id, [...state.loops]..remove(loop));
  }

  Future<void> applyLoop(SavedLoop loop) {
    emit(state.withLoop(loop.a, loop.b));
    return _repository.seek(loop.a);
  }

  void _store(String id, List<SavedLoop> loops) {
    emit(state.copyWith(loops: loops));
    unawaited(
      _box?.put(id, [for (final l in loops) l.toMap()]) ?? Future<void>.value(),
    );
  }

  void _onSong(Song? song) {
    final id = song?.id;
    if (id == _songId) return;
    _songId = id;
    final stored = id == null ? null : _box?.get(id);
    emit(
      state
          .copyWith(
            loops: [
              if (stored is List)
                for (final item in stored) ?SavedLoop.fromMap(item),
            ],
          )
          .withLoop(null, null),
    );
  }

  void _onPosition(Duration position) {
    final (a, b) = (state.a, state.b);
    if (!state.active || a == null || b == null || position < b) return;
    final now = DateTime.now();
    // The position keeps reporting until the jump lands.
    if (now.difference(_lastJump) < const Duration(milliseconds: 500)) return;
    _lastJump = now;
    unawaited(_repository.seek(a));
  }

  @override
  Future<void> close() async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    return super.close();
  }
}
