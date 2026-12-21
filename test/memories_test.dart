import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:melodysky/features/memories/cubit/memories_cubit.dart';
import 'package:melodysky/features/memories/data/memory_store.dart';
import 'package:melodysky/features/memories/models/memory.dart';
import 'package:melodysky/features/on_this_day/models/on_this_day.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';

PlayRecord play(DateTime at, {bool skipped = false}) => PlayRecord(
  songId: testSong.id,
  title: 't',
  artist: 'a',
  startedAt: at,
  listened: const Duration(minutes: 3),
  skipped: skipped,
);

void main() {
  final songs = {testSong.id: testSong};
  final now = DateTime(2026, 12, 17, 9);

  test('a year ago wins over older years; skipped plays do not count', () {
    final result = onThisDay(
      records: [
        play(DateTime(2025, 12, 17, 20)),
        play(DateTime(2024, 12, 17, 20)),
        play(DateTime(2025, 12, 16, 20)),
      ],
      songs: songs,
      memories: const [],
      now: now,
    );
    expect(result.label, 'A year ago');
    expect(result.songs, [testSong]);
    expect(
      onThisDay(
        records: [play(DateTime(2025, 12, 17), skipped: true)],
        songs: songs,
        memories: const [],
        now: now,
      ).isEmpty,
      isTrue,
    );
  });

  test('older years when last year is empty, else six months ago', () {
    expect(
      onThisDay(
        records: [play(DateTime(2023, 12, 17, 8))],
        songs: songs,
        memories: const [],
        now: now,
      ).label,
      '3 years ago',
    );
    expect(
      onThisDay(
        records: [play(DateTime(2026, 6, 17, 8))],
        songs: songs,
        memories: const [],
        now: now,
      ).label,
      '6 months ago',
    );
  });

  test('a memory dated today, in any year, is shown', () {
    final memory = Memory(
      id: '1',
      songId: '1',
      songTitle: 't',
      songArtist: 'a',
      note: 'n',
      createdAt: now,
      date: DateTime(2020, 12, 17),
    );
    expect(
      onThisDay(
        records: [],
        songs: songs,
        memories: [memory],
        now: now,
      ).memories,
      [memory],
    );
  });

  test('a memory is kept with its photo copied into the app folder', () async {
    final temp = Directory.systemTemp.createTempSync();
    addTearDown(() => temp.deleteSync(recursive: true));
    final gallery = File('${temp.path}/IMG_1.jpg')..writeAsBytesSync([1, 2, 3]);
    final store = MemoryStore(
      box: MemoryBox(),
      photos: Directory('${temp.path}/photos'),
    );
    final cubit = MemoriesCubit(store);
    final memory = await cubit.add(
      testSong,
      note: ' Summer drive ',
      place: 'Goa',
      photo: gallery,
    );
    expect(memory!.note, 'Summer drive');
    expect(cubit.state.forSong(testSong.id), hasLength(1));
    gallery.deleteSync(); // gone from the gallery
    expect(cubit.photoOf(memory)!.existsSync(), isTrue);

    expect(await cubit.add(testSong, note: '   '), isNull);
    final long = await cubit.add(testSong, note: 'x' * 600);
    expect(long!.note.length, 500);

    await cubit.delete(memory);
    expect(cubit.photoOf(memory)!.existsSync(), isFalse);
    expect(cubit.state.memories, hasLength(1));
  });
}
