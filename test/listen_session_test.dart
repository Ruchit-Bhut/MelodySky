import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/features/listen_together/data/discovery.dart';
import 'package:melodysky/features/listen_together/data/guest_session.dart';
import 'package:melodysky/features/listen_together/data/listen_server.dart';

class _Player implements GuestPlayer {
  final calls = <String>[];
  Duration pos = Duration.zero;

  @override
  Duration get position => pos;
  @override
  Future<void> setUrl(String url) async => calls.add('url $url');
  @override
  Future<void> seek(Duration position) async {
    pos = position;
    calls.add('seek ${position.inMilliseconds}');
  }

  @override
  Future<void> play() async => calls.add('play');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> setSpeed(double speed) async => calls.add('speed $speed');
  @override
  Future<void> dispose() async {}
}

Future<void> until(bool Function() done) async {
  for (var i = 0; i < 1000 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

Map<String, dynamic> state({
  required int pos,
  required bool playing,
  bool seek = false,
}) => {
  'type': 'state',
  'key': 'k1',
  'url': '/stream/k1',
  'title': 'Song',
  'artist': 'Band',
  'playing': playing,
  'pos': pos,
  'at': DateTime.now().millisecondsSinceEpoch,
  'seek': seek,
};

void main() {
  late ListenServer server;
  late _Player player;
  late GuestSession guest;
  final closed = <String>[];
  final songs = <SongInfo>[];

  setUp(() async {
    closed.clear();
    songs.clear();
    server = ListenServer(
      token: 'tok',
      onGuests: (_) {},
      state: () => state(pos: 5000, playing: true),
    );
    await server.start();
    player = _Player();
    guest = GuestSession(
      JoinInfo(
        host: '127.0.0.1',
        port: server.port,
        token: 'tok',
        name: 'Host',
      ),
      'Asha',
      player,
      onSong: songs.add,
      onClosed: closed.add,
    );
    await guest.connect();
  });
  tearDown(() async {
    await guest.leave();
    await server.close();
  });

  test(
    'joining starts the song near the host position, after the clock sync',
    () async {
      await until(() => player.calls.contains('play'));
      expect(
        player.calls.first,
        'url http://127.0.0.1:${server.port}/stream/k1?t=tok',
      );
      final seek = int.parse(
        player.calls.firstWhere((c) => c.startsWith('seek')).split(' ')[1],
      );
      expect(seek, inInclusiveRange(5000, 6500));
      expect(guest.offset!.abs(), lessThan(100)); // same machine, same clock
      expect(songs.last.title, 'Song');
    },
  );

  test('pause, seek and drift from the host reach the guest', () async {
    await until(() => player.calls.contains('play'));
    player.calls.clear();

    server.broadcast(state(pos: 9000, playing: false));
    await until(() => player.calls.contains('pause'));
    expect(player.calls, ['pause', 'seek 9000']);

    player.calls.clear();
    server.broadcast(state(pos: 30000, playing: true, seek: true));
    await until(() => player.calls.contains('play'));
    expect(player.calls.first, startsWith('seek 30'));

    player.calls.clear();
    player.pos = const Duration(
      milliseconds: 30100,
    ); // 100 ms ahead of the host
    server.broadcast(state(pos: 30000, playing: true));
    await until(() => player.calls.isNotEmpty);
    expect(player.calls.single, 'speed 0.98');
  });

  test(
    'the host ending the session, or removing the guest, is reported',
    () async {
      await until(() => server.guests.isNotEmpty);
      server.kick(server.guests.single.id);
      await until(() => closed.isNotEmpty);
      expect(closed.single, 'The host removed you.');
    },
  );

  test('a code finds the host; a wrong code finds nobody', () async {
    final responder = DiscoveryResponder(
      code: '4821',
      name: 'Asha',
      port: 1234,
      token: 'tok',
      udpPort: 45999,
    );
    await responder.start();
    addTearDown(responder.close);
    final loopback = InternetAddress.loopbackIPv4;
    final found = await findHost('4821', target: loopback, udpPort: 45999);
    expect(found!.port, 1234);
    expect(found.token, 'tok');
    expect(
      await findHost(
        '0000',
        target: loopback,
        udpPort: 45999,
        timeout: const Duration(milliseconds: 300),
      ),
      isNull,
    );
  });

  test('QR links round trip, and only local addresses are accepted', () {
    const info = JoinInfo(
      host: '192.168.1.5',
      port: 80,
      token: 'abc',
      name: 'A B',
    );
    final back = JoinInfo.fromQr(info.qr)!;
    expect(
      (back.host, back.port, back.token, back.name),
      ('192.168.1.5', 80, 'abc', 'A B'),
    );
    expect(JoinInfo.fromQr('melodysky://join?h=8.8.8.8&p=80&t=x'), isNull);
    expect(
      JoinInfo.fromQr('https://evil.example/join?h=192.168.1.5&p=1&t=x'),
      isNull,
    );
  });
}
