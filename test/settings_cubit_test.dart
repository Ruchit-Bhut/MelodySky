import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/features/settings/cubit/settings_state.dart';

import 'memory_storage.dart';

void main() {
  late MemoryStorage storage;
  setUp(() => HydratedBloc.storage = storage = MemoryStorage());

  blocTest<SettingsCubit, SettingsState>(
    'theme mode changes',
    build: SettingsCubit.new,
    act: (cubit) => cubit
      ..setThemeMode(AppThemeMode.dark)
      ..setThemeMode(AppThemeMode.light),
    expect: () => const [
      SettingsState(themeMode: AppThemeMode.dark),
      SettingsState(themeMode: AppThemeMode.light),
    ],
  );

  blocTest<SettingsCubit, SettingsState>(
    'AMOLED toggles on and off',
    build: SettingsCubit.new,
    act: (cubit) => cubit
      ..toggleAmoled()
      ..toggleAmoled(),
    expect: () => const [SettingsState(amoledBlack: true), SettingsState()],
  );

  blocTest<SettingsCubit, SettingsState>(
    'hidden folders are added once and removed',
    build: SettingsCubit.new,
    act: (cubit) => cubit
      ..addExcludedFolder('/a')
      ..addExcludedFolder('/a')
      ..removeExcludedFolder('/a'),
    expect: () => const [
      SettingsState(excludedFolders: ['/a']),
      SettingsState(),
    ],
  );

  test('every setting survives a restart', () async {
    final first = SettingsCubit()
      ..setThemeMode(AppThemeMode.dark)
      ..toggleAmoled()
      ..setMinSongDuration(const Duration(seconds: 60))
      ..addExcludedFolder('/a')
      ..setGapless(false)
      ..setDefaultSleepTimer(const Duration(minutes: 45))
      ..setPlaybackSpeed(1.25);
    await pumpEventQueue();
    await first.close();

    expect(storage.values, isNotEmpty);
    expect(SettingsCubit().state, first.state);
  });

  test('a sleep timer can be turned off again', () {
    final cubit = SettingsCubit()
      ..setDefaultSleepTimer(const Duration(minutes: 15))
      ..setDefaultSleepTimer(null);
    expect(cubit.state.defaultSleepTimer, isNull);
  });

  test('unreadable saved values fall back to the defaults', () {
    final state = SettingsState.fromJson({
      'themeMode': 'purple',
      'minSongSeconds': 'x',
      'excludedFolders': 3,
      'playbackSpeed': null,
    });
    expect(state, const SettingsState());
  });
}
