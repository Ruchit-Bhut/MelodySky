import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/features/practice/cubit/practice_cubit.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeMusicRepository repository;
  late MemoryBox box;
  late PracticeCubit cubit;

  setUp(() async {
    repository = FakeMusicRepository();
    box = MemoryBox();
    cubit = PracticeCubit(repository, box, normalSpeed: () => 1.25);
    repository.songs.add(testSong);
    await _settle();
    cubit.enter();
  });
  tearDown(() => cubit.close());

  test('the loop jumps back to A once, when the song passes B', () async {
    cubit.setA(const Duration(seconds: 10));
    cubit.setB(const Duration(seconds: 20));
    repository.positions.add(const Duration(seconds: 15));
    await _settle();
    expect(repository.calls, isNot(contains('seek 10')));
    repository.positions
      ..add(const Duration(seconds: 20))
      ..add(const Duration(seconds: 20, milliseconds: 200));
    await _settle();
    expect(repository.calls.where((c) => c == 'seek 10'), hasLength(1));
  });

  test('B needs a gap after A; flags keep one when dragged', () {
    cubit.setA(const Duration(seconds: 10));
    cubit.setB(const Duration(seconds: 10, milliseconds: 500));
    expect(cubit.state.b, isNull);
    cubit.setB(const Duration(seconds: 30));
    cubit.moveFlag(a: true, to: const Duration(seconds: 40));
    expect(cubit.state.a, const Duration(seconds: 29));
  });

  test('speed in 0.05 steps and key as a pitch factor', () async {
    await cubit.setSpeed(0.83);
    expect(cubit.state.speed, 0.85);
    await cubit.setSemitones(12);
    expect(cubit.state.semitones, 6);
    expect(repository.calls, contains('pitch 1.414'));
    repository.pitchWorks = false;
    await cubit.setSemitones(2);
    expect(cubit.state.pitchSupported, isFalse);
    expect(cubit.state.semitones, 0);
  });

  test('leaving restores the settings speed, or keeps it if asked', () async {
    await cubit.setSpeed(0.7);
    await cubit.exit();
    expect(repository.calls, containsAllInOrder(['speed 1.25', 'pitch 1.000']));
    expect(cubit.state.speed, 1);

    cubit.enter();
    cubit.setKeep(true);
    await cubit.setSpeed(0.7);
    repository.calls.clear();
    await cubit.exit();
    expect(repository.calls, isEmpty);
    expect(cubit.state.speed, 0.7);
    expect(cubit.state.active, isFalse);
  });

  test('loops are saved per song and come back', () async {
    cubit.setA(const Duration(seconds: 5));
    cubit.setB(const Duration(seconds: 15));
    cubit.saveLoop('Chorus');
    expect(cubit.state.loops.single.name, 'Chorus');
    final again = PracticeCubit(repository, box, normalSpeed: () => 1);
    addTearDown(again.close);
    repository.songs.add(testSong);
    await _settle();
    expect(again.state.loops.single.b, const Duration(seconds: 15));
    cubit.deleteLoop(cubit.state.loops.single);
    expect(cubit.state.loops, isEmpty);
  });
}
