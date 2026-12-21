import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/features/listen_together/data/listen_server.dart';
import 'package:melodysky/features/listen_together/data/sync_math.dart';

void main() {
  test('range headers: partial, suffix, open end, wrong, none', () {
    expect(parseRange('bytes=0-9', 100), (start: 0, end: 9));
    expect(parseRange('bytes=90-', 100), (start: 90, end: 99));
    expect(parseRange('bytes=-10', 100), (start: 90, end: 99));
    expect(parseRange('bytes=50-500', 100), (start: 50, end: 99));
    expect(parseRange('bytes=100-', 100)!.start, -1);
    expect(parseRange('bytes=9-2', 100)!.start, -1);
    expect(parseRange(null, 100), isNull);
    expect(parseRange('lines=1-2', 100), isNull);
  });

  test('the best clock offset comes from the fastest ping', () {
    // Host is 1000 ms ahead. The slow ping is skewed by an uneven delay.
    final offset = bestOffset([
      (sent: 0, host: 1300, received: 400),
      (sent: 100, host: 1105, received: 110),
      (sent: 200, host: 1250, received: 330),
    ]);
    expect(offset, closeTo(1000, 1));
    expect(bestOffset([]), isNull);
  });

  test('drift: small is left, medium nudges speed, large seeks', () {
    expect(fixFor(20), DriftFix.none);
    expect(fixFor(-41), DriftFix.faster);
    expect(fixFor(60), DriftFix.slower);
    expect(fixFor(-301), DriftFix.seek);
    expect(
      expectedPosition(position: 5000, at: 100, playing: true, hostNow: 600),
      5500,
    );
    expect(
      expectedPosition(position: 5000, at: 100, playing: false, hostNow: 600),
      5000,
    );
  });

  group('server', () {
    late Directory temp;
    late ListenServer server;
    late File song;
    final guestLists = <List<Guest>>[];

    setUp(() async {
      temp = Directory.systemTemp.createTempSync();
      song = File('${temp.path}/a.mp3')
        ..writeAsBytesSync(List.generate(1000, (i) => i % 256));
      guestLists.clear();
      server = ListenServer(
        token: 'secret',
        onGuests: guestLists.add,
        state: () => {'type': 'state', 'title': 'Hello'},
      );
      await server.start();
      server.setSong('k1', song, 'audio/mpeg');
    });
    tearDown(() async {
      await server.close();
      temp.deleteSync(recursive: true);
    });

    Future<HttpClientResponse> get(
      String path, {
      String? range,
      String method = 'GET',
    }) async {
      final request = await HttpClient().openUrl(
        method,
        Uri.parse('http://127.0.0.1:${server.port}$path'),
      );
      if (range != null) request.headers.set('range', range);
      return request.close();
    }

    test('no token, wrong token, or another song gets nothing', () async {
      expect((await get('/stream/k1')).statusCode, 403);
      expect((await get('/stream/k1?t=nope')).statusCode, 403);
      expect((await get('/stream/other?t=secret')).statusCode, 404);
    });

    test('serves the whole file, and a range as 206', () async {
      final all = await get('/stream/k1?t=secret');
      expect(all.statusCode, 200);
      expect(all.headers.value('content-type'), 'audio/mpeg');
      expect(all.headers.value('accept-ranges'), 'bytes');
      expect((await all.toList()).expand((e) => e).length, 1000);

      final part = await get('/stream/k1?t=secret', range: 'bytes=10-19');
      expect(part.statusCode, 206);
      expect(part.headers.value('content-range'), 'bytes 10-19/1000');
      expect((await part.toList()).expand((e) => e).toList(), [
        for (var i = 10; i < 20; i++) i,
      ]);

      final bad = await get('/stream/k1?t=secret', range: 'bytes=5000-');
      expect(bad.statusCode, 416);
      await bad.drain<void>();
    });

    test('a guest gets the state, answers pings, and can be removed', () async {
      final socket = await WebSocket.connect(
        'ws://127.0.0.1:${server.port}/ws?t=secret&name=Asha',
      );
      final received = <Map<String, dynamic>>[];
      socket.listen(
        (e) => received.add(jsonDecode(e as String) as Map<String, dynamic>),
      );
      Future<void> next() async {
        final count = received.length;
        while (received.length == count) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }

      await next();
      expect(received.last['title'], 'Hello');
      expect(server.guests.single.name, 'Asha');

      socket.add(jsonEncode({'type': 'ping', 't0': 7}));
      await next();
      expect(received.last['type'], 'pong');
      expect(received.last['t0'], 7);

      server.kick(server.guests.single.id);
      await socket.done;
      expect(socket.closeCode, 4000);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(server.guests, isEmpty);
    });

    test('a socket without the token is refused', () async {
      await expectLater(
        WebSocket.connect('ws://127.0.0.1:${server.port}/ws?t=bad'),
        throwsA(isA<WebSocketException>()),
      );
    });
  });
}
