import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/song.dart';
import '../../../core/repositories/music_repository.dart';
import '../data/discovery.dart';
import '../data/guest_session.dart';
import '../data/listen_server.dart';
import '../data/sync_math.dart';

enum ListenMode { idle, hosting, joining, guest }

class ListenState extends Equatable {
  const ListenState({
    this.mode = ListenMode.idle,
    this.hostName = '',
    this.code = '',
    this.qr = '',
    this.guests = const [],
    this.title = '',
    this.artist = '',
    this.error,
  });

  final ListenMode mode;

  /// Whose phone it is: mine when hosting, the host's when a guest.
  final String hostName;
  final String code;
  final String qr;
  final List<Guest> guests;
  final String title;
  final String artist;

  /// Why the last try or session ended, once.
  final String? error;

  ListenState copyWith({
    ListenMode? mode,
    List<Guest>? guests,
    String? title,
    String? artist,
  }) => ListenState(
    mode: mode ?? this.mode,
    hostName: hostName,
    code: code,
    qr: qr,
    guests: guests ?? this.guests,
    title: title ?? this.title,
    artist: artist ?? this.artist,
  );

  @override
  List<Object?> get props => [
    mode,
    hostName,
    code,
    qr,
    guests,
    title,
    artist,
    error,
  ];
}

/// Listen together, as host or as guest.
// shortcut: no song requests from guests yet, and a host needs songs with a
// file path (Android); add them when sync is proven on real phones.
class ListenTogetherCubit extends Cubit<ListenState> {
  ListenTogetherCubit(
    this._repository, {
    required this.localIp,
    required this.newPlayer,
    this.idleLimit = const Duration(minutes: 10),
    this.idleCheck = const Duration(seconds: 30),
  }) : super(const ListenState());

  final MusicRepository _repository;
  final Future<String?> Function() localIp;
  final GuestPlayer Function() newPlayer;

  /// A host who does nothing and plays nothing this long ends the session.
  final Duration idleLimit;
  final Duration idleCheck;

  static const heartbeat = Duration(seconds: 5);

  ListenServer? _server;
  DiscoveryResponder? _responder;
  GuestSession? _guest;
  final _subscriptions = <StreamSubscription<Object?>>[];
  Timer? _beat;
  Timer? _idle;

  Song? _song;
  var _playing = false;
  var _pos = 0;
  var _posAt = 0;
  var _lastActivity = DateTime.now();

  int get _now => DateTime.now().millisecondsSinceEpoch;

  // --- host ---

  Future<void> startHosting(String name) async {
    if (state.mode != ListenMode.idle) return;
    final ip = await localIp();
    if (ip == null) {
      emit(const ListenState(error: 'Connect to Wi-Fi first.'));
      return;
    }
    final token = newToken();
    final code = Random.secure().nextInt(10000).toString().padLeft(4, '0');
    final server = _server = ListenServer(
      token: token,
      onGuests: (g) {
        if (state.mode == ListenMode.hosting) emit(state.copyWith(guests: g));
      },
      state: _message,
    );
    try {
      await server.start();
    } on SocketException {
      _server = null;
      emit(const ListenState(error: 'Could not start the session.'));
      return;
    }
    final responder = _responder = DiscoveryResponder(
      code: code,
      name: name,
      port: server.port,
      token: token,
    );
    // Joining by the QR still works if the code's port is taken.
    await responder.start().catchError((Object _) {});
    emit(
      ListenState(
        mode: ListenMode.hosting,
        hostName: name,
        code: code,
        qr: JoinInfo(host: ip, port: server.port, token: token, name: name).qr,
      ),
    );
    _lastActivity = DateTime.now();
    _subscriptions
      ..add(_repository.currentSong.listen(_onSong))
      ..add(
        _repository.isPlaying.distinct().listen((playing) {
          _playing = playing;
          _touch();
          _send();
        }),
      )
      ..add(_repository.position.listen(_onPosition));
    _beat = Timer.periodic(heartbeat, (_) {
      if (_playing) _touch();
      _send();
    });
    _idle = Timer.periodic(idleCheck, (_) {
      if (DateTime.now().difference(_lastActivity) > idleLimit) {
        unawaited(end('The session ended after 10 quiet minutes.'));
      }
    });
  }

  void _touch() => _lastActivity = DateTime.now();

  void _onSong(Song? song) {
    _song = song;
    _touch();
    _server?.setSong(
      song?.path == null ? null : song!.id,
      song?.path == null ? null : File(song!.path!),
      song == null ? '' : mimeOf(song),
    );
    _pos = 0;
    _posAt = _now;
    _send();
  }

  void _onPosition(Duration position) {
    final now = _now;
    final ms = position.inMilliseconds;
    final jumped = (ms - (_pos + (_playing ? now - _posAt : 0))).abs() > 1500;
    _pos = ms;
    _posAt = now;
    if (jumped) {
      _touch();
      _send(seek: true);
    }
  }

  Map<String, dynamic>? _message({bool seek = false}) {
    final song = _song;
    if (song == null || song.path == null) return null;
    return {
      'type': 'state',
      'key': Uri.encodeComponent(song.id),
      'url': '/stream/${Uri.encodeComponent(song.id)}',
      'title': song.title,
      'artist': song.artist,
      'playing': _playing,
      'pos': expectedPosition(
        position: _pos,
        at: _posAt,
        playing: _playing,
        hostNow: _now,
      ),
      'at': _now,
      'seek': seek,
    };
  }

  void _send({bool seek = false}) {
    final message = _message(seek: seek);
    if (message != null) _server?.broadcast(message);
  }

  void remove(int guestId) => _server?.kick(guestId);

  Future<void> end([String? reason]) async {
    _beat?.cancel();
    _idle?.cancel();
    for (final s in _subscriptions) {
      await s.cancel();
    }
    _subscriptions.clear();
    _responder?.close();
    await _server?.close();
    _server = null;
    _responder = null;
    emit(ListenState(error: reason));
  }

  // --- guest ---

  Future<void> joinWithCode(String code, String name) async {
    if (state.mode != ListenMode.idle) return;
    emit(const ListenState(mode: ListenMode.joining));
    final info = await findHost(code.trim());
    if (info == null) {
      emit(const ListenState(error: 'No session found for that code.'));
      return;
    }
    await _join(info, name);
  }

  Future<void> joinFromQr(String text, String name) async {
    if (state.mode != ListenMode.idle) return;
    final info = JoinInfo.fromQr(text);
    if (info == null) {
      emit(const ListenState(error: 'That is not a MelodySky session.'));
      return;
    }
    emit(const ListenState(mode: ListenMode.joining));
    await _join(info, name);
  }

  Future<void> _join(JoinInfo info, String name) async {
    // Their own music stops, so the two never play together.
    await _repository.pause();
    final session = _guest = GuestSession(
      info,
      name.trim().isEmpty ? 'Guest' : name.trim(),
      newPlayer(),
      onSong: (song) {
        if (state.mode == ListenMode.guest) {
          emit(state.copyWith(title: song.title, artist: song.artist));
        }
      },
      onClosed: (reason) {
        _guest = null;
        emit(ListenState(error: reason));
      },
    );
    try {
      await session.connect();
      emit(ListenState(mode: ListenMode.guest, hostName: info.name));
    } on Object {
      _guest = null;
      await session.leave();
      emit(const ListenState(error: 'Could not connect to the host.'));
    }
  }

  Future<void> leave() async {
    final guest = _guest;
    _guest = null;
    await guest?.leave();
    emit(const ListenState());
  }

  @override
  Future<void> close() async {
    await end();
    await _guest?.leave();
    return super.close();
  }
}
