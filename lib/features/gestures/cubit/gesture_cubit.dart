import 'dart:async';
import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

import '../../../core/repositories/music_repository.dart';

class GestureState extends Equatable {
  const GestureState({
    this.flipToPause = false,
    this.flipBackToResume = false,
    this.shakeToShuffle = false,
  });

  final bool flipToPause;
  final bool flipBackToResume;
  final bool shakeToShuffle;

  GestureState copyWith({
    bool? flipToPause,
    bool? flipBackToResume,
    bool? shakeToShuffle,
  }) => GestureState(
    flipToPause: flipToPause ?? this.flipToPause,
    flipBackToResume: flipBackToResume ?? this.flipBackToResume,
    shakeToShuffle: shakeToShuffle ?? this.shakeToShuffle,
  );

  @override
  List<Object?> get props => [flipToPause, flipBackToResume, shakeToShuffle];
}

/// Flip to pause and shake to shuffle. A sensor is listened to only while the
/// music plays and its gesture is on.
// shortcut: no proximity check and a fixed shake strength; add a proximity
// plugin or a sensitivity setting if false triggers show up.
class GestureCubit extends HydratedCubit<GestureState> {
  GestureCubit(
    this._repository, {
    required this.faceUp,
    required this.shakes,
    this.haptic = HapticFeedback.mediumImpact,
    Random? random,
  }) : _random = random ?? Random(),
       super(const GestureState()) {
    _playing = _repository.isPlaying.listen((playing) {
      _isPlaying = playing;
      // A pause by the flip is over once the user plays by hand.
      if (playing) _pausedByFlip = false;
      _sync();
    });
    _queue = _repository.playQueue.listen((queue) {
      _queueLength = queue.songs.length;
      _queueIndex = queue.index;
    });
  }

  static const face = Duration(milliseconds: 800);
  static const cooldown = Duration(seconds: 3);
  static const down = -8.5;
  static const fade = Duration(milliseconds: 500);

  final MusicRepository _repository;

  /// Gravity on the screen's axis, in m/s²: negative when it faces down.
  final Stream<double> Function() faceUp;
  final Stream<void> Function() shakes;
  final void Function() haptic;
  final Random _random;

  late final StreamSubscription<bool> _playing;
  late final StreamSubscription<Object?> _queue;
  StreamSubscription<double>? _z;
  StreamSubscription<void>? _shake;
  Timer? _faceTimer;
  DateTime _lastShake = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isPlaying = false;
  bool _pausedByFlip = false;
  bool _flatDown = false;
  int _queueLength = 0;
  int _queueIndex = 0;

  void setFlipToPause(bool value) {
    emit(state.copyWith(flipToPause: value));
    _sync();
  }

  void setFlipBackToResume(bool value) {
    emit(state.copyWith(flipBackToResume: value));
    _sync();
  }

  void setShakeToShuffle(bool value) {
    emit(state.copyWith(shakeToShuffle: value));
    _sync();
  }

  // Flip back to resume needs the sensor while paused too, but only after a
  // flip pause.
  void _sync() {
    final flip =
        state.flipToPause &&
        (_isPlaying || (_pausedByFlip && state.flipBackToResume));
    if (flip && _z == null) {
      _z = faceUp().listen(_onZ, onError: (Object _) {});
    } else if (!flip) {
      _z?.cancel();
      _z = null;
      _faceTimer?.cancel();
      _flatDown = false;
    }
    final shake = state.shakeToShuffle && _isPlaying;
    if (shake && _shake == null) {
      _shake = shakes().listen((_) => shuffleNext(), onError: (Object _) {});
    } else if (!shake) {
      _shake?.cancel();
      _shake = null;
    }
  }

  void _onZ(double z) {
    final isDown = z < down;
    if (isDown == _flatDown) return;
    _flatDown = isDown;
    _faceTimer?.cancel();
    if (isDown) {
      if (_isPlaying) _faceTimer = Timer(face, _flipPause);
    } else if (_pausedByFlip && state.flipBackToResume) {
      _pausedByFlip = false;
      unawaited(_repository.play());
    }
  }

  Future<void> _flipPause() async {
    _pausedByFlip = true;
    final volume = _repository.volume;
    for (var i = 1; i <= 10; i++) {
      await Future<void>.delayed(fade ~/ 10);
      await _repository.setVolume(volume * (1 - i / 10));
    }
    await _repository.pause();
    await _repository.setVolume(volume);
  }

  /// A random other song in the queue, with one shake in [cooldown].
  Future<void> shuffleNext() async {
    final now = DateTime.now();
    if (now.difference(_lastShake) < cooldown || _queueLength < 2) return;
    _lastShake = now;
    haptic();
    var next = _random.nextInt(_queueLength - 1);
    if (next >= _queueIndex) next++;
    await _repository.skipToIndex(next);
  }

  @override
  GestureState? fromJson(Map<String, dynamic> json) => GestureState(
    flipToPause: json['flipToPause'] == true,
    flipBackToResume: json['flipBackToResume'] == true,
    shakeToShuffle: json['shakeToShuffle'] == true,
  );

  @override
  Map<String, dynamic>? toJson(GestureState state) => {
    'flipToPause': state.flipToPause,
    'flipBackToResume': state.flipBackToResume,
    'shakeToShuffle': state.shakeToShuffle,
  };

  @override
  Future<void> close() async {
    _faceTimer?.cancel();
    await _z?.cancel();
    await _shake?.cancel();
    await _playing.cancel();
    await _queue.cancel();
    return super.close();
  }
}
