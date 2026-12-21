import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/cast/cubit/cast_cubit.dart';
import 'package:melodysky/features/cast/data/cast_backend.dart';

import 'fake_music_repository.dart';

class _Backend implements CastBackend {
  final calls = <String>[];
  final found = StreamController<List<CastTarget>>.broadcast();
  final session = StreamController<bool>.broadcast();
  bool allow = true;
  String? lastUrl;

  @override
  Stream<List<CastTarget>> get targets => found.stream;
  @override
  Future<void> startDiscovery() async => calls.add('discover');
  @override
  Future<void> stopDiscovery() async => calls.add('stopDiscovery');
  @override
  Future<bool> connect(CastTarget target) async => allow;
  @override
  Stream<bool> get connected => session.stream;
  @override
  Future<void> load({
    required String url,
    required String mime,
    required String title,
    required String artist,
    String? album,
    String? artUrl,
    required Duration position,
    required bool playing,
  }) async {
    lastUrl = url;
    calls.add(
      'load $title ${position.inSeconds}s ${playing ? 'play' : 'pause'}',
    );
  }

  @override
  Future<void> play() async => calls.add('play');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> seek(Duration position) async =>
      calls.add('seek ${position.inSeconds}');
  @override
  Future<void> disconnect() async => calls.add('disconnect');
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

void main() {
  late Directory temp;
  late Song song;
  late FakeMusicRepository repo;
  late _Backend backend;
  late CastCubit cubit;
  const tv = CastTarget('tv', 'Living Room TV', 'Chromecast');

  setUp(() {
    temp = Directory.systemTemp.createTempSync();
    final file = File('${temp.path}/s.mp3')..writeAsBytesSync([1, 2, 3]);
    song = Song(
      id: '7',
      title: 'Kesariya',
      artist: 'Arijit',
      duration: const Duration(minutes: 4),
      path: file.path,
    );
    repo = FakeMusicRepository();
    backend = _Backend();
    cubit = CastCubit(repo, backend, localIp: () async => '127.0.0.1');
  });
  tearDown(() async {
    await cubit.close();
    temp.deleteSync(recursive: true);
  });

  test('discovering lists devices, and stopping goes back to idle', () async {
    await cubit.discover();
    expect(cubit.state.status, CastStatus.discovering);
    backend.found.add([tv]);
    await settle();
    expect(cubit.state.targets.single.name, 'Living Room TV');
    await cubit.stopDiscovery();
    expect(cubit.state.status, CastStatus.idle);
  });

  test('casting mutes the phone, follows play, seek and next song', () async {
    await cubit.cast(tv);
    expect(cubit.state.casting, isTrue);
    expect(repo.volume, 0);

    repo.songs.add(song);
    repo.playing.add(true);
    await settle();
    expect(backend.calls, contains('load Kesariya 0s play'));
    expect(backend.lastUrl, startsWith('http://127.0.0.1:'));
    expect(backend.lastUrl, contains('/stream/7?t='));

    repo.positions.add(const Duration(seconds: 1));
    repo.positions.add(const Duration(seconds: 90)); // a seek
    await settle();
    expect(backend.calls, contains('seek 90'));

    repo.playing.add(false);
    await settle();
    expect(backend.calls.last, 'pause');

    await cubit.stop();
    expect(repo.volume, 0.8);
    expect(backend.calls.last, 'disconnect');
    expect(cubit.state.status, CastStatus.idle);
  });

  test('losing the TV puts the sound back on the phone', () async {
    await cubit.cast(tv);
    backend.session.add(false);
    await settle();
    expect(repo.volume, 0.8);
    expect(cubit.state.status, CastStatus.error);
    expect(cubit.state.message, contains('Back on the phone'));
  });

  test('a failed connection and no Wi-Fi are reported', () async {
    backend.allow = false;
    await cubit.cast(tv);
    expect(cubit.state.message, 'Could not connect to Living Room TV.');
    expect(repo.volume, 0.8);

    final offline = CastCubit(repo, backend, localIp: () async => null);
    addTearDown(offline.close);
    await offline.cast(tv);
    expect(offline.state.message, 'Connect to Wi-Fi first.');
  });
}
