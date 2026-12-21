import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/player/bloc/player_bloc.dart';
import 'package:melodysky/features/player/bloc/player_state.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/features/sleep_timer/cubit/sleep_timer_cubit.dart';
import 'package:melodysky/features/sleep_timer/cubit/sleep_timer_state.dart';
import 'package:melodysky/features/sleep_timer/widgets/sleep_timer_sheet.dart';

import 'fake_music_repository.dart';
import 'memory_storage.dart';

/// A player whose state the test sets by hand, delivered at once.
class FakePlayerBloc extends Fake implements PlayerBloc {
  FakePlayerBloc(this.value);

  PlayerState value;
  final states = StreamController<PlayerState>.broadcast(sync: true);

  @override
  PlayerState get state => value;
  @override
  Stream<PlayerState> get stream => states.stream;
}

Duration s(int seconds) => Duration(seconds: seconds);

const nextSong = Song(
  id: '2',
  title: 'Next',
  artist: 'A',
  duration: Duration(minutes: 3),
);

PlayerState at(int position, {Song song = testSong}) => PlayerState(
  currentSong: song,
  isPlaying: true,
  position: s(position),
  duration: song.duration,
);

void main() {
  late FakeMusicRepository music;
  late SettingsCubit settings;
  late FakePlayerBloc player;
  late StreamController<void> shakes;

  setUp(() {
    HydratedBloc.storage = MemoryStorage();
    music = FakeMusicRepository();
    settings = SettingsCubit();
    player = FakePlayerBloc(at(0));
    shakes = StreamController<void>.broadcast(sync: true);
  });

  SleepTimerCubit build() =>
      SleepTimerCubit(music, player, settings, shakes: () => shakes.stream);

  void play(PlayerState state) {
    player.value = state;
    player.states.add(state);
  }

  blocTest<SleepTimerCubit, SleepTimerState>(
    'fades over the last 30 s, pauses, then puts the volume back',
    build: build,
    act: (cubit) => fakeAsync((time) {
      cubit.start(s(60));
      time.elapse(s(29));
      expect(music.volume, 0.8);
      expect(cubit.state, SleepTimerRunning(s(31)));
      time.elapse(s(16));
      expect(cubit.state, SleepTimerFading(s(15)));
      expect(music.volume, closeTo(0.4, 0.001));
      time.elapse(const Duration(milliseconds: 14500));
      expect(music.volume, lessThan(0.02));
      expect(music.calls, isNot(contains('pause')));
      time.elapse(s(1));
      expect(music.calls, ['pause']);
      expect(music.volume, 0.8);
      expect(music.sleepShown, isNull);
    }),
    verify: (cubit) => expect(cubit.state, const SleepTimerOff()),
  );

  blocTest<SleepTimerCubit, SleepTimerState>(
    'turning off during the fade restores the volume and never pauses',
    build: build,
    act: (cubit) => fakeAsync((time) {
      cubit.start(s(40));
      time.elapse(s(25));
      cubit.cancel();
      time.elapse(s(60));
      expect(music.volume, 0.8);
      expect(music.calls, isEmpty);
    }),
    verify: (cubit) => expect(cubit.state, const SleepTimerOff()),
  );

  blocTest<SleepTimerCubit, SleepTimerState>(
    '+5 min from the notification leaves the fade',
    build: build,
    act: (cubit) => fakeAsync((time) {
      cubit.start(s(40));
      time.elapse(s(20));
      music.extendTaps.add(null);
      time.flushMicrotasks();
      expect(cubit.state, SleepTimerRunning(s(320)));
      expect(music.volume, 0.8);
      cubit.cancel();
    }),
  );

  blocTest<SleepTimerCubit, SleepTimerState>(
    'shake extends only when the setting is on',
    build: build,
    act: (cubit) => fakeAsync((time) {
      cubit.start(s(60));
      expect(shakes.hasListener, isFalse);
      settings.setShakeToExtend(true);
      time.flushMicrotasks();
      cubit.start(s(60));
      shakes.add(null);
      expect(cubit.state, SleepTimerRunning(s(360)));
      cubit.cancel();
      time.flushMicrotasks();
      expect(shakes.hasListener, isFalse);
    }),
  );

  blocTest<SleepTimerCubit, SleepTimerState>(
    'end of song: a skip follows the new song, its end pauses',
    build: build,
    act: (cubit) => fakeAsync((time) {
      cubit.startEndOfSong();
      expect(cubit.state, SleepTimerRunning(s(240), endOfSong: true));
      play(at(100));
      time.elapse(s(1));
      // Skipped by hand: keep going until the new song ends.
      play(at(0, song: nextSong));
      time.elapse(s(1));
      expect(music.calls, isEmpty);
      play(at(160, song: nextSong));
      time.elapse(s(1));
      expect(cubit.state, SleepTimerFading(s(20), endOfSong: true));
      play(at(179, song: nextSong));
      play(at(0));
      time.flushMicrotasks();
      expect(music.calls, ['pause']);
    }),
    // Restored after the pause answers, outside the fake clock.
    verify: (cubit) {
      expect(music.volume, 0.8);
      expect(cubit.state, const SleepTimerOff());
    },
  );

  blocTest<SleepTimerCubit, SleepTimerState>(
    'end of song: stops just before the end, and on repeat-one wrap',
    build: build,
    act: (cubit) => fakeAsync((time) {
      play(at(230));
      cubit.startEndOfSong();
      play(at(240));
      time.elapse(s(1));
      expect(music.calls, ['pause']);

      play(at(239));
      cubit.startEndOfSong();
      play(at(0));
      time.flushMicrotasks();
      expect(music.calls, ['pause', 'pause']);
    }),
    verify: (cubit) => expect(cubit.state, const SleepTimerOff()),
  );

  blocTest<SleepTimerCubit, SleepTimerState>(
    'the default timer starts with playback and stays off once turned off',
    build: () {
      settings.setDefaultSleepTimer(const Duration(minutes: 15));
      player.value = const PlayerState();
      return build();
    },
    act: (cubit) => fakeAsync((time) {
      play(at(0));
      expect(cubit.state, const SleepTimerRunning(Duration(minutes: 15)));
      cubit.cancel();
      play(const PlayerState());
      play(at(0));
      expect(cubit.state, const SleepTimerOff());
    }),
  );

  test('a set time means its next occurrence', () {
    final now = DateTime(2026, 1, 1, 23, 30);
    expect(
      timeUntil(const TimeOfDay(hour: 23, minute: 45), now),
      const Duration(minutes: 15),
    );
    expect(
      timeUntil(const TimeOfDay(hour: 0, minute: 30), now),
      const Duration(hours: 1),
    );
  });
}
