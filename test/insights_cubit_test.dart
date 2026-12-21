import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:melodysky/features/insights/cubit/insights_cubit.dart';
import 'package:melodysky/features/insights/cubit/insights_state.dart';
import 'package:melodysky/features/library/cubit/library_cubit.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

Song song(
  String id, {
  String? title,
  int seconds = 180,
  String? rawTitle,
  bool artistMissing = false,
}) => Song(
  id: id,
  title: title ?? 'Song $id',
  artist: 'A',
  duration: Duration(seconds: seconds),
  rawTitle: rawTitle,
  artistMissing: artistMissing,
);

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  test('each period counts its own plays', () async {
    // A Wednesday.
    final now = DateTime(2026, 12, 16, 12);
    final history = PlayHistory(MemoryBox());
    for (final day in [
      DateTime(2026, 12, 15), // this week
      DateTime(2026, 12, 2), // this month
      DateTime(2026, 3, 1), // this year
      DateTime(2025, 6, 1), // long ago
    ]) {
      await history.save(
        PlayRecord(
          songId: 'x',
          title: 'My_Song',
          artist: 'Unknown artist',
          folderPath: '/m/Folk',
          startedAt: day,
          listened: const Duration(minutes: 1),
          skipped: false,
        ),
      );
    }
    final library = LibraryCubit(FakeMusicRepository(), SettingsCubit());
    final cubit = InsightsCubit(
      history,
      library,
      (_) async => null,
      clock: () => now,
    );

    expect(cubit.state.hasHistory, isTrue);
    expect(
      [
        for (final period in InsightsPeriod.values)
          (cubit..select(period)).state.stats.plays,
      ],
      [1, 2, 3, 4],
    );
    // Old records are shown with tidied names too.
    expect(cubit.state.stats.songs.single.name, 'My Song');
    expect(cubit.state.stats.songs.single.detail, 'Folk');
    expect(cubit.state.wrapped, isEmpty);
    await cubit.close();
    await library.close();
  });

  test('library health lists what needs tidying', () async {
    final repository = FakeMusicRepository()
      ..library = [
        song('1', title: 'Same', seconds: 180),
        song('2', title: 'same', seconds: 181),
        song('3', title: 'Same', seconds: 300),
        song('4', rawTitle: 'Song_4'),
        song('5', artistMissing: true),
      ];
    final library = LibraryCubit(repository, SettingsCubit());
    await library.load();
    final cubit = InsightsCubit(
      PlayHistory(MemoryBox()),
      library,
      (s) async => s.id == '1' ? Uint8List(1) : null,
    );

    final health = cubit.state.health;
    expect(health.duplicates, ['1', '2']);
    expect(health.messyNames, ['4']);
    expect(health.unknownArtist, ['5']);
    expect(health.unchecked, 5);
    await cubit.checkArtwork();
    expect(cubit.state.health.noArt, ['2', '3', '4', '5']);
    expect(cubit.state.health.unchecked, 0);
    await cubit.close();
    await library.close();
  });
}
