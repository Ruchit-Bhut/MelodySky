import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/repositories/music_repository.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_state.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../settings/cubit/settings_state.dart';
import 'sleep_timer_state.dart';

/// Pauses the music after a while, fading it out first.
class SleepTimerCubit extends Cubit<SleepTimerState> {
  SleepTimerCubit(
    this._repository,
    this._player,
    this._settings, {
    required this.shakes,
  }) : super(const SleepTimerOff()) {
    _previous = _player.state;
    _setting = _default = _settings.state.defaultSleepTimer;
    _subscriptions = [
      _player.stream.listen(_onPlayer),
      _settings.stream.listen(_onSettings),
      _repository.extendRequests.listen((_) => extend()),
    ];
  }

  static const step = Duration(milliseconds: 500);
  static const fade = Duration(seconds: 30);
  static const extension = Duration(minutes: 5);

  /// Closer to the end than this, a new song means the last one finished.
  static const _songEnd = Duration(seconds: 2);

  final MusicRepository _repository;
  final PlayerBloc _player;
  final SettingsCubit _settings;

  /// Listened to only while a timer runs, to save the sensor.
  final Stream<void> Function() shakes;

  late final List<StreamSubscription<Object?>> _subscriptions;
  StreamSubscription<void>? _shake;
  late PlayerState _previous;

  Duration? _setting;

  /// The default timer from Settings, until turned off for this session.
  Duration? _default;
  Timer? _timer;
  DateTime? _deadline;
  bool _endOfSong = false;
  double? _volumeBeforeFade;

  void start(Duration after) {
    _endOfSong = false;
    _deadline = clock.now().add(after);
    _run();
  }

  void startEndOfSong() {
    _endOfSong = true;
    _deadline = null;
    _run();
  }

  void extend() {
    if (state is SleepTimerOff) return;
    start((state.remaining ?? Duration.zero) + extension);
  }

  void cancel() {
    _default = null;
    _stop();
    _restoreVolume();
    emit(const SleepTimerOff());
  }

  void _run() {
    _timer?.cancel();
    _timer = Timer.periodic(step, (_) => _tick());
    _listenForShakes();
    _tick();
  }

  void _tick() {
    final player = _player.state;
    final Duration? left = !_endOfSong
        ? _deadline!.difference(clock.now())
        : player.duration > Duration.zero
        ? player.duration - player.position
        : null;

    if (left != null && left <= (_endOfSong ? step : Duration.zero)) {
      _finish();
      return;
    }
    // Rounded up, so the countdown never shows 0:00 while still playing.
    final shown = left == null
        ? null
        : Duration(seconds: (left.inMilliseconds / 1000).ceil());

    if (left != null && left <= fade) {
      final volume = _volumeBeforeFade ??= _repository.volume;
      _repository.setVolume(volume * left.inMilliseconds / fade.inMilliseconds);
      emit(SleepTimerFading(shown!, endOfSong: _endOfSong));
    } else {
      _restoreVolume();
      emit(SleepTimerRunning(shown, endOfSong: _endOfSong));
    }
  }

  Future<void> _finish() async {
    _stop();
    emit(const SleepTimerOff());
    // Paused first, so the restored volume is not heard.
    await _repository.pause();
    _restoreVolume();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _shake?.cancel();
    _shake = null;
  }

  void _restoreVolume() {
    final volume = _volumeBeforeFade;
    if (volume == null) return;
    _volumeBeforeFade = null;
    _repository.setVolume(volume);
  }

  void _listenForShakes() {
    if (!_settings.state.shakeToExtend) {
      _shake?.cancel();
      _shake = null;
      return;
    }
    // A phone without a motion sensor just cannot shake.
    _shake ??= shakes().listen((_) => extend(), onError: (Object _) {});
  }

  void _onPlayer(PlayerState player) {
    final previous = _previous;
    _previous = player;

    if (_timer != null && _endOfSong) {
      // The next song, or this one starting over.
      final moved =
          player.currentSong?.id != previous.currentSong?.id ||
          player.position < previous.position;
      if (moved && previous.duration - previous.position <= _songEnd) {
        _finish();
      }
    }

    final after = _default;
    if (after != null && _timer == null && player.isPlaying) {
      if (!previous.isPlaying) start(after);
    }
  }

  void _onSettings(SettingsState settings) {
    final after = settings.defaultSleepTimer;
    // Only a change of this setting counts, so "Turn off" stays off.
    if (after != _setting) {
      _setting = _default = after;
      if (after == null) {
        cancel();
      } else if (_player.state.isPlaying) {
        start(after);
      }
    }
    if (_timer != null) _listenForShakes();
  }

  @override
  void onChange(Change<SleepTimerState> change) {
    super.onChange(change);
    _repository.setSleepRemaining(change.nextState.remaining);
  }

  @override
  Future<void> close() async {
    _stop();
    _restoreVolume();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    return super.close();
  }
}
