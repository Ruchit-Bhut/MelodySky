import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/theme/app_theme.dart';
import 'package:melodysky/features/equalizer/cubit/equalizer_cubit.dart';
import 'package:melodysky/features/equalizer/cubit/equalizer_state.dart';
import 'package:melodysky/features/equalizer/models/presets.dart';
import 'package:melodysky/features/equalizer/view/equalizer_page.dart';
import 'package:melodysky/features/spatial_sound/cubit/spatial_sound_cubit.dart';
import 'package:melodysky/features/spatial_sound/data/spatial_sound_platform.dart';
import 'package:melodysky/features/vinyl_crackle/cubit/vinyl_crackle_cubit.dart';
import 'package:melodysky/features/vinyl_crackle/data/crackle_engine.dart';

import 'fake_music_repository.dart';
import 'memory_storage.dart';

const fiveBands = (
  min: -15.0,
  max: 15.0,
  frequencies: [60.0, 230.0, 910.0, 3600.0, 14000.0],
);

FakeMusicRepository android() => FakeMusicRepository()
  ..hasEqualizer = true
  ..bands = fiveBands;

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  test('curves fit any bands and labels read well', () {
    final bass = presetCurves['Bass boost']!;
    expect(gainAt(bass, 30), 6);
    expect(gainAt(bass, 60), 6);
    expect(gainAt(bass, 117.5), closeTo(5, 0.05));
    expect(gainAt(bass, 20000), 0);
    expect([60, 910, 3600, 14000].map((f) => frequencyLabel(f.toDouble())), [
      '60 Hz',
      '910 Hz',
      '3.6 kHz',
      '14 kHz',
    ]);
  });

  test('broken or foreign saved values are made safe', () {
    final state = EqualizerState.fromJson({
      'presetName': 'Nope',
      'customGains': ['x'],
      'loudnessGain': 99,
    });
    expect(state.presetName, 'Flat');
    expect(state.customGains, isEmpty);
    expect(state.loudnessGain, 8);
    // Three gains saved, five bands here: flat, not a crash.
    expect(
      const EqualizerState(
        presetName: customPreset,
        customGains: [1, 2, 3],
        bands: fiveBands,
      ).gains,
      [0, 0, 0, 0, 0],
    );
  });

  late FakeMusicRepository music;

  blocTest<EqualizerCubit, EqualizerState>(
    'a preset applies live; touching a slider makes it Custom',
    build: () => EqualizerCubit(music = android()),
    act: (cubit) async {
      await pumpEventQueue();
      await cubit.setEnabled(true);
      await cubit.selectPreset('Bass boost');
      expect(music.gains, [6, 4, 0, 0, 0]);
      await cubit.setBandGain(2, 40);
      expect(music.gains, [6, 4, 15, 0, 0]);
      await cubit.selectPreset('Flat');
      await cubit.selectPreset(customPreset);
      expect(music.gains, [6, 4, 15, 0, 0]);
      await cubit.setLoudness(12);
    },
    verify: (cubit) {
      expect(cubit.state.presetName, customPreset);
      expect(music.loudness, 8);
    },
  );

  blocTest<EqualizerCubit, EqualizerState>(
    'saved settings come back and are applied on start',
    build: () {
      final first = EqualizerCubit(android())
        ..emit(
          const EqualizerState(
            enabled: true,
            presetName: 'Rock',
            loudnessGain: 3,
          ),
        );
      addTearDown(first.close);
      return EqualizerCubit(music = android());
    },
    act: (_) => pumpEventQueue(),
    verify: (cubit) {
      expect(music.gains, [5, 3, -1, 3, 4]);
      expect(music.loudness, 3);
      expect(music.calls, ['eq true']);
    },
  );

  for (final (size, dark) in [
    (const Size(360, 640), false),
    (const Size(412, 915), true),
  ]) {
    testWidgets('page on $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final cubit = EqualizerCubit(android());
      addTearDown(cubit.close);
      final spatial = SpatialSoundCubit(
        FakeMusicRepository(),
        const SpatialSoundPlatform(),
      );
      addTearDown(spatial.close);
      // The sound file is there, so the crackle controls are on the page too.
      final crackle = VinylCrackleCubit(FakeMusicRepository(), _Crackle());
      addTearDown(crackle.close);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: cubit),
            BlocProvider.value(value: spatial),
            BlocProvider.value(value: crackle),
          ],
          child: MaterialApp(
            theme: dark ? AppTheme.dark(amoled: false) : AppTheme.light,
            home: const EqualizerPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      cubit
        ..setEnabled(true)
        ..selectPreset('Rock');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(Slider).first, const Offset(0, 80));
      await tester.pump();
      expect(cubit.state.presetName, customPreset);
    });
  }
}

class _Crackle implements CrackleEngine {
  @override
  Future<bool> load() async => true;

  @override
  Future<void> fadeTo(double volume) async {}

  @override
  Future<void> dispose() async {}
}
