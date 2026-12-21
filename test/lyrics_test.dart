import 'package:melodysky/features/lyrics/data/lyrics_repository.dart';
import 'package:melodysky/features/player/widgets/turntable/record_disc.dart';
import 'package:melodysky/features/player/widgets/seek_bar.dart';
import 'package:melodysky/features/lyrics/view/lyrics_view.dart';
import 'package:clock/clock.dart';
import 'package:melodysky/features/history/data/play_history.dart';

import 'dart:convert';
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/lyrics/cubit/lyrics_cubit.dart';
import 'package:melodysky/features/lyrics/cubit/lyrics_state.dart';
import 'package:melodysky/features/lyrics/data/lrclib_client.dart';
import 'package:melodysky/features/lyrics/models/lrc_parser.dart';
import 'package:melodysky/features/player/bloc/player_bloc.dart';
import 'package:melodysky/features/player/bloc/player_event.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

const lrc = '[00:05.00]one\n[00:10.00]two\n[00:20.00]three';

String row(String? synced, {int seconds = 240, bool instrumental = false}) =>
    jsonEncode({
      'trackName': 'Test song',
      'artistName': 'Test artist',
      'duration': seconds,
      'syncedLyrics': synced,
      'plainLyrics': null,
      'instrumental': instrumental,
    });

FakeServer answering(String body) =>
    FakeServer()..respond = (_) => (status: 200, body: body);

Duration s(int seconds) => Duration(seconds: seconds);

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  group('LrcParser', () {
    test('stamps, repeats, order and metadata', () {
      final lines = LrcParser.parse(
        '[ar:Someone]\n[00:12.5][01:00.00] chorus\n[00:03.250]intro\n'
        'no stamp\n[00:30]',
      );
      expect(
        [for (final l in lines) '${l.time.inMilliseconds} ${l.text}'],
        ['3250 intro', '12500 chorus', '30000 ', '60000 chorus'],
      );
    });

    test('offset shows lines earlier and never goes below zero', () {
      final lines = LrcParser.parse(
        '[offset:+1500]\r\n[00:01.00]a\r\n[00:10.00]b\r\n',
      );
      expect([for (final l in lines) l.time.inMilliseconds], [0, 8500]);
      expect(lines.last.text, 'b');
    });

    test('word stamps, repeated lines keep their timing', () {
      final lines = LrcParser.parse(
        '[00:10.00][00:30.00]<00:10.00>Hello <00:10.50>world<00:11.00>',
      );
      expect(lines.first.text, 'Hello world');
      expect([for (final w in lines.first.words) w.text], ['Hello ', 'world']);
      expect(lines.last.words.last.time.inMilliseconds, 30500);
    });

    test('plain text has no lines', () {
      expect(LrcParser.parse('just words\nmore words'), isEmpty);
    });

    test('binary search finds the line being sung', () {
      final lines = LrcParser.parse(lrc);
      expect(
        [
          for (final t in [0, 5, 9, 10, 25]) lineIndexAt(lines, s(t)),
        ],
        [-1, 0, 0, 1, 2],
      );
    });
  });

  group('sources', () {
    test('404 falls back to search, closest synced within 3 s', () async {
      final server = FakeServer()
        ..respond = (uri) => uri.path.endsWith('get')
            ? (status: 404, body: '')
            : (
                status: 200,
                body:
                    '[${row('[00:01.00]far', seconds: 250)},'
                    '${row('[00:01.00]near', seconds: 242)}]',
              );
      final found = await LrcLibClient(server.call).find(testSong);
      expect(found?.text, '[00:01.00]near');
      expect(server.requests.first.queryParameters['duration'], '240');
      expect(server.requests, hasLength(2));
    });

    test('found and not found are both cached', () async {
      final missing = FakeServer()
        ..respond = (uri) => uri.path.endsWith('get')
            ? (status: 404, body: '')
            : (status: 200, body: '[]');
      for (final (server, asked) in [(answering(row(lrc)), 1), (missing, 2)]) {
        final repository = fakeLyrics(server: server);
        for (var i = 0; i < 2; i++) {
          await repository.load(testSong, autoDownload: true, wifiOnly: false);
        }
        expect(server.requests, hasLength(asked));
      }
    });

    test('a failed refresh keeps the saved lyrics', () async {
      final server = answering(row(lrc));
      final repository = fakeLyrics(server: server);
      Future<Lyrics?> load({bool refresh = false}) => repository.load(
        testSong,
        autoDownload: true,
        wifiOnly: false,
        refresh: refresh,
      );
      await load();
      server.respond = (_) => (status: 500, body: '');
      await expectLater(load(refresh: true), throwsA(isA<HttpException>()));
      expect((await load())?.text, lrc);
    });

    test('.lrc file beats tags and server; remove beats the file', () async {
      final folder = Directory.systemTemp.createTempSync();
      addTearDown(() => folder.deleteSync(recursive: true));
      File('${folder.path}/a.lrc').writeAsStringSync('﻿[00:01.00]file');
      final song = Song(
        id: 'a',
        title: 'T',
        artist: 'A',
        duration: s(240),
        path: '${folder.path}/a.mp3',
      );
      final server = answering(row(lrc));
      final repository = fakeLyrics(server: server, tag: 'tag text');
      Future<String?> load() async => (await repository.load(
        song,
        autoDownload: true,
        wifiOnly: false,
      ))?.text;

      expect(await load(), '[00:01.00]file');
      expect(server.requests, isEmpty);
      await repository.remove('a');
      expect(await load(), isNull);
      expect(File('${folder.path}/a.lrc').existsSync(), isTrue);
    });

    test('automatic download respects off and Wi-Fi only', () async {
      final server = answering(row(lrc));
      final repository = fakeLyrics(server: server, wifi: false);
      expect(
        await repository.load(testSong, autoDownload: false, wifiOnly: false),
        isNull,
      );
      expect(
        await repository.load(testSong, autoDownload: true, wifiOnly: true),
        isNull,
      );
      expect(server.requests, isEmpty);
      // Asking for it is allowed anyway.
      final asked = await repository.load(
        testSong,
        autoDownload: false,
        wifiOnly: true,
        refresh: true,
      );
      expect(asked?.text, lrc);
    });
  });

  test('"not found" is asked about again after a week', () async {
    var answer = (status: 404, body: '');
    var asked = 0;
    final repository = LyricsRepository(
      box: MemoryBox(),
      client: LrcLibClient((uri) async {
        asked++;
        return uri.path.endsWith('search') ? (status: 200, body: '[]') : answer;
      }),
      isOnWifi: () async => true,
      embedded: (_) async => null,
    );
    Future<Lyrics?> load() =>
        repository.load(testSong, autoDownload: true, wifiOnly: false);
    final start = DateTime(2026, 1, 1);

    await withClock(Clock.fixed(start), load);
    final first = asked;
    await withClock(Clock.fixed(start.add(const Duration(days: 6))), load);
    expect(asked, first);
    await withClock(Clock.fixed(start.add(const Duration(days: 8))), load);
    expect(asked, first * 2);
  });

  testWidgets('lyrics mode shrinks the record and leaves the seek bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final music = FakeMusicRepository();
    await tester.pumpWidget(
      MyApp(
        repository: music,
        settings: SettingsCubit(),
        lyrics: fakeLyrics(),
        history: PlayHistory(MemoryBox()),
      ),
    );
    music.songs.add(testSong);
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    await tester.tap(find.bySemanticsLabel('Open now playing'));
    await tester.pumpAndSettle();
    final bar = tester.getRect(find.byKey(SeekBar.trackKey));
    final big = tester.getSize(find.byType(RecordDisc)).width;

    await tester.tap(find.text('Lyrics'));
    await tester.pumpAndSettle();
    final mini = tester.getRect(find.byType(RecordDisc));
    expect(mini.width, closeTo(56 * RecordDisc.platterScale, 0.1));
    expect(mini.center.dx, closeTo(52, 0.1));
    expect(tester.getRect(find.byKey(SeekBar.trackKey)), bar);
    expect(find.byType(LyricsView), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Back leaves the lyrics, not the player.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LyricsView), findsNothing);
    expect(tester.getSize(find.byType(RecordDisc)).width, big);

    await tester.tap(find.text('Lyrics'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Back to the record player'));
    await tester.pumpAndSettle();
    expect(find.byType(LyricsView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('LyricsCubit', () {
    late FakeMusicRepository music;
    late PlayerBloc player;
    late SettingsCubit settings;

    setUp(() async {
      music = FakeMusicRepository();
      settings = SettingsCubit();
      player = PlayerBloc(music, settings)..add(const SongChanged(testSong));
      await pumpEventQueue();
    });
    tearDown(() => player.close());

    Future<void> at(int seconds) async {
      player.add(PositionUpdated(s(seconds)));
      await pumpEventQueue();
    }

    final lines = LrcParser.parse(lrc);
    LyricsCubit cubit(FakeServer server) =>
        LyricsCubit(player, fakeLyrics(server: server), settings);

    blocTest<LyricsCubit, LyricsState>(
      'emits only when the line changes; shift moves and saves the offset',
      build: () => cubit(answering(row(lrc))),
      act: (cubit) async {
        await pumpEventQueue();
        await at(6);
        await at(7);
        await at(11);
        await cubit.shift(s(2));
      },
      expect: () => [
        LyricsSynced(lines),
        LyricsSynced(lines, index: 0),
        LyricsSynced(lines, index: 1),
        LyricsSynced(lines, index: 0, offset: s(2)),
      ],
    );

    blocTest<LyricsCubit, LyricsState>(
      'instrumental',
      build: () => cubit(answering(row(null, instrumental: true))),
      expect: () => const [LyricsInstrumental()],
    );

    blocTest<LyricsCubit, LyricsState>(
      'plain text, then removed, then downloaded again',
      build: () => cubit(answering(row('no stamps here'))),
      act: (cubit) async {
        await pumpEventQueue();
        await cubit.remove();
        await cubit.refresh();
      },
      expect: () => const [
        LyricsPlain('no stamps here'),
        LyricsLoading(),
        LyricsNotFound(),
        LyricsLoading(),
        LyricsPlain('no stamps here'),
      ],
    );

    blocTest<LyricsCubit, LyricsState>(
      'a failing server is an error and is not cached',
      build: () =>
          cubit(FakeServer()..respond = (_) => (status: 500, body: '')),
      expect: () => [isA<LyricsError>()],
      errors: () => [isA<HttpException>()],
    );

    blocTest<LyricsCubit, LyricsState>(
      'downloading off',
      build: () {
        settings.setAutoDownloadLyrics(false);
        return cubit(FakeServer());
      },
      expect: () => const [LyricsNotFound(notDownloaded: true)],
    );

    blocTest<LyricsCubit, LyricsState>(
      'a new song loads its own lyrics',
      build: () => cubit(answering(row('words'))),
      act: (cubit) async {
        await pumpEventQueue();
        player.add(const SongChanged(null));
        await pumpEventQueue();
      },
      expect: () => const [LyricsPlain('words'), LyricsNotFound()],
    );
  });

  for (final size in const [Size(360, 640), Size(412, 915)]) {
    testWidgets('player to lyrics on $size: follow, tap to seek, search', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final music = FakeMusicRepository();
      final server = answering(
        row(
          [
            for (var i = 0; i < 40; i++)
              '[00:${i.toString().padLeft(2, '0')}.00]line $i',
          ].join('\n'),
        ),
      );
      await tester.pumpWidget(
        MyApp(
          repository: music,
          settings: SettingsCubit(),
          lyrics: fakeLyrics(server: server),
          history: PlayHistory(MemoryBox()),
        ),
      );
      music.songs.add(testSong);
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await tester.tap(find.bySemanticsLabel('Open now playing'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lyrics'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      music.positions.add(s(20));
      await tester.pumpAndSettle();
      final page = tester.getRect(find.byType(SingleChildScrollView).last);
      // The player itself must not move as the lines follow the song.
      final player = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(player.position.pixels, 0);
      final active = tester.getCenter(find.text('line 20')).dy;
      expect((active - page.top) / page.height, closeTo(0.35, 0.05));

      // Scrolling away shows the chip, which leaves after 4 s.
      await tester.drag(find.text('line 20'), const Offset(0, -150));
      await tester.pump();
      expect(find.text('Back to current line'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Back to current line'), findsNothing);

      await tester.tap(find.text('line 22'));
      await tester.pump();
      expect(music.calls, contains('seek 22'));

      await tester.tap(find.byTooltip('Lyrics options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search lyrics'));
      await tester.pumpAndSettle();
      expect(find.text('Searches lrclib.net'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
