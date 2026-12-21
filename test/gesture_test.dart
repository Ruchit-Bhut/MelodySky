import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:melodysky/features/gestures/cubit/gesture_cubit.dart';

import 'fake_music_repository.dart';
import 'memory_storage.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  late FakeMusicRepository repository;
  late StreamController<double> z;
  late StreamController<void> shakes;
  late GestureCubit cubit;

  setUp(() {
    repository = FakeMusicRepository();
    z = StreamController<double>.broadcast();
    shakes = StreamController<void>.broadcast();
    cubit = GestureCubit(
      repository,
      faceUp: () => z.stream,
      shakes: () => shakes.stream,
      haptic: () {},
    );
  });
  tearDown(() => cubit.close());

  test('sensors are listened to only while playing and enabled', () async {
    cubit.setFlipToPause(true);
    cubit.setShakeToShuffle(true);
    expect(z.hasListener || shakes.hasListener, isFalse);
    repository.playing.add(true);
    await _settle();
    expect(z.hasListener, isTrue);
    expect(shakes.hasListener, isTrue);
    repository.playing.add(false);
    await _settle();
    expect(z.hasListener || shakes.hasListener, isFalse);
  });

  test('a shake picks another song, once in three seconds', () async {
    final songs = List.filled(5, testSong);
    repository.queues.add((songs: songs, index: 2));
    cubit.setShakeToShuffle(true);
    repository.playing.add(true);
    await _settle();
    shakes.add(null);
    shakes.add(null);
    await _settle();
    final jumps = repository.calls.where((c) => c.startsWith('jump')).toList();
    expect(jumps, hasLength(1));
    expect(jumps.single, isNot('jump 2'));
  });

  test('face down for 800 ms pauses; face up resumes only if asked', () async {
    cubit.setFlipToPause(true);
    repository.playing.add(true);
    await _settle();
    // A turn that ends sooner than 800 ms does nothing.
    z.add(-9);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    z.add(9);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(repository.calls, isNot(contains('pause')));

    z.add(-9);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(repository.calls, contains('pause'));
    expect(repository.volume, 0.8); // restored after the fade

    z.add(9);
    await _settle();
    expect(repository.calls, isNot(contains('play')));

    cubit.setFlipBackToResume(true);
    z.add(-9);
    z.add(9);
    await _settle();
    expect(repository.calls.where((c) => c == 'play'), hasLength(1));
  });
}
