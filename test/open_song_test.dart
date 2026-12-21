import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:melodysky/features/player/bloc/player_bloc.dart';
import 'package:melodysky/features/player/bloc/player_event.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';

import 'fake_music_repository.dart';
import 'memory_storage.dart';

void main() {
  test('a tapped song shows before the audio engine reports it', () async {
    HydratedBloc.storage = MemoryStorage();
    final player = PlayerBloc(FakeMusicRepository(), SettingsCubit())
      ..add(SongsPlayRequested(const [testSong], 0));
    await Future<void>.delayed(Duration.zero);
    expect(player.state.currentSong, testSong);
    await player.close();
  });
}
