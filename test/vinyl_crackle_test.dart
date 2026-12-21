import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:melodysky/features/vinyl_crackle/cubit/vinyl_crackle_cubit.dart';
import 'package:melodysky/features/vinyl_crackle/data/crackle_engine.dart';

import 'fake_music_repository.dart';
import 'memory_storage.dart';

class _Engine implements CrackleEngine {
  _Engine({this.present = true});

  final bool present;
  final volumes = <double>[];

  @override
  Future<bool> load() async => present;

  @override
  Future<void> fadeTo(double volume) async => volumes.add(volume);

  @override
  Future<void> dispose() async {}
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  test('plays only while the music plays and the effect is on', () async {
    final repository = FakeMusicRepository();
    final engine = _Engine();
    final cubit = VinylCrackleCubit(repository, engine);
    await _settle();
    expect(cubit.state.available, isTrue);

    cubit.setEnabled(true);
    repository.playing.add(true);
    await _settle();
    expect(engine.volumes.last, closeTo(0.14, 1e-9)); // 40% of 0.35

    cubit.setIntensity(100);
    expect(engine.volumes.last, closeTo(0.35, 1e-9));

    repository.playing.add(false);
    await _settle();
    expect(engine.volumes.last, 0);

    repository.playing.add(true);
    cubit.setEnabled(false);
    await _settle();
    expect(engine.volumes.last, 0);
  });

  test(
    'without the sound file the feature is unavailable and silent',
    () async {
      final repository = FakeMusicRepository();
      final engine = _Engine(present: false);
      final cubit = VinylCrackleCubit(repository, engine);
      await _settle();
      cubit.setEnabled(true);
      repository.playing.add(true);
      await _settle();
      expect(cubit.state.available, isFalse);
      expect(engine.volumes.every((v) => v == 0), isTrue);
      cubit.preview();
      expect(engine.volumes.every((v) => v == 0), isTrue);
    },
  );

  test('the switch and the intensity are kept', () async {
    final cubit = VinylCrackleCubit(FakeMusicRepository(), _Engine());
    await _settle();
    cubit.setEnabled(true);
    cubit.setIntensity(70);
    final again = VinylCrackleCubit(FakeMusicRepository(), _Engine());
    expect(again.state.enabled, isTrue);
    expect(again.state.intensity, 70);
  });
}
