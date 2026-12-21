import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../wifi_transfer/data/transfer_server.dart' show isLocalAddress;

const discoveryPort = 45219;

/// What a guest needs to join: where the host is, and the token.
class JoinInfo {
  const JoinInfo({
    required this.host,
    required this.port,
    required this.token,
    required this.name,
  });

  /// Null for anything that is not a join link.
  static JoinInfo? fromQr(String text) {
    final uri = Uri.tryParse(text);
    final q = uri?.queryParameters;
    final port = int.tryParse(q?['p'] ?? '');
    if (uri == null ||
        uri.scheme != 'melodysky' ||
        uri.host != 'join' ||
        port == null ||
        q?['h'] == null ||
        q?['t'] == null) {
      return null;
    }
    final address = InternetAddress.tryParse(q!['h']!);
    // Only a local address: a code on a poster cannot send the phone abroad.
    if (address == null || !isLocalAddress(address)) return null;
    return JoinInfo(
      host: q['h']!,
      port: port,
      token: q['t']!,
      name: q['n'] ?? 'Host',
    );
  }

  final String host;
  final int port;
  final String token;
  final String name;

  String get qr => Uri(
    scheme: 'melodysky',
    host: 'join',
    queryParameters: {'h': host, 'p': '$port', 't': token, 'n': name},
  ).toString();

  String get base => 'http://$host:$port';
}

/// The host's side of joining by code: answers a broadcast that carries the
/// right 4-digit code with where to connect.
class DiscoveryResponder {
  DiscoveryResponder({
    required this.code,
    required this.name,
    required this.port,
    required this.token,
    this.udpPort = discoveryPort,
    this.maxWrong = 20,
  });

  final String code;
  final String name;
  final int port;
  final String token;
  final int udpPort;

  /// Wrong codes allowed a minute, from everyone together, so 10 000 codes
  /// cannot be tried one after another.
  final int maxWrong;

  RawDatagramSocket? _socket;
  var _wrong = 0;
  var _window = DateTime.now();

  Future<void> start() async {
    final socket = _socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      udpPort,
      reuseAddress: true,
    );
    socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final packet = socket.receive();
      if (packet == null || !isLocalAddress(packet.address)) return;
      final text = utf8.decode(packet.data, allowMalformed: true);
      if (!text.startsWith('MELODYSKY?')) return;
      final now = DateTime.now();
      if (now.difference(_window) > const Duration(minutes: 1)) {
        _window = now;
        _wrong = 0;
      }
      if (text.substring(10) != code) {
        _wrong++;
        return;
      }
      if (_wrong >= maxWrong) return;
      socket.send(
        utf8.encode(jsonEncode({'name': name, 'port': port, 'token': token})),
        packet.address,
        packet.port,
      );
    });
  }

  void close() => _socket?.close();
}

/// The guest's side: asks the Wi-Fi who has [code]. Null if nobody answers.
Future<JoinInfo?> findHost(
  String code, {
  InternetAddress? target,
  int udpPort = discoveryPort,
  Duration timeout = const Duration(seconds: 3),
}) async {
  final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0)
    ..broadcastEnabled = true;
  final found = Completer<JoinInfo?>();
  socket.listen((event) {
    if (event != RawSocketEvent.read) return;
    final packet = socket.receive();
    if (packet == null || !isLocalAddress(packet.address)) return;
    try {
      final data = jsonDecode(utf8.decode(packet.data));
      if (data
          case {
            'name': final String name,
            'port': final int port,
            'token': final String token,
          }
          when !found.isCompleted) {
        found.complete(
          JoinInfo(
            host: packet.address.address,
            port: port,
            token: token,
            name: name,
          ),
        );
      }
    } on FormatException {
      // Not an answer.
    }
  });
  socket.send(
    utf8.encode('MELODYSKY?$code'),
    target ?? InternetAddress('255.255.255.255'),
    udpPort,
  );
  final result = await found.future.timeout(timeout, onTimeout: () => null);
  socket.close();
  return result;
}
