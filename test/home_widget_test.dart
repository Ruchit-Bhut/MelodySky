import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/features/home_widget/cubit/home_widget_cubit.dart';
import 'package:melodysky/features/home_widget/data/widget_platform.dart';
import 'package:melodysky/features/home_widget/data/widget_sync.dart';
import 'package:melodysky/features/player/bloc/player_bloc.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';

import 'fake_music_repository.dart';
import 'memory_storage.dart';

class FakeWidgets extends WidgetPlatform {
  final tapped = <Uri?>[];
  final shown = <String>[];
  var labels = 0;

  @override
  Stream<Uri?> get taps => Stream.fromIterable(tapped);

  @override
  Future<String> renderLabel(Widget label) async => 'label_${++labels}';

  @override
  Future<void> show({
    required bool playing,
    required String? title,
    required String? artist,
    required String? label,
    required List<String> next,
  }) async => shown.add('$title $playing $label');
}

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  // Longer than the sync waits before sending.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 400));

  test('follows the service; a new label only for a new song', () async {
    final repository = FakeMusicRepository();
    final platform = FakeWidgets();
    final sync = WidgetSync(repository, platform)..start();

    // At the start it only parks: no title to overwrite the last song with.
    await settle();
    expect(platform.shown, ['null false null']);

    repository.songs.add(testSong);
    repository.playing.add(true);
    await settle();
    expect(platform.shown.last, 'Test song true label_1');

    repository.positions.add(const Duration(seconds: 40));
    repository.playing.add(true);
    await settle();
    expect(platform.shown, hasLength(2));

    repository.playing.add(false);
    await settle();
    expect(platform.shown.last, 'Test song false label_1');
    expect(platform.labels, 1);

    await sync.close();
  });

  test('a tap on the empty widget shuffles; the record opens it', () async {
    final repository = FakeMusicRepository();
    final player = PlayerBloc(repository, SettingsCubit());
    final cubit = HomeWidgetCubit(
      FakeWidgets()
        ..tapped.addAll([
          Uri.parse('melodysky://shuffle'),
          Uri.parse('melodysky://player'),
        ]),
      player,
    );
    await settle();
    expect(repository.calls, contains('shuffleAll'));
    expect(cubit.state, 1);
    await cubit.close();
    await player.close();
  });
}
