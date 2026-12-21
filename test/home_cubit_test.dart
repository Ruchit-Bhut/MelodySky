import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/history/cubit/history_cubit.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:melodysky/features/home/cubit/home_cubit.dart';
import 'package:melodysky/features/home/cubit/home_state.dart';
import 'package:melodysky/features/home/models/mixes.dart';
import 'package:melodysky/features/library/cubit/library_cubit.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

final now = DateTime(2026, 12, 16, 12);

Song song(String id, {String folder = '/m/A', int addedDaysAgo = 100}) => Song(
  id: id,
  title: 'Song $id',
  artist: 'A',
  duration: const Duration(minutes: 3),
  folder: folder,
  dateAdded: now.subtract(Duration(days: addedDaysAgo)),
);

PlayRecord play(String id, {int daysAgo = 1, int hour = 12, bool? skipped}) =>
    PlayRecord(
      songId: id,
      title: 'Song $id',
      artist: 'A',
      startedAt: DateTime(now.year, now.month, now.day - daysAgo, hour),
      listened: const Duration(minutes: 3),
      skipped: skipped ?? false,
    );

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  group('mixes', () {
    final songs = [
      for (var i = 0; i < 60; i++) song('a$i', folder: '/m/Bhajan'),
      song('b', folder: '/m/Rock'),
      song('c', folder: '/m/Pop'),
      song('new', folder: '/m/Pop', addedDaysAgo: 2),
    ];
    Map<String, Mix> mixes(
      Map<String, int> plays, [
      List<PlayRecord> records = const [],
    ]) => {
      for (final mix in buildMixes(songs, plays, records, now)) mix.id: mix,
    };

    test('the two most played folders, 50 songs each at most', () {
      // The 10 played songs must survive the cut to 50.
      final plays = {for (var i = 50; i < 60; i++) 'a$i': 2, 'b': 5};
      final made = mixes(plays);
      expect(made.keys.take(2), ['folder:/m/Bhajan', 'folder:/m/Rock']);
      final bhajan = made['folder:/m/Bhajan']!;
      expect(bhajan.name, 'Bhajan mix');
      expect(bhajan.songIds, hasLength(50));
      expect(
        bhajan.songIds,
        containsAll([for (var i = 50; i < 60; i++) 'a$i']),
      );
      expect(made.containsKey('folder:/m/Pop'), isFalse);
      expect(mixes(plays)['folder:/m/Bhajan'], bhajan, reason: 'same day');
    });

    test('forgotten: 3 plays or more, none in 30 days', () {
      final made = mixes({}, [
        for (var i = 0; i < 3; i++) play('b', daysAgo: 40),
        for (var i = 0; i < 3; i++) play('c', daysAgo: 40),
        play('c', daysAgo: 2),
        play('a0', daysAgo: 40),
        play('a0', daysAgo: 40),
        play('a0', daysAgo: 40, skipped: true),
      ]);
      expect(made['forgotten']!.songIds, ['b']);
    });

    test('late night needs 20 plays, and mostly night ones', () {
      List<PlayRecord> records(int total) => [
        play('b', hour: 23),
        play('b', hour: 1),
        play('c', hour: 23),
        play('c'),
        for (var i = 4; i < total; i++) play('a0'),
      ];
      expect(mixes({}, records(19)).containsKey('night'), isFalse);
      expect(mixes({}, records(20))['night']!.songIds, ['b']);
    });

    test('fresh: added in 14 days and never played', () {
      expect(mixes({})['fresh']!.songIds, ['new']);
      expect(mixes({'new': 1}).containsKey('fresh'), isFalse);
      expect(mixes({}, [play('new')]).containsKey('fresh'), isFalse);
    });

    test('never more than four', () {
      final made = mixes(
        {'a0': 1, 'b': 1},
        [
          for (var i = 0; i < 3; i++) play('c', daysAgo: 40),
          for (var i = 0; i < 20; i++) play('a1', hour: 23),
        ],
      );
      expect(made, hasLength(4));
      expect(made.containsKey('fresh'), isFalse);
    });
  });

  test('mixes hold for the day, even across a restart', () async {
    var today = now;
    final repository = FakeMusicRepository()
      ..library = [song('b', addedDaysAgo: 2)];
    final library = LibraryCubit(repository, SettingsCubit());
    final history = HistoryCubit(repository);
    final records = PlayHistory(MemoryBox());
    HomeCubit home() =>
        HomeCubit(library, history, records, clock: () => today);
    List<String> ids(HomeCubit cubit) => [
      for (final item in (cubit.state as HomeLoaded).mixes)
        for (final s in item.songs) '${item.mix.id} ${s.id}',
    ];

    final first = home();
    expect(first.state, isA<HomeLoading>());
    await library.load();
    await pumpEventQueue();
    expect(ids(first), ['fresh b']);

    // A second new song arrives the same day.
    repository.library = [...repository.library, song('c', addedDaysAgo: 1)];
    await library.load();
    await pumpEventQueue();
    final second = home();
    await pumpEventQueue();
    expect(ids(second), ['fresh b']);

    today = now.add(const Duration(days: 1));
    await second.refresh();
    expect(ids(second), ['fresh b', 'fresh c']);
    await first.close();
    await second.close();
    await history.close();
    await library.close();
  });
}
