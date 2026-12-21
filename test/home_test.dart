import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/core/widgets/floating_nav_bar.dart';
import 'package:melodysky/features/history/cubit/history_cubit.dart';
import 'package:melodysky/features/home/models/home_summary.dart';
import 'package:melodysky/features/playlists/cubit/playlists_cubit.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

Song song(String id, {String? folder, DateTime? added}) => Song(
  id: id,
  title: 'Song $id',
  artist: 'Artist',
  duration: const Duration(minutes: 3),
  folder: folder,
  dateAdded: added,
);

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  test('a play counts after 30 s of listening; seeks do not count', () async {
    final repository = FakeMusicRepository();
    final history = HistoryCubit(
      repository,
      clock: () => DateTime(2026, 12, 16),
    );
    addTearDown(history.close);
    Future<void> at(int seconds) async {
      repository.positions.add(Duration(seconds: seconds));
      await pumpEventQueue();
    }

    repository.songs.add(song('a'));
    repository.playing.add(true);
    await pumpEventQueue();
    await at(2);
    await at(60); // a seek
    expect(history.state.plays, isEmpty);
    for (var second = 62; second <= 90; second += 2) {
      await at(second);
    }

    expect(history.state.plays, {'a': 1});
    expect(history.state.recentIds, ['a']);
    expect(history.state.lastSongId, 'a');
    repository.playing.add(false);
    await pumpEventQueue();
    expect(history.state.timeThisWeek(DateTime(2026, 12, 16)).inSeconds, 32);
    // Restored from disk.
    final restored = HistoryCubit(FakeMusicRepository());
    addTearDown(restored.close);
    expect(restored.state.plays, {'a': 1});
  });

  test('the week starts on Monday', () {
    const state = HistoryState(
      secondsByDay: {'2026-12-13': 100, '2026-12-14': 7, '2026-12-16': 5},
    );
    expect(state.timeThisWeek(DateTime(2026, 12, 16)).inSeconds, 12);
    expect(listeningTime(const Duration(minutes: 200)), '3h 20m');
  });

  test('summary: top folder, most played, recently added, resume queue', () {
    final now = DateTime(2026, 12, 16);
    final songs = [
      song('1', folder: '/m/A', added: DateTime(2026, 1, 1)),
      song('2', folder: '/m/A', added: DateTime(2026, 12, 10)),
      song('3', folder: '/m/B', added: DateTime(2026, 12, 12)),
    ];
    final summary = HomeSummary.from(
      songs,
      const HistoryState(plays: {'3': 4, '1': 1, 'gone': 9}, lastSongId: '2'),
      now,
    );

    expect([for (final f in summary.folders) f.path], ['/m/B', '/m/A']);
    expect([for (final s in summary.mostPlayed) s.id], ['3', '1']);
    expect([for (final s in summary.recentlyAdded) s.id], ['3', '2']);
    final queue = summary.queueFor(summary.lastSong!);
    expect([for (final s in queue.songs) s.id], ['1', '2']);
    expect(queue.index, 1);
    expect(
      HomeSummary.from(const [], const HistoryState(), now).songs,
      isEmpty,
    );
  });

  test('playlists: create, add once, remove, restore, delete', () {
    final cubit = PlaylistsCubit();
    expect(cubit.create('  '), isNull);
    final id = cubit.create(' Road trip ')!;
    expect(cubit.addSong(id, 'a'), isTrue);
    expect(cubit.addSong(id, 'a'), isFalse);
    cubit.addSong(id, 'b');
    cubit.removeSong(id, 'a');

    final restored = PlaylistsCubit().state.playlists.single;
    expect(restored.name, 'Road trip');
    expect(restored.songIds, ['b']);
    cubit.delete(id);
    expect(cubit.state.playlists, isEmpty);
  });

  test('reduce effects starts on for low-memory phones, and is remembered', () {
    expect(SettingsCubit().state.reduceEffects, isFalse);
    HydratedBloc.storage = MemoryStorage();
    final weak = SettingsCubit(lowRamDevice: true);
    expect(weak.state.reduceEffects, isTrue);
    weak.setReduceEffects(false);
    expect(SettingsCubit(lowRamDevice: true).state.reduceEffects, isFalse);
  });

  for (final scale in const [1.0, 1.4]) {
    testWidgets('Home fits 360 dp at text scale $scale', (tester) async {
      tester.view.physicalSize = const Size(360, 700);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final repository = FakeMusicRepository()
        ..library = [
          song('1', folder: '/m/A', added: DateTime.now()),
          song('2', folder: '/m/B'),
        ];
      await tester.pumpWidget(
        MyApp(
          repository: repository,
          settings: SettingsCubit(),
          lyrics: fakeLyrics(),
          history: PlayHistory(MemoryBox()),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 500));

      expect(find.text('MelodySky'), findsOneWidget);
      expect(find.text('2 songs ready to play'), findsOneWidget);
      // Nothing played yet: no card to continue, no carousel of plays.
      expect(find.text('Continue listening'), findsNothing);
      expect(find.text('Recently played'), findsNothing);
      await tester.tap(find.text('Shuffle all'));
      expect(repository.calls, contains('shuffleAll'));

      // The last section ends above the navigation bar.
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      final lastRow = find.byType(ListTile).last;
      expect(
        tester.getBottomLeft(lastRow).dy,
        lessThan(tester.getTopLeft(find.byType(FloatingNavBar)).dy),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Home shows every section that has data', (tester) async {
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final records = PlayHistory(MemoryBox());
    HydratedBloc.storage = MemoryStorage()
      ..write('HistoryCubit', {
        'recent': ['1'],
        'plays': {'1': 3},
        'lastSong': '1',
        'lastPositionMs': 60000,
      });
    final repository = FakeMusicRepository()
      ..library = [
        song('1', folder: '/m/Bhajan', added: DateTime.now()),
        song('2', folder: '/m/Bhajan', added: DateTime.now()),
      ];
    await tester.pumpWidget(
      MyApp(
        repository: repository,
        settings: SettingsCubit(),
        lyrics: fakeLyrics(),
        history: records,
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    for (final title in [
      'Continue listening',
      'Recently played',
      'Made for you',
      'Bhajan mix',
      'Your folders',
      'Recently added',
    ]) {
      expect(find.text(title), findsWidgets, reason: title);
    }
    await tester.tap(find.byTooltip('More for Song 2'));
    await tester.pumpAndSettle();
    expect(find.text('Add to playlist'), findsOneWidget);
    expect(find.text('Sleep timer'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bhajan mix'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Play'));
    expect(repository.calls.join(), contains('play'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new playlist appears in the Library tab', (tester) async {
    await tester.pumpWidget(
      MyApp(
        repository: FakeMusicRepository(),
        settings: SettingsCubit(),
        lyrics: fakeLyrics(),
        history: PlayHistory(MemoryBox()),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    await tester.tap(find.byIcon(PhosphorIconsRegular.musicNotes));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New playlist'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Gym');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Gym'), findsOneWidget);
    await tester.tap(find.text('Gym'));
    await tester.pumpAndSettle();
    expect(find.text('Add songs from the player menu.'), findsOneWidget);
  });
}
