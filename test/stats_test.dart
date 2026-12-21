import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/history/cubit/history_cubit.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/features/stats/cubit/listening_stats.dart';
import 'package:melodysky/features/insights/cubit/insights_state.dart';
import 'package:melodysky/features/wrapped/cubit/wrapped_banner_cubit.dart';
import 'package:melodysky/features/wrapped/models/wrapped_period.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

PlayRecord record(
  String id,
  DateTime at, {
  bool skipped = false,
  String artist = 'A',
  String? folder = '/storage/emulated/0/Music/Bollywood',
  int seconds = 60,
}) => PlayRecord(
  songId: id,
  title: 'Song $id',
  artist: artist,
  folderPath: folder,
  startedAt: at,
  listened: Duration(seconds: seconds),
  skipped: skipped,
);

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  group('counting', () {
    late FakeMusicRepository music;
    late PlayHistory history;
    late HistoryCubit cubit;
    var clock = DateTime(2026, 11, 5, 23);

    setUp(() {
      music = FakeMusicRepository();
      history = PlayHistory(MemoryBox());
      cubit = HistoryCubit(
        music,
        history: history,
        clock: () => clock = clock.add(const Duration(seconds: 1)),
      );
      music.playing.add(true);
    });
    tearDown(() => cubit.close());

    Song song(String id, int seconds) => Song(
      id: id,
      title: 'Song $id',
      artist: 'A',
      duration: Duration(seconds: seconds),
      folder: '/m/x',
    );

    Future<void> start(Song song) async {
      music.songs.add(song);
      await pumpEventQueue();
    }

    Future<void> listen(int from, int to) async {
      for (var second = from; second <= to; second++) {
        music.positions.add(Duration(seconds: second));
      }
      await pumpEventQueue();
    }

    test('30 s counts, less is a skip, never loaded is neither', () async {
      await start(song('a', 200));
      await listen(1, 31);
      await start(song('b', 200));
      await listen(1, 10);
      await start(song('c', 200));
      await start(song('d', 200));
      await pumpEventQueue();

      final records = history.all();
      expect(
        [for (final r in records) '${r.songId} ${r.skipped}'],
        ['a false', 'b true'],
      );
      expect(records.first.listened.inSeconds, 31);
      expect(records.first.folderPath, '/m/x');
      expect(cubit.state.plays, {'a': 1});
    });

    test('half of a short song counts, and each repeat counts', () async {
      await start(song('s', 20));
      await listen(1, 20);
      await listen(0, 20);
      await start(song('t', 200));

      expect(history.all().where((r) => !r.skipped), hasLength(2));
      expect(cubit.state.plays, {'s': 2});
    });
  });

  test('records survive the trip to disk; junk is ignored', () async {
    final box = MemoryBox()..data['x'] = {'songId': 3};
    final history = PlayHistory(box);
    final one = record('a', DateTime(2026, 11, 1, 8), skipped: true);
    await history.save(one);
    await history.markSeen('2026-11');
    expect(history.all(), [one]);
  });

  test('totals, top lists and skips stay inside the period', () {
    final at = DateTime(2026, 11, 10, 23);
    final stats = ListeningStats.of(
      [
        record('1', at),
        record('2', at, artist: 'B', folder: '/m/Rock'),
        record('2', at, artist: 'B', folder: '/m/Rock'),
        record('3', at, artist: 'Unknown artist', seconds: 90),
        record('1', at, skipped: true, seconds: 5),
        record('9', DateTime(2026, 10, 31)),
      ],
      now: DateTime(2026, 12, 14),
      from: DateTime(2026, 11),
      to: DateTime(2026, 12),
    );

    expect(stats.time.inSeconds, 275);
    expect((stats.plays, stats.uniqueSongs), (4, 3));
    expect([for (final t in stats.songs) t.key], ['2', '3', '1']);
    expect(
      [for (final t in stats.artists) '${t.name} ${t.count}'],
      ['B 2', 'A 1'],
    );
    expect(stats.folders.map((t) => t.name), ['Bollywood', 'Rock']);
    expect(stats.skipped.single.key, '1');
    expect(stats.peakHour, 23);
    expect(stats.personality, 'Night owl');
  });

  test('streaks: today may be empty; a missed day ends it', () {
    ListeningStats on(List<int> days, int today) => ListeningStats.of([
      for (final day in days) record('a', DateTime(2026, 3, day, 12)),
    ], now: DateTime(2026, 3, today));
    // Across a clock change in many countries.
    final stats = on([1, 2, 3, 4, 7, 8, 28, 29, 30], 31);
    expect((stats.currentStreak, stats.longestStreak), (3, 4));
    expect(on([1, 2], 4).currentStreak, 0);
    expect(on([], 4).longestStreak, 0);
  });

  test('personality and periods', () {
    String at(List<int> hours) => ListeningStats.of([
      for (final h in hours) record('a', DateTime(2026, 3, 2, h)),
    ], now: DateTime(2026, 3, 2)).personality;
    expect(at([6, 7, 14]), 'Early riser');
    expect(at([9, 14, 18, 20, 23]), 'All-day listener');

    final january = DateTime(2027, 1, 1);
    expect(WrappedPeriod.lastMonth(january).title, 'December');
    expect(WrappedPeriod.lastMonth(january).id, '2026-12');
    expect(WrappedPeriod.lastYear(january).title, '2026');
    expect(WrappedPeriod.lastYear(DateTime(2026, 11, 30)).title, '2025');
    expect(WrappedPeriod.lastYear(DateTime(2026, 12, 1)).title, '2026');
    expect(
      InsightsPeriod.week.start(DateTime(2026, 12, 16)),
      DateTime(2026, 12, 14),
    );
  });

  test('weekends make a weekend listener', () {
    String on(List<int> days) => ListeningStats.of([
      // 1 March 2026 is a Sunday.
      for (final day in days) record('a', DateTime(2026, 3, day, 14)),
    ], now: DateTime(2026, 3, 9)).personality;
    expect(on([1, 7, 8, 3]), 'Weekend listener');
    expect(on([1, 2, 3, 4]), 'All-day listener');
  });

  test('the banner needs 20 plays and leaves once opened', () async {
    final history = PlayHistory(MemoryBox());
    WrappedBannerCubit banner() =>
        WrappedBannerCubit(history, clock: () => DateTime(2026, 11, 2));
    for (var i = 0; i < 19; i++) {
      await history.save(record('a', DateTime(2026, 10, 1, 0, i)));
    }
    expect(banner().state, isNull);
    await history.save(record('a', DateTime(2026, 10, 2)));
    final cubit = banner();
    expect(cubit.state?.title, 'October');
    await cubit.dismiss(cubit.state!);
    expect(cubit.state, isNull);
    expect(banner().state, isNull);
  });

  for (final (size, scale) in [
    (const Size(360, 640), 1.4),
    (const Size(412, 915), 1.0),
  ]) {
    testWidgets('Insights to the whole story on $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final history = PlayHistory(MemoryBox());
      final month = WrappedPeriod.lastMonth(DateTime.now());
      for (var i = 0; i < 25; i++) {
        await history.save(
          record(
            '${i % 7}',
            month.from.add(Duration(hours: i)),
            artist: 'A very long artist name that goes on and on',
          ),
        );
      }
      await tester.pumpWidget(
        MyApp(
          repository: FakeMusicRepository(),
          settings: SettingsCubit(),
          lyrics: fakeLyrics(),
          history: history,
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 500));

      await tester.tap(find.byIcon(PhosphorIconsRegular.chartLineUp).last);
      await tester.pumpAndSettle();
      // The chips scroll sideways on a narrow screen with large text.
      await tester.ensureVisible(find.text('All time'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All time'));
      await tester.pumpAndSettle();
      expect(find.text('25'), findsOneWidget);
      final entry = find.text('Your ${month.title} Wrapped');
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(entry);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(find.text('Your ${month.title} on MelodySky'), findsOneWidget);
      // Holding pauses: nothing moves on however long.
      final hold = await tester.startGesture(const Offset(300, 300));
      await tester.pump(const Duration(seconds: 20));
      await hold.up(timeStamp: const Duration(seconds: 20));
      await tester.pump();
      expect(find.text('Your ${month.title} on MelodySky'), findsOneWidget);
      // Left alone, it moves on after six seconds.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('You listened for'), findsOneWidget);
      // A tap on the left goes back.
      await tester.tapAt(Offset(30, size.height / 2));
      await tester.pump();
      expect(find.text('Your ${month.title} on MelodySky'), findsOneWidget);
      for (var i = 0; i < 7; i++) {
        await tester.tapAt(Offset(size.width - 30, size.height / 2));
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
      }
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('MelodySky'), findsOneWidget);
    });
  }

  testWidgets('a new listener is told what will appear', (tester) async {
    await tester.pumpWidget(
      MyApp(
        repository: FakeMusicRepository(),
        settings: SettingsCubit(),
        lyrics: fakeLyrics(),
        history: PlayHistory(MemoryBox()),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    await tester.tap(find.byIcon(PhosphorIconsRegular.chartLineUp).last);
    await tester.pumpAndSettle();
    expect(
      find.text('Play some music and your insights will show up here.'),
      findsOneWidget,
    );
    expect(find.textContaining('Wrapped'), findsNothing);
  });
}
