import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:equatable/equatable.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';

import 'web_page.dart';

enum TransferStatus { receiving, saving, done, failed }

class Transfer extends Equatable {
  const Transfer({
    required this.id,
    required this.name,
    required this.size,
    this.progress = 0,
    this.status = TransferStatus.receiving,
    this.folderPath,
  });

  final int id;
  final String name;
  final int size;

  /// From 0 to 1.
  final double progress;
  final TransferStatus status;

  /// Where it was saved, once done.
  final String? folderPath;

  Transfer copyWith({
    String? name,
    double? progress,
    TransferStatus? status,
    String? folderPath,
  }) => Transfer(
    id: id,
    name: name ?? this.name,
    size: size,
    progress: progress ?? this.progress,
    status: status ?? this.status,
    folderPath: folderPath ?? this.folderPath,
  );

  @override
  List<Object?> get props => [id, name, size, progress, status, folderPath];
}

typedef SavedSong = ({String name, String folderPath});

/// Moves a received file into the phone's music.
typedef SaveSong = Future<SavedSong> Function(
  File file, {
  required String name,
  required String folder,
  required String mimeType,
});

const audioTypes = {
  'mp3': 'audio/mpeg',
  'm4a': 'audio/mp4',
  'aac': 'audio/aac',
  'flac': 'audio/flac',
  'wav': 'audio/x-wav',
  'ogg': 'audio/ogg',
  'opus': 'audio/ogg',
};

/// The addresses a home network uses, and this phone itself.
bool isLocalAddress(InternetAddress address) {
  if (address.isLoopback || address.isLinkLocal) return true;
  final bytes = address.rawAddress;
  if (bytes.length != 4) return false;
  return bytes[0] == 10 ||
      bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31 ||
      bytes[0] == 192 && bytes[1] == 168;
}

/// A file or folder name with nothing that could leave its folder.
String safeName(String name) {
  var clean = name
      .replaceAll(RegExp(r'[/\\:*?"<>|\x00-\x1f\x7f]'), '_')
      .replaceFirst(RegExp(r'^[\s.]+'), '')
      .trim();
  // Android allows 255 bytes; keep the extension when shortening.
  final dot = clean.lastIndexOf('.');
  final end = dot > 0 && clean.length - dot <= 6 ? clean.substring(dot) : '';
  var stem = clean.substring(0, clean.length - end.length);
  while (utf8.encode('$stem$end').length > 200) {
    stem = String.fromCharCodes(stem.runes.take(stem.runes.length - 1));
  }
  return '$stem$end';
}

/// Receives songs from a browser on the same network.
class TransferServer {
  TransferServer({
    required this.pin,
    required this.save,
    required this.tempDirectory,
    required this.onTransfer,
    required this.onActivity,
    this.maxBytes = 500 * 1024 * 1024,
  });

  static const maxTries = 5;
  static const lockFor = Duration(minutes: 1);

  final String pin;
  final SaveSong save;
  final Directory tempDirectory;
  final void Function(Transfer transfer) onTransfer;

  /// Something from someone who knows the PIN, so the server is in use.
  final void Function() onActivity;
  final int maxBytes;

  /// Given out for the right PIN and required on every upload.
  final _token = [
    for (var i = 0, random = Random.secure(); i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  HttpServer? _server;
  int _wrongTries = 0;
  DateTime? _lockedUntil;
  int _nextId = 0;
  bool _closed = false;

  int get port => _server!.port;

  /// Listens on [port], or one of the next few when it is taken.
  Future<void> start({int port = 8080, int tries = 10}) async {
    final router = Router()
      ..get('/', _page)
      ..post('/auth', _auth)
      ..post('/upload', _upload);
    final handler = const Pipeline()
        .addMiddleware(_localOnly)
        .addHandler(router.call);
    for (var i = 0; ; i++) {
      try {
        _server = await shelf_io.serve(
          handler,
          InternetAddress.anyIPv4,
          port == 0 ? 0 : port + i,
          poweredByHeader: null,
        );
        return;
      } on SocketException {
        if (i + 1 >= tries) rethrow;
      }
    }
  }

  Future<void> close() async {
    _closed = true;
    await _server?.close(force: true);
  }

  Handler _localOnly(Handler inner) => (request) {
    final connection = request.context['shelf.io.connection_info'];
    if (connection is! HttpConnectionInfo ||
        !isLocalAddress(connection.remoteAddress)) {
      return Response.forbidden('Only the local network can connect.');
    }
    return inner(request);
  };

  Response _page(Request request) => Response.ok(
    transferPage,
    headers: {
      'content-type': 'text/html; charset=utf-8',
      'cache-control': 'no-store',
      'content-security-policy':
          "default-src 'none'; style-src 'unsafe-inline'; "
          "script-src 'unsafe-inline'; connect-src 'self'; "
          "frame-ancestors 'none'",
    },
  );

  // Counted for everyone together, so more computers give no more guesses.
  Future<Response> _auth(Request request) async {
    final now = clock.now();
    final locked = _lockedUntil;
    if (locked != null && now.isBefore(locked)) {
      return Response(429, body: 'Too many tries. Wait a minute.');
    }
    if ((request.contentLength ?? 100) > 16) {
      return Response(400, body: 'Wrong PIN.');
    }
    if (await request.readAsString() != pin) {
      if (++_wrongTries >= maxTries) {
        _wrongTries = 0;
        _lockedUntil = now.add(lockFor);
      }
      return Response.unauthorized('Wrong PIN.');
    }
    _wrongTries = 0;
    onActivity();
    return Response.ok(_token);
  }

  Future<Response> _upload(Request request) async {
    if (request.headers['x-token'] != _token) {
      return Response.unauthorized('Enter the PIN again.');
    }
    final query = request.url.queryParameters;
    final name = safeName(query['name'] ?? '');
    final mimeType = audioTypes[name.split('.').last.toLowerCase()];
    if (mimeType == null || !name.contains('.')) {
      return Response(415, body: 'Not an audio file.');
    }
    final length = request.contentLength;
    if (length == null || length == 0) {
      return Response(411, body: 'The file is empty.');
    }
    if (length > maxBytes) {
      return Response(413, body: 'Larger than 500 MB.');
    }
    onActivity();

    var transfer = Transfer(id: _nextId++, name: name, size: length);
    void report(Transfer next) {
      transfer = next;
      if (!_closed) onTransfer(next);
    }

    report(transfer);
    final file = File(
      '${tempDirectory.path}/upload-${_token.substring(0, 8)}-${transfer.id}',
    );
    try {
      var received = 0;
      final sink = file.openWrite();
      try {
        // addStream waits for the disk, so nothing piles up in memory.
        await sink.addStream(
          request.read().map((chunk) {
            received += chunk.length;
            if (received > length) throw const FormatException('Too long');
            // A percent at a time is enough for the progress bar.
            if (received / length - transfer.progress >= 0.01) {
              onActivity();
              report(transfer.copyWith(progress: received / length));
            }
            return chunk;
          }),
        );
      } finally {
        await sink.close();
      }
      if (received != length) throw const FormatException('Cut short');
      report(transfer.copyWith(progress: 1, status: TransferStatus.saving));
      final saved = await save(
        file,
        name: name,
        folder: safeName(query['folder'] ?? ''),
        mimeType: mimeType,
      );
      report(
        transfer.copyWith(
          name: saved.name,
          status: TransferStatus.done,
          folderPath: saved.folderPath,
        ),
      );
      onActivity();
      return Response.ok(saved.name);
    } catch (_) {
      report(transfer.copyWith(status: TransferStatus.failed));
      return Response.internalServerError(
        body: 'Could not save it. Is the phone full?',
      );
    } finally {
      if (file.existsSync()) file.deleteSync();
    }
  }
}
