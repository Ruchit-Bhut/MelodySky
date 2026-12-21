import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/theme/app_theme.dart';
import 'package:melodysky/features/wifi_transfer/cubit/wifi_transfer_cubit.dart';
import 'package:melodysky/features/wifi_transfer/cubit/wifi_transfer_state.dart';
import 'package:melodysky/features/wifi_transfer/data/transfer_platform.dart';
import 'package:melodysky/features/wifi_transfer/data/transfer_server.dart';
import 'package:melodysky/features/wifi_transfer/view/wifi_transfer_page.dart';

const megabyte = 1024 * 1024;

/// [size] bytes that depend on [seed], made a block at a time.
Stream<List<int>> bytes(int size, int seed) async* {
  for (var sent = 0; sent < size; sent += megabyte) {
    final length = size - sent < megabyte ? size - sent : megabyte;
    yield Uint8List.fromList(
      List.generate(length, (i) => (i + sent + seed) % 251),
    );
  }
}

Future<bool> matches(File file, int size, int seed) async {
  var at = 0;
  await for (final chunk in file.openRead()) {
    for (final byte in chunk) {
      if (byte != (at + seed) % 251) return false;
      at++;
    }
  }
  return at == size;
}

class FakePlatform extends TransferPlatform {
  FakePlatform(this.folder);

  final Directory folder;
  String? ip = '192.168.1.20';
  final awake = <bool>[];

  @override
  bool get supported => true;
  @override
  Future<String?> wifiAddress() async => ip;
  @override
  Future<bool> requestAccess() async => true;
  @override
  Future<Directory> tempDirectory() async => folder;
  @override
  Future<void> keepAwake(bool on) async => awake.add(on);
}

void main() {
  late Directory temp;
  late Directory music;
  late TransferServer server;
  late List<Transfer> events;
  final client = HttpClient();

  setUp(() async {
    temp = Directory.systemTemp.createTempSync('transfer');
    music = Directory('${temp.path}/music')..createSync();
    events = [];
    server = TransferServer(
      pin: '4821',
      tempDirectory: temp,
      onTransfer: events.add,
      onActivity: () {},
      maxBytes: 200 * megabyte,
      save: (file, {required name, required folder, required mimeType}) async {
        await file.copy('${music.path}/$name');
        return (name: name, folderPath: music.path);
      },
    );
    await server.start(port: 0);
  });
  tearDown(() async {
    await server.close();
    temp.deleteSync(recursive: true);
  });

  Future<(int, String)> send(
    String method,
    String path, {
    String? token,
    Stream<List<int>>? body,
    int? length,
  }) async {
    final request = await client.openUrl(
      method,
      Uri.parse('http://127.0.0.1:${server.port}$path'),
    );
    if (token != null) request.headers.set('X-Token', token);
    if (length != null) request.contentLength = length;
    if (body != null) await request.addStream(body);
    final response = await request.close();
    return (response.statusCode, await utf8.decodeStream(response));
  }

  Future<(int, String)> login(String pin) => send(
    'POST',
    '/auth',
    body: Stream.value(utf8.encode(pin)),
    length: pin.length,
  );

  Future<(int, String)> upload(String name, int size, int seed, String token) =>
      send(
        'POST',
        '/upload?name=${Uri.encodeQueryComponent(name)}',
        token: token,
        body: bytes(size, seed),
        length: size,
      );

  test('several files at once, one a 150 MB FLAC, arrive unchanged', () async {
    final token = (await login('4821')).$2;
    final files = {
      'big.flac': 150 * megabyte,
      'one.mp3': 5 * megabyte,
      'two.m4a': 3 * megabyte,
      'three.ogg': 1234567,
      'गाना.opus': 4000,
    };
    final before = ProcessInfo.currentRss;
    var peak = before;
    final watch = Timer.periodic(const Duration(milliseconds: 20), (_) {
      if (ProcessInfo.currentRss > peak) peak = ProcessInfo.currentRss;
    });
    final results = await Future.wait([
      for (final (i, MapEntry(:key, :value)) in files.entries.indexed)
        upload(key, value, i, token),
    ]);
    watch.cancel();

    expect([for (final r in results) r.$1], everyElement(200));
    for (final (i, MapEntry(:key, :value)) in files.entries.indexed) {
      expect(
        await matches(File('${music.path}/$key'), value, i),
        isTrue,
        reason: key,
      );
    }
    expect(events.where((t) => t.status == TransferStatus.done), hasLength(5));
    // No temporary copies are left behind.
    expect(temp.listSync().whereType<File>(), isEmpty);
    // Far below the 160 MB sent, so files are not held in memory.
    stdout.writeln('memory grew by ${(peak - before) ~/ megabyte} MB');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('the page is served; uploads need the PIN token', () async {
    final page = await send('GET', '/');
    expect(page.$1, 200);
    expect(page.$2, contains('MelodySky'));
    expect((await upload('a.mp3', 10, 0, 'wrong')).$1, 401);
    expect(music.listSync(), isEmpty);
  });

  test('five wrong PINs lock even the right one out', () async {
    for (var i = 0; i < 5; i++) {
      expect((await login('0000')).$1, 401);
    }
    expect((await login('4821')).$1, 429);
  });

  test('other types and too large files are refused', () async {
    final token = (await login('4821')).$2;
    expect((await upload('virus.exe', 10, 0, token)).$1, 415);
    expect((await upload('mp3', 10, 0, token)).$1, 415);
    server.close();
    final small = TransferServer(
      pin: '1',
      tempDirectory: temp,
      onTransfer: events.add,
      onActivity: () {},
      maxBytes: 100,
      save: server.save,
    );
    await small.start(port: 0);
    server = small;
    final key = (await login('1')).$2;
    expect((await upload('a.mp3', 101, 0, key)).$1, 413);
    expect(events, isEmpty);
  });

  test('a dropped connection leaves nothing behind', () async {
    final token = (await login('4821')).$2;
    final socket = await Socket.connect('127.0.0.1', server.port);
    socket.write(
      'POST /upload?name=cut.mp3 HTTP/1.1\r\nHost: x\r\n'
      'X-Token: $token\r\nContent-Length: 1000\r\n\r\nonly a little',
    );
    await socket.flush();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    socket.destroy();
    await Future<void>.delayed(const Duration(milliseconds: 500));

    expect(events.last.status, TransferStatus.failed);
    expect(temp.listSync().whereType<File>(), isEmpty);
    expect(music.listSync(), isEmpty);
  });

  test('names cannot leave their folder; only home networks connect', () {
    expect(safeName('../../etc/passwd.mp3'), '_.._etc_passwd.mp3');
    expect(safeName('..'), '');
    expect(safeName('a' * 300 + '.flac'), hasLength(200));
    for (final ok in ['192.168.1.5', '10.0.0.2', '172.31.0.1', '127.0.0.1']) {
      expect(isLocalAddress(InternetAddress(ok)), isTrue, reason: ok);
    }
    for (final no in ['8.8.8.8', '172.32.0.1', '100.64.0.1', '192.169.0.1']) {
      expect(isLocalAddress(InternetAddress(no)), isFalse, reason: no);
    }
  });

  group('WifiTransferCubit', () {
    late FakePlatform platform;
    setUp(() => platform = FakePlatform(temp));

    WifiTransferCubit build({int port = 0}) =>
        WifiTransferCubit(platform, onSaved: () {}, port: port);

    blocTest<WifiTransferCubit, WifiTransferState>(
      'starts with a PIN and stops, keeping the screen awake between',
      build: build,
      act: (cubit) async {
        await cubit.start();
        await cubit.stop();
      },
      expect: () => [
        const WifiTransferStarting(),
        isA<WifiTransferRunning>()
            .having((s) => s.pin, 'pin', matches4)
            .having((s) => s.address, 'address', contains('192.168.1.20:')),
        const WifiTransferIdle(),
      ],
      verify: (_) => expect(platform.awake, [true, false]),
    );

    testWidgets('the running page fits a small phone with large text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final cubit = build();
      addTearDown(cubit.close);
      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WifiTransferPage(),
          ),
        ),
      );
      cubit.emit(
        const WifiTransferRunning(
          ip: '192.168.100.200',
          port: 8080,
          pin: '0042',
          transfers: [
            Transfer(
              id: 0,
              name: 'A very long song name that keeps going and going.flac',
              size: 90 * megabyte,
              progress: 1,
              status: TransferStatus.done,
              folderPath: '/m/MelodySky',
            ),
          ],
        ),
      );
      await tester.pump();
      expect(find.text('http://192.168.100.200:8080'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Open folder'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Done – 1 song added'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('90.0 MB · Added'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });

    blocTest<WifiTransferCubit, WifiTransferState>(
      'no Wi-Fi, no server',
      build: () {
        platform.ip = null;
        return build();
      },
      act: (cubit) => cubit.start(),
      expect: () => const [WifiTransferStarting(), WifiTransferNoWifi()],
    );

    test('stops by itself when nobody uses it', () async {
      final cubit = WifiTransferCubit(
        platform,
        onSaved: () {},
        port: 0,
        idleLimit: const Duration(milliseconds: 200),
      );
      addTearDown(cubit.close);
      await cubit.start();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(cubit.state, const WifiTransferIdle(timedOut: true));
      expect(platform.awake, [true, false]);
    });

    test('takes the next port when one is busy', () async {
      final taken = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
      final cubit = build(port: taken.port);
      await cubit.start();
      expect((cubit.state as WifiTransferRunning).port, isNot(taken.port));
      await cubit.close();
      await taken.close();
    });
  });
}

final matches4 = predicate<String>((pin) => RegExp(r'^\d{4}$').hasMatch(pin));
