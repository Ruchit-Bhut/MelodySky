import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/features/spatial_sound/cubit/spatial_sound_cubit.dart';
import 'package:melodysky/features/spatial_sound/data/spatial_sound_platform.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

class _FakePlatform implements SpatialSoundPlatform {
  _FakePlatform({this.supported = true});

  final bool supported;
  final calls = <String>[];

  @override
  bool get hasSoundSettings => true;

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<bool> setSession(int? session) async {
    calls.add('session $session');
    return true;
  }

  @override
  Future<void> setSpatialEnabled(bool enabled) async =>
      calls.add('enabled $enabled');

  @override
  Future<void> setSpatialStrength(int strength) async =>
      calls.add('strength $strength');

  @override
  Future<void> setReverbPreset(ReverbPreset preset) async =>
      calls.add('reverb ${preset.name}');

  @override
  Future<void> openSoundSettings() async => calls.add('open');

  @override
  Stream<bool> get earphones => Stream.value(false);
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  test('settings reach the phone, follow the session and are kept', () async {
    final repository = FakeMusicRepository();
    final platform = _FakePlatform();
    final cubit = SpatialSoundCubit(repository, platform);
    await _settle();
    expect(platform.calls, ['strength 600', 'reverb none', 'enabled false']);

    await cubit.setEnabled(true);
    await cubit.setStrength(150);
    await cubit.setReverbPreset(ReverbPreset.plate);
    repository.sessions
      ..add(7)
      ..add(7)
      ..add(null);
    await _settle();
    expect(platform.calls.skip(3), [
      'enabled true',
      'strength 1000',
      'reverb plate',
      'session 7',
      'session null',
    ]);
    await cubit.close();

    final restarted = _FakePlatform();
    final next = SpatialSoundCubit(repository, restarted);
    await _settle();
    expect(restarted.calls, ['strength 1000', 'reverb plate', 'enabled true']);
    expect(next.state.isOn, isTrue);
  });

  Future<_FakePlatform> settings(
    WidgetTester tester, {
    required bool supported,
  }) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final platform = _FakePlatform(supported: supported);
    await tester.pumpWidget(
      MyApp(
        repository: FakeMusicRepository(),
        settings: SettingsCubit(),
        lyrics: fakeLyrics(),
        history: PlayHistory(MemoryBox()),
        spatial: platform,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(PhosphorIconsRegular.gear).last);
    await tester.pumpAndSettle();
    // Two more settings above it push it down the page.
    await tester.ensureVisible(find.text('Sound effects'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sound effects'));
    await tester.pumpAndSettle();
    return platform;
  }

  testWidgets('switching on shows intensity and room', (tester) async {
    final platform = await settings(tester, supported: true);
    expect(find.text('Intensity'), findsNothing);
    await tester.tap(find.text('Spatial sound'));
    await tester.pumpAndSettle();
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('Room'), findsOneWidget);
    expect(find.text('Connect earphones for the best effect'), findsOneWidget);
    expect(platform.calls, contains('enabled true'));
  });

  testWidgets('an unsupported phone says so and offers its settings', (
    tester,
  ) async {
    final platform = await settings(tester, supported: false);
    expect(find.text('Not supported on this device'), findsOneWidget);
    await tester.tap(find.text('Spatial sound'));
    await tester.tap(find.text('Open phone sound settings'));
    await tester.pumpAndSettle();
    expect(find.text('Intensity'), findsNothing);
    expect(platform.calls, ['open']);
  });
}
