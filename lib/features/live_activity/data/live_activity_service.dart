import 'dart:async';

import 'package:flutter/services.dart';

import '../../../core/models/song.dart';
import '../../../core/repositories/music_repository.dart';

typedef LiveCall = Future<Object?> Function(String method, Object? arguments);

/// Keeps the Dynamic Island (iOS) and the status-bar chip (Android) in step
/// with the song. The system draws the moving time itself, so it is updated
/// only when the song, play state or position jumps change.
// shortcut: no buttons on the island or chip (iOS needs an App Intent in the
// extension; Android would add a second player tile). The media controls cover it.
class LiveActivityService {
  LiveActivityService(
    this._repository, {
    LiveCall? call,
    this.pausedLimit = const Duration(minutes: 10),
  }) : _call =
           call ?? const MethodChannel('melodysky/live').invokeMethod<Object?>;

  final MusicRepository _repository;
  final LiveCall _call;

  /// A song paused this long no longer deserves the lock screen.
  final Duration pausedLimit;

  final _subscriptions = <StreamSubscription<Object?>>[];
  Timer? _ended;
  Song? _song;
  var _playing = false;
  var _position = Duration.zero;
  var _positionAt = DateTime.now();

  void start() {
    _subscriptions
      ..add(
        _repository.currentSong.listen((song) {
          _song = song;
          _position = Duration.zero;
          _positionAt = DateTime.now();
          _push();
        }),
      )
      ..add(
        _repository.isPlaying.distinct().listen((playing) {
          _playing = playing;
          _push();
        }),
      )
      ..add(_repository.position.listen(_onPosition));
  }

  void _onPosition(Duration position) {
    final expected = _playing
        ? _position + DateTime.now().difference(_positionAt)
        : _position;
    final jumped =
        (position - expected).abs() > const Duration(milliseconds: 1500);
    _position = position;
    _positionAt = DateTime.now();
    if (jumped) _push();
  }

  void _push() {
    _ended?.cancel();
    final song = _song;
    if (song == null) {
      unawaited(_send('end'));
      return;
    }
    if (!_playing) _ended = Timer(pausedLimit, () => unawaited(_send('end')));
    unawaited(
      _send('update', {
        'title': song.title,
        'artist': song.artist,
        'playing': _playing,
        'positionMs': _position.inMilliseconds,
        'durationMs': song.duration.inMilliseconds,
      }),
    );
  }

  // The activity is a nicety: no error here may reach the player.
  Future<void> _send(String method, [Object? arguments]) async {
    try {
      await _call(method, arguments);
    } on Object {
      // Not supported or switched off in iOS Settings.
    }
  }

  /// The app came back: the system may have ended the activity at the lock.
  void resume() => _push();

  Future<void> stop() async {
    _ended?.cancel();
    for (final s in _subscriptions) {
      await s.cancel();
    }
    _subscriptions.clear();
    await _send('end');
  }
}
