import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/core/repositories/device_library.dart';
import 'package:melodysky/features/library/cubit/library_cubit.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';

import 'fake_music_repository.dart';
import 'memory_storage.dart';

DeviceSong _song(String id, int seconds, String folder) => (
  song: Song(
    id: id,
    title: id,
    artist: '',
    duration: Duration(seconds: seconds),
    folder: folder,
  ),
  uri: Uri.parse('content://$id'),
);

void main() {
  test('short clips and hidden folders are dropped', () {
    final kept = filterSongs(
      [
        _song('long', 200, '/music'),
        _song('clip', 5, '/music'),
        _song('unknown', 0, '/music'),
        _song('voice', 200, '/voice'),
      ],
      (
        minDuration: const Duration(seconds: 30),
        excludedFolders: ['/voice'],
        hiddenSongs: <String>[],
      ),
    );
    expect(kept.map((e) => e.song.id), ['long', 'unknown']);
  });

  test('a loaded library rescans only when its filter changes', () async {
    HydratedBloc.storage = MemoryStorage();
    final repository = FakeMusicRepository();
    final settings = SettingsCubit();
    final library = LibraryCubit(repository, settings);
    addTearDown(library.close);

    await library.load();
    settings.toggleAmoled();
    await pumpEventQueue();
    expect(repository.calls, ['librarySongs']);

    settings.addExcludedFolder('/voice');
    await pumpEventQueue();
    expect(repository.calls, ['librarySongs', 'librarySongs']);
  });
}
