import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/core/models/play_queue.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/core/repositories/music_repository.dart';
import 'package:melodysky/features/player/bloc/player_bloc.dart';
import 'package:melodysky/features/player/bloc/player_event.dart';
import 'package:melodysky/features/player/bloc/player_state.dart';

import 'fake_music_repository.dart';
import 'memory_storage.dart';

void main() {
  test('progress is position over duration, kept between 0 and 1', () {
    double progress(int position, int duration) => PlayerState(
      position: Duration(seconds: position),
      duration: Duration(seconds: duration),
    ).progress;

    expect(progress(10, 0), 0);
    expect(progress(60, 240), 0.25);
    expect(progress(300, 240), 1);
  });

  late FakeMusicRepository repository;
  setUp(() {
    HydratedBloc.storage = MemoryStorage();
    repository = FakeMusicRepository();
  });

  blocTest<PlayerBloc, PlayerState>(
    'PlayPauseToggled plays, then pauses',
    build: () => PlayerBloc(repository, SettingsCubit()),
    act: (bloc) async {
      bloc
        ..add(const PlayerStarted())
        ..add(const SongChanged(testSong));
      await pumpEventQueue();
      bloc.add(const PlayPauseToggled());
      await pumpEventQueue();
      bloc.add(const PlayPauseToggled());
    },
    skip: 1,
    expect: () => [
      isA<PlayerState>().having((s) => s.isPlaying, 'isPlaying', true),
      isA<PlayerState>().having((s) => s.isPlaying, 'isPlaying', false),
    ],
    verify: (_) => expect(
      repository.calls.where((c) => c == 'play' || c == 'pause'),
      ['play', 'pause'],
    ),
  );

  blocTest<PlayerBloc, PlayerState>(
    'ShuffleAllRequested reports why music cannot start, every time',
    build: () => PlayerBloc(
      repository..shuffleError = const MusicUnavailableException('No songs'),
      SettingsCubit(),
    ),
    act: (bloc) async {
      bloc.add(const ShuffleAllRequested());
      await pumpEventQueue();
      bloc.add(const ShuffleAllRequested());
    },
    expect: () => const [
      PlayerState(errorMessage: 'No songs'),
      PlayerState(),
      PlayerState(errorMessage: 'No songs'),
    ],
  );

  blocTest<PlayerBloc, PlayerState>(
    'PlayPauseToggled does nothing without a song',
    build: () => PlayerBloc(repository, SettingsCubit()),
    act: (bloc) => bloc.add(const PlayPauseToggled()),
    expect: () => <PlayerState>[],
    verify: (_) => expect(repository.calls, isNot(contains('play'))),
  );

  blocTest<PlayerBloc, PlayerState>(
    'seek shows the new position at once; skips reach the player',
    build: () => PlayerBloc(repository, SettingsCubit()),
    act: (bloc) => bloc
      ..add(const SeekRequested(Duration(seconds: 90)))
      ..add(const NextRequested())
      ..add(const PreviousRequested()),
    expect: () => const [PlayerState(position: Duration(seconds: 90))],
    verify: (_) => expect(repository.calls, ['seek 90', 'next', 'previous']),
  );

  final songs = [
    for (var i = 0; i < 4; i++)
      Song(
        id: '$i',
        title: 'Song $i',
        artist: 'Artist',
        duration: const Duration(minutes: 3),
      ),
  ];
  // Playing the second of four songs, so two are up next.
  final queued = PlayerState(queue: songs, currentIndex: 1);
  List<String> ids(PlayerState state) => [for (final s in state.queue) s.id];

  blocTest<PlayerBloc, PlayerState>(
    'ShuffleToggled and RepeatModeCycled ask for the next mode',
    build: () => PlayerBloc(repository, SettingsCubit()),
    seed: () =>
        const PlayerState(shuffleEnabled: true, repeatMode: RepeatMode.one),
    act: (bloc) => bloc
      ..add(const ShuffleToggled())
      ..add(const RepeatModeCycled()),
    verify: (_) => expect(repository.calls, ['shuffle false', 'repeat off']),
  );

  blocTest<PlayerBloc, PlayerState>(
    'QueueItemTapped jumps to that song; a bad index is ignored',
    build: () => PlayerBloc(repository, SettingsCubit()),
    seed: () => queued,
    act: (bloc) => bloc
      ..add(const QueueItemTapped(1))
      ..add(const QueueItemTapped(5)),
    expect: () => <PlayerState>[],
    verify: (_) => expect(repository.calls, ['jump 3']),
  );

  blocTest<PlayerBloc, PlayerState>(
    'QueueReordered moves within up next',
    build: () => PlayerBloc(repository, SettingsCubit()),
    seed: () => queued,
    act: (bloc) => bloc.add(const QueueReordered(1, 0)),
    expect: () => [
      isA<PlayerState>().having(ids, 'queue', ['0', '1', '3', '2']),
    ],
    verify: (_) => expect(repository.calls, ['move 3 2']),
  );

  blocTest<PlayerBloc, PlayerState>(
    'QueueItemRemoved takes it out and QueueItemRestored puts it back',
    build: () => PlayerBloc(repository, SettingsCubit()),
    seed: () => queued,
    act: (bloc) => bloc
      ..add(const QueueItemRemoved(0))
      ..add(QueueItemRestored(0, songs[2])),
    expect: () => [
      isA<PlayerState>().having(ids, 'queue', ['0', '1', '3']),
      isA<PlayerState>().having(ids, 'queue', ['0', '1', '2', '3']),
    ],
    verify: (_) => expect(repository.calls, ['remove 2', 'insert 2 2']),
  );

  blocTest<PlayerBloc, PlayerState>(
    'QueueCleared keeps what already played and what is playing',
    build: () => PlayerBloc(repository, SettingsCubit()),
    seed: () => queued,
    act: (bloc) => bloc.add(const QueueCleared()),
    expect: () => [
      isA<PlayerState>()
          .having(ids, 'queue', ['0', '1'])
          .having((s) => s.upNext, 'upNext', isEmpty),
    ],
    verify: (_) => expect(repository.calls, ['clear']),
  );

  test('turning shuffle off continues the original order', () {
    final upcoming = [songs[0], songs[3], songs[1]];
    expect(
      [for (final s in restoreOrder(upcoming, songs, songs[2])) s.id],
      ['3', '0', '1'],
    );
  });

  testWidgets('saved settings are applied, then changes', (tester) async {
    final settings = SettingsCubit()..setPlaybackSpeed(1.5);
    final bloc = PlayerBloc(repository, settings)..add(const PlayerStarted());
    addTearDown(bloc.close);
    await tester.pump();
    expect(repository.calls, ['gapless true', 'speed 1.5']);

    settings.setGapless(false);
    await tester.pump();
    expect(repository.calls.last, 'gapless false');
  });
}
