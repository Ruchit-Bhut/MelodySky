import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:just_audio/just_audio.dart';

import 'discovery.dart';
import 'sync_math.dart';

/// The guest's own player, which plays the host's stream.
abstract interface class GuestPlayer {
  Future<void> setUrl(String url);
  Future<void> seek(Duration position);
  Future<void> play();
  Future<void> pause();
  Future<void> setSpeed(double speed);
  Duration get position;
  Future<void> dispose();
}

class JustAudioGuestPlayer implements GuestPlayer {
  final _player = AudioPlayer();

  @override
  Future<void> setUrl(String url) => _player.setUrl(url);
  @override
  Future<void> seek(Duration position) => _player.seek(position);
  // Not awaited by callers: play() ends only when playback does.
  @override
  Future<void> play() async => unawaited(_player.play());
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);
  @override
  Duration get position => _player.position;
  @override
  Future<void> dispose() => _player.dispose();
}

class SongInfo {
  const SongInfo(this.title, this.artist, this.playing);

  final String title;
  final String artist;
  final bool playing;
}

/// A guest: connects, keeps its clock matched to the host's, and keeps its
/// player where the host's is.
// shortcut: the guest plays on its own player, so there are no lock screen
// controls and no audio in the background; route it through the app's audio
// service if that is wanted.
class GuestSession {
  GuestSession(
    this.info,
    this.name,
    this.player, {
    required this.onSong,
    required this.onClosed,
    int Function()? nowMs,
  }) : _now = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch);

  final JoinInfo info;
  final String name;
  final GuestPlayer player;
  final void Function(SongInfo song) onSong;

  /// The session is over; the text says why.
  final void Function(String reason) onClosed;
  final int Function() _now;

  static const _pings = 10;

  WebSocket? _socket;
  double? _offset;
  final _samples = <PingSample>[];
  Timer? _resync;
  Timer? _pingTimer;
  Timer? _speedReset;
  Map<String, dynamic>? _waiting;
  String? _key;
  var _chain = Future<void>.value();
  var _left = false;

  double? get offset => _offset;

  Future<void> connect() async {
    final socket = _socket = await WebSocket.connect(
      'ws://${info.host}:${info.port}/ws?t=${info.token}'
      '&name=${Uri.encodeQueryComponent(name)}',
    ).timeout(const Duration(seconds: 5));
    socket.listen(
      _onMessage,
      onDone: () => _closed(
        socket.closeCode == 4000
            ? 'The host removed you.'
            : 'The session ended.',
      ),
      onError: (Object _) => _closed('Lost the connection.'),
    );
    _startSync();
    _resync = Timer.periodic(const Duration(seconds: 30), (_) => _startSync());
  }

  void _startSync() {
    _samples.clear();
    var sent = 0;
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(milliseconds: 40), (t) {
      if (sent++ >= _pings) return t.cancel();
      _socket?.add(jsonEncode({'type': 'ping', 't0': _now()}));
    });
  }

  void _onMessage(Object? data) {
    if (data is! String) return;
    final Object? message;
    try {
      message = jsonDecode(data);
    } on FormatException {
      return;
    }
    if (message is! Map<String, dynamic>) return;
    switch (message['type']) {
      case 'pong':
        final (t0, host) = (message['t0'], message['host']);
        if (t0 is! int || host is! int) return;
        _samples.add((sent: t0, host: host, received: _now()));
        if (_samples.length == _pings) {
          _offset = bestOffset(_samples);
          final pending = _waiting;
          _waiting = null;
          if (pending != null) _queue(pending);
        }
      case 'state':
        // Without the clock match the position would be wrong.
        if (_offset == null) {
          _waiting = message;
        } else {
          _queue(message);
        }
      case 'ended':
        _closed('The host ended the session.');
    }
  }

  void _queue(Map<String, dynamic> m) {
    _chain = _chain.then((_) => _apply(m)).catchError((Object _) {});
  }

  Future<void> _apply(Map<String, dynamic> m) async {
    final (key, url, pos, at, playing) = (
      m['key'],
      m['url'],
      m['pos'],
      m['at'],
      m['playing'],
    );
    if (key is! String ||
        url is! String ||
        pos is! int ||
        at is! int ||
        playing is! bool) {
      return;
    }
    onSong(SongInfo('${m['title'] ?? ''}', '${m['artist'] ?? ''}', playing));
    int expected() => expectedPosition(
      position: pos,
      at: at,
      playing: playing,
      hostNow: (_now() + _offset!).round(),
    );
    var fresh = false;
    if (key != _key) {
      _key = key;
      fresh = true;
      await player.setUrl('${info.base}$url?t=${info.token}');
    }
    if (!playing) {
      _isPlaying = false;
      await player.pause();
      await player.seek(Duration(milliseconds: pos));
      return;
    }
    // Worked out after loading, so loading time does not push it late.
    final target = Duration(milliseconds: expected());
    if (fresh || m['seek'] == true || !_isPlaying) {
      await player.seek(target);
      _isPlaying = true;
      await player.play();
      return;
    }
    switch (fixFor(player.position.inMilliseconds - expected())) {
      case DriftFix.none:
        break;
      case DriftFix.seek:
        await player.seek(target);
      case DriftFix.slower:
        await _nudge(0.98);
      case DriftFix.faster:
        await _nudge(1.02);
    }
  }

  var _isPlaying = false;

  Future<void> _nudge(double speed) async {
    await player.setSpeed(speed);
    _speedReset?.cancel();
    _speedReset = Timer(const Duration(seconds: 3), () => player.setSpeed(1));
  }

  void _closed(String reason) {
    if (_left) return;
    _left = true;
    _stopTimers();
    unawaited(player.pause());
    onClosed(reason);
  }

  void _stopTimers() {
    _resync?.cancel();
    _pingTimer?.cancel();
    _speedReset?.cancel();
  }

  Future<void> leave() async {
    _left = true;
    _stopTimers();
    await _socket?.close();
    await player.dispose();
  }
}
