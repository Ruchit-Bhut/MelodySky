import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/widgets/now_playing_button.dart';
import 'package:melodysky/core/widgets/rotating_artwork.dart';
import 'package:melodysky/features/player/bloc/player_bloc.dart';
import 'package:melodysky/features/player/bloc/player_event.dart';
import 'package:melodysky/features/player/cubit/player_launch_cubit.dart';

import 'fake_music_repository.dart';
import 'memory_storage.dart';

void main() {
  testWidgets('shuffles without a song; rotation keeps its angle on pause', (
    tester,
  ) async {
    HydratedBloc.storage = MemoryStorage();
    final repository = FakeMusicRepository();
    final bloc = PlayerBloc(repository, SettingsCubit())
      ..add(const PlayerStarted());
    addTearDown(bloc.close);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: bloc),
          BlocProvider(create: (_) => PlayerLaunchCubit()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Center(child: NowPlayingButton(onOpen: () {})),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(NowPlayingButton));
    await tester.pump();
    expect(repository.calls.last, 'shuffleAll');

    double turns() => RotatingArtwork.turns.value;

    repository.songs.add(testSong);
    repository.playing.add(true);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    final angle = turns();
    expect(angle, closeTo(0.25, 0.02));
    expect(find.byType(RotatingArtwork), findsOneWidget);

    repository.playing.add(false);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(turns(), closeTo(angle, 0.02));

    repository.playing.add(true);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(turns(), closeTo(angle + 0.25, 0.03));

    await tester.longPress(find.byType(NowPlayingButton));
    await tester.pump();
    expect(repository.calls.last, 'pause');
  });
}
