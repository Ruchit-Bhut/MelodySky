import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../../../core/models/song.dart';
import '../../wifi_transfer/data/transfer_server.dart' show isLocalAddress;
import 'sync_math.dart';

/// A random token: needed for every request, so a stranger on the Wi-Fi who
/// found the port still gets nothing.
String newToken() => [
  for (var i = 0, r = Random.secure(); i < 16; i++)
    r.nextInt(256).toRadixString(16).padLeft(2, '0'),
].join();

String mimeOf(Song song) {
  if (song.mimeType != null && song.mimeType!.startsWith('audio/')) {
    return song.mimeType!;
  }
  final path = song.path?.toLowerCase() ?? '';
  return switch (path.substring(path.lastIndexOf('.') + 1)) {
    'mp3' => 'audio/mpeg',
    'm4a' || 'mp4' => 'audio/mp4',
    'aac' => 'audio/aac',
    'flac' => 'audio/flac',
    'ogg' || 'opus' => 'audio/ogg',
    'wav' => 'audio/wav',
    _ => 'application/octet-stream',
  };
}

typedef Guest = ({int id, String name});

/// The host's server: the current song over HTTP, and a WebSocket carrying
/// the control messages. Local network only, token on everything.
class ListenServer {
  ListenServer({
    required this.token,
    required this.onGuests,
    required this.state,
    this.maxGuests = 8,
  });

  final String token;
  final int maxGuests;
  final void Function(List<Guest> guests) onGuests;

  /// The message a guest gets on joining.
  final Map<String, dynamic>? Function() state;

  HttpServer? _server;
  final _guests = <int, ({String name, WebSocket socket})>{};
  int _nextId = 0;
  String? _key;
  File? _file;
  String _mime = 'audio/mpeg';
  Uint8List? _art;

  int get port => _server!.port;
  bool get running => _server != null;

  Future<void> start({int port = 0}) async {
    _server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    _server!.listen(_handle, onError: (Object _) {});
  }

  /// The only song that is served; [key] is part of its address.
  void setSong(String? key, File? file, String mime) {
    _key = key;
    _file = file;
    _mime = mime;
  }

  /// The cover of the current song, at `/art/<key>`; casting shows it on the TV.
  void setArt(Uint8List? bytes) => _art = bytes;

  void broadcast(Map<String, dynamic> message) {
    final text = jsonEncode(message);
    for (final g in _guests.values) {
      g.socket.add(text);
    }
  }

  void kick(int id) {
    _guests[id]?.socket.close(4000, 'removed');
  }

  List<Guest> get guests => [
    for (final e in _guests.entries) (id: e.key, name: e.value.name),
  ];

  Future<void> close() async {
    broadcast({'type': 'ended'});
    for (final g in _guests.values.toList()) {
      await g.socket.close(4001, 'ended');
    }
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      final from = request.connectionInfo?.remoteAddress;
      if (from == null || !isLocalAddress(from)) {
        return await _end(request, HttpStatus.forbidden);
      }
      if (request.uri.queryParameters['t'] != token) {
        return await _end(request, HttpStatus.forbidden);
      }
      final path = request.uri.pathSegments;
      if (path.length == 1 &&
          path[0] == 'ws' &&
          WebSocketTransformer.isUpgradeRequest(request)) {
        return await _join(request);
      }
      if (path.length == 2 && path[0] == 'art' && _art != null) {
        request.response.headers
          ..set('content-type', 'image/jpeg')
          ..contentLength = _art!.length;
        request.response.add(_art!);
        return await request.response.close();
      }
      if (path.length == 2 &&
          path[0] == 'stream' &&
          (request.method == 'GET' || request.method == 'HEAD')) {
        return await _stream(request, path[1]);
      }
      return await _end(request, HttpStatus.notFound);
    } on Object {
      // A guest that left mid-answer is no error.
      await request.response.close().catchError((Object _) {});
    }
  }

  Future<void> _end(HttpRequest request, int status) async {
    request.response.statusCode = status;
    await request.response.close();
  }

  Future<void> _stream(HttpRequest request, String key) async {
    final file = _file;
    if (file == null || key != _key || !file.existsSync()) {
      return _end(request, HttpStatus.notFound);
    }
    final length = await file.length();
    final response = request.response
      ..headers.set('accept-ranges', 'bytes')
      ..headers.set('content-type', _mime)
      ..headers.set('cache-control', 'no-store');
    final range = parseRange(request.headers.value('range'), length);
    if (range != null && range.start < 0) {
      response
        ..statusCode = HttpStatus.requestedRangeNotSatisfiable
        ..headers.set('content-range', 'bytes */$length');
      return response.close();
    }
    final (start, end) = range == null
        ? (0, length - 1)
        : (range.start, range.end);
    response
      ..statusCode = range == null ? HttpStatus.ok : HttpStatus.partialContent
      ..headers.contentLength = length == 0 ? 0 : end - start + 1;
    if (range != null) {
      response.headers.set('content-range', 'bytes $start-$end/$length');
    }
    if (request.method == 'HEAD' || length == 0) return response.close();
    await response.addStream(file.openRead(start, end + 1));
    await response.close();
  }

  Future<void> _join(HttpRequest request) async {
    if (_guests.length >= maxGuests) {
      return _end(request, HttpStatus.serviceUnavailable);
    }
    final socket = await WebSocketTransformer.upgrade(request);
    final id = _nextId++;
    var name = (request.uri.queryParameters['name'] ?? 'Guest').trim();
    if (name.isEmpty) name = 'Guest';
    if (name.length > 30) name = name.substring(0, 30);
    _guests[id] = (name: name, socket: socket);
    onGuests(guests);
    socket.listen(
      (data) {
        // Only clock pings are understood.
        if (data is! String) return;
        final message = jsonDecode(data);
        if (message case {'type': 'ping', 't0': final int t0}) {
          socket.add(
            jsonEncode({
              'type': 'pong',
              't0': t0,
              'host': DateTime.now().millisecondsSinceEpoch,
            }),
          );
        }
      },
      onDone: () {
        _guests.remove(id);
        onGuests(guests);
      },
      onError: (Object _) {},
      cancelOnError: true,
    );
    final first = state();
    if (first != null) socket.add(jsonEncode(first));
  }
}
