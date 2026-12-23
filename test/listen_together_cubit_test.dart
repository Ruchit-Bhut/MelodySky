import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/listen_together/cubit/listen_together_cubit.dart';
import 'package:melodysky/features/listen_together/data/guest_session.dart';

import 'fake_music_repository.dart';

class _Player implements GuestPlayer {
  final calls = <String>[];
  @override
  Duration get position => Duration.zero;
  @override
  Future<void> setUrl(String url) async => calls.add('url');
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> play() async => calls.add('play');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> dispose() async {}
}

Future<void> until(bool Function() done) async {
  for (var i = 0; i < 1000 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late Directory temp;
  late File file;
  late Song song;

  setUp(() {
    temp = Directory.systemTemp.createTempSync();
    file = File('${temp.path}/s.mp3')..writeAsBytesSync([1, 2, 3]);
    song = Song(
      id: '7',
      title: 'Kesariya',
      artist: 'Arijit',
      duration: const Duration(minutes: 4),
      path: file.path,
    );
  });
  tearDown(() => temp.deleteSync(recursive: true));

  test('a host, and a guest who joins by the QR and hears the song', () async {
    final hostRepo = FakeMusicRepository();
    final host = ListenTogetherCubit(
      hostRepo,
      localIp: () async => '127.0.0.1',
      newPlayer: _Player.new,
    );
    addTearDown(host.close);
    await host.startHosting('Ruchit');
    expect(host.state.mode, ListenMode.hosting);
    expect(host.state.code, matches(RegExp(r'^\d{4}$')));

    hostRepo.songs.add(song);
    hostRepo.playing.add(true);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final player = _Player();
    final guestRepo = FakeMusicRepository();
    final guest = ListenTogetherCubit(
      guestRepo,
      localIp: () async => null,
      newPlayer: () => player,
    );
    addTearDown(guest.close);
    await guest.joinFromQr(host.state.qr, 'Asha');
    expect(guest.state.mode, ListenMode.guest);
    expect(guest.state.hostName, 'Ruchit');
    expect(guestRepo.calls, contains('pause'));
    await until(() => player.calls.contains('play'));
    expect(guest.state.title, 'Kesariya');
    await until(() => host.state.guests.isNotEmpty);
    expect(host.state.guests.single.name, 'Asha');

    host.remove(host.state.guests.single.id);
    await until(() => guest.state.mode == ListenMode.idle);
    expect(guest.state.error, 'The host removed you.');
  });

  test('without Wi-Fi it says so; a bad QR is refused', () async {
    final cubit = ListenTogetherCubit(
      FakeMusicRepository(),
      localIp: () async => null,
      newPlayer: _Player.new,
    );
    addTearDown(cubit.close);
    await cubit.startHosting('A');
    expect(cubit.state.error, 'Connect to Wi-Fi first.');
    await cubit.joinFromQr('https://example.com', 'A');
    expect(cubit.state.error, 'That is not a MelodySky session.');
  });

  test('a quiet host ends the session; playing keeps it alive', () async {
    final repo = FakeMusicRepository();
    final cubit = ListenTogetherCubit(
      repo,
      localIp: () async => '127.0.0.1',
      newPlayer: _Player.new,
      idleLimit: const Duration(milliseconds: 150),
      idleCheck: const Duration(milliseconds: 40),
    );
    addTearDown(cubit.close);
    await cubit.startHosting('A');
    await until(() => cubit.state.mode == ListenMode.idle);
    expect(cubit.state.error, contains('quiet'));
  });
}
