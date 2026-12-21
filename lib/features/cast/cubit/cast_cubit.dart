import 'dart:async';
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/song.dart';
import '../../../core/repositories/music_repository.dart';
import '../../listen_together/data/listen_server.dart';
import '../data/cast_backend.dart';

enum CastStatus { idle, discovering, connecting, casting, error }

class CastState extends Equatable {
  const CastState({
    this.status = CastStatus.idle,
    this.targets = const [],
    this.device,
    this.message,
  });

  final CastStatus status;
  final List<CastTarget> targets;

  /// Where the sound goes, while connecting or casting.
  final CastTarget? device;
  final String? message;

  bool get casting => status == CastStatus.casting;

  @override
  List<Object?> get props => [
    status,
    targets.map((t) => t.id).toList(),
    device?.id,
    message,
  ];
}

/// Sends the sound to a TV or speaker.
///
/// The phone stays the player: its own player keeps running, silent, so the
/// turntable, seek bar, queue and next song all work as before, and the TV
/// follows. A lost connection just turns the phone's volume back up, at the
/// same position.
// shortcut: the phone keeps decoding silently (battery); load the whole queue
// on the TV when that matters.
class CastCubit extends Cubit<CastState> {
  CastCubit(
    this._repository,
    this._backend, {
    required this.localIp,
    ListenServer? server,
  }) : super(const CastState()) {
    _server = server;
  }

  final MusicRepository _repository;
  final CastBackend _backend;
  final Future<String?> Function() localIp;
  ListenServer? _server;
  final _subscriptions = <StreamSubscription<Object?>>[];

  double _phoneVolume = 1;
  String? _ip;
  Song? _song;
  var _playing = false;
  var _pos = Duration.zero;
  var _posAt = DateTime.now();
  var _loading = Future<void>.value();

  Future<void> discover() async {
    if (state.status == CastStatus.casting ||
        state.status == CastStatus.connecting) {
      return;
    }
    emit(const CastState(status: CastStatus.discovering));
    _subscriptions.add(
      _backend.targets.listen((targets) {
        if (state.status == CastStatus.discovering) {
          emit(CastState(status: CastStatus.discovering, targets: targets));
        }
      }),
    );
    await _backend.startDiscovery();
  }

  Future<void> stopDiscovery() async {
    if (state.status != CastStatus.discovering) return;
    await _backend.stopDiscovery();
    emit(const CastState());
  }

  Future<void> cast(CastTarget target) async {
    _ip = await localIp();
    if (_ip == null) {
      emit(
        const CastState(
          status: CastStatus.error,
          message: 'Connect to Wi-Fi first.',
        ),
      );
      return;
    }
    emit(CastState(status: CastStatus.connecting, device: target));
    final ok = await _backend.connect(target).catchError((Object _) => false);
    if (!ok) {
      emit(
        CastState(
          status: CastStatus.error,
          message: 'Could not connect to ${target.name}.',
        ),
      );
      return;
    }
    final server = _server ??= ListenServer(
      token: newToken(),
      onGuests: (_) {},
      state: () => null,
    );
    try {
      if (!server.running) await server.start();
    } on SocketException {
      emit(
        const CastState(
          status: CastStatus.error,
          message: 'Could not start sharing the song.',
        ),
      );
      await _backend.disconnect();
      return;
    }
    _phoneVolume = _repository.volume;
    await _repository.setVolume(0);
    emit(CastState(status: CastStatus.casting, device: target));
    unawaited(_backend.stopDiscovery().catchError((Object _) {}));
    _subscriptions
      ..add(_repository.currentSong.listen(_onSong))
      ..add(
        _repository.isPlaying.distinct().listen((playing) {
          _playing = playing;
          _track(_pos);
          playing ? _backend.play() : _backend.pause();
        }),
      )
      ..add(_repository.position.listen(_onPosition))
      ..add(
        _backend.connected.distinct().listen((connected) {
          if (!connected && state.casting) {
            unawaited(
              _leave(message: 'Lost ${target.name}. Back on the phone.'),
            );
          }
        }),
      );
  }

  void _track(Duration pos) {
    _pos = pos;
    _posAt = DateTime.now();
  }

  Duration get _expected =>
      _playing ? _pos + DateTime.now().difference(_posAt) : _pos;

  void _onPosition(Duration position) {
    final jumped =
        (position - _expected).abs() > const Duration(milliseconds: 1500);
    _track(position);
    if (jumped && state.casting && _song != null) {
      unawaited(_backend.seek(position));
    }
  }

  void _onSong(Song? song) {
    if (song?.id == _song?.id) return;
    _song = song;
    _track(Duration.zero);
    // One load at a time, so a quick skip does not leave the old song on.
    _loading = _loading.then((_) => _load(song)).catchError((Object _) {});
  }

  Future<void> _load(Song? song) async {
    final server = _server;
    if (song == null || server == null || _ip == null) return;
    final path = song.path;
    if (path == null) {
      emit(
        CastState(
          status: CastStatus.casting,
          device: state.device,
          message: 'This song cannot be cast (no file).',
        ),
      );
      return;
    }
    final art = await _repository.artwork(song).catchError((Object _) => null);
    server
      ..setSong(song.id, File(path), mimeOf(song))
      ..setArt(art);
    final base = 'http://$_ip:${server.port}';
    final key = Uri.encodeComponent(song.id);
    await _backend.load(
      url: '$base/stream/$key?t=${server.token}',
      mime: mimeOf(song),
      title: song.title,
      artist: song.artist,
      album: song.album,
      artUrl: art == null ? null : '$base/art/$key?t=${server.token}',
      position: _expected,
      playing: _playing,
    );
    if (state.message != null && state.casting) {
      emit(CastState(status: CastStatus.casting, device: state.device));
    }
  }

  Future<void> stop() => _leave();

  Future<void> _leave({String? message}) async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    _subscriptions.clear();
    _song = null;
    await _repository.setVolume(_phoneVolume);
    await _backend.disconnect().catchError((Object _) {});
    await _server?.close();
    _server = null;
    emit(
      message == null
          ? const CastState()
          : CastState(status: CastStatus.error, message: message),
    );
  }

  @override
  Future<void> close() async {
    if (state.casting) await _leave();
    for (final s in _subscriptions) {
      await s.cancel();
    }
    return super.close();
  }
}
