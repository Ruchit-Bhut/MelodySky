import 'package:melodysky/features/history/data/play_history.dart';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/favorites/cubit/favorites_cubit.dart';
import 'package:melodysky/features/player/cubit/seek_drag_cubit.dart';
import 'package:melodysky/features/player/widgets/seek_bar.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  blocTest<FavoritesCubit, FavoritesState>(
    'toggle adds, then removes, and is saved',
    build: FavoritesCubit.new,
    act: (cubit) => cubit
      ..toggle(testSong)
      ..toggle(testSong)
      ..toggle(testSong),
    expect: () => const [
      FavoritesState({'1'}),
      FavoritesState(),
      FavoritesState({'1'}),
    ],
    verify: (_) => expect(FavoritesCubit().isFavorite('1'), isTrue),
  );

  blocTest<SeekDragCubit, SeekDragState>(
    'a drag keeps its target; updates without a drag are ignored',
    build: SeekDragCubit.new,
    act: (cubit) {
      cubit
        ..update(const Duration(seconds: 9))
        ..start(const Duration(seconds: 10))
        ..update(const Duration(seconds: 20));
      expect(cubit.end(), const Duration(seconds: 20));
      expect(cubit.end(), isNull);
    },
    expect: () => const [
      SeekDragState(isDragging: true, dragPosition: Duration(seconds: 10)),
      SeekDragState(isDragging: true, dragPosition: Duration(seconds: 20)),
      SeekDragState(dragPosition: Duration(seconds: 20)),
    ],
  );

  for (final size in const [Size(360, 640), Size(412, 915)]) {
    testWidgets('the player fits $size; seek, favorite, queue and sheet', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = FakeMusicRepository();
      final settings = SettingsCubit();
      await tester.pumpWidget(
        MyApp(
          repository: repository,
          settings: settings,
          lyrics: fakeLyrics(),
          history: PlayHistory(MemoryBox()),
        ),
      );
      const next = Song(
        id: '2',
        title: 'Second song',
        artist: 'Other artist',
        duration: Duration(minutes: 3),
        folder: '/music/Album',
      );
      const current = Song(
        id: '1',
        title: 'A very long song title that cannot fit on two lines of a phone',
        artist: 'Test artist',
        duration: Duration(minutes: 4),
        folder: '/music/Album',
      );
      repository.songs.add(current);
      repository.queues.add((songs: [current, next], index: 0));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Open now playing'));
      // The long title scrolls forever, so the tree never settles.
      Future<void> settle() async {
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await settle();
      expect(tester.takeException(), isNull);
      expect(find.text('Next songs'), findsOneWidget);
      expect(find.text('Album'), findsOneWidget);

      await tester.tap(find.byTooltip('Add to favorites'));
      await settle();
      expect(find.byTooltip('Remove from favorites'), findsOneWidget);

      // A quarter of the way along the bar.
      final bar = tester.getRect(find.byKey(SeekBar.trackKey));
      final drag = await tester.startGesture(
        bar.centerLeft + const Offset(5, 0),
      );
      await drag.moveBy(const Offset(40, 0));
      await drag.moveTo(Offset(bar.left + bar.width / 4, bar.center.dy));
      await tester.pump();
      expect(find.text('1:00'), findsOneWidget);
      expect(repository.calls, isNot(contains('seek 60')));
      await drag.up();
      await settle();
      expect(repository.calls, contains('seek 60'));

      await tester.tap(find.byTooltip('More options'));
      await settle();
      expect(find.text('Hide this folder'), findsOneWidget);
      expect(tester.takeException(), isNull);
      // On a short phone the sheet fills the screen, so Back closes it.
      await tester.binding.handlePopRoute();
      await settle();

      await tester.drag(find.text('Next songs'), const Offset(0, -400));
      await settle();
      await tester.tap(find.text('Second song'));
      await settle();
      // Picking a song scrolls back up to the disc.
      await tester.drag(find.text('Next songs'), const Offset(0, -400));
      await settle();
      await tester.drag(find.text('Second song'), const Offset(-500, 0));
      await settle();
      expect(repository.calls, containsAllInOrder(['jump 1', 'remove 1']));
      await tester.tap(find.text('Undo'));
      await settle();
      expect(repository.calls.last, 'insert 1 2');

      // Back to the top, then a fast pull down closes the player.
      await tester.drag(find.text('Next songs'), const Offset(0, 800));
      await settle();
      await tester.flingFrom(
        Offset(20, size.height * 0.3),
        const Offset(0, 300),
        1500,
      );
      await settle();
      expect(find.byTooltip('Close player'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the folder chip opens that folder in the Folders tab', (
    tester,
  ) async {
    const song = Song(
      id: '2',
      title: 'Second song',
      artist: 'Other artist',
      duration: Duration(minutes: 3),
      folder: '/music/Album',
    );
    final repository = FakeMusicRepository()..library = const [song];
    await tester.pumpWidget(
      MyApp(
        repository: repository,
        settings: SettingsCubit(),
        lyrics: fakeLyrics(),
        history: PlayHistory(MemoryBox()),
      ),
    );
    repository.songs.add(song);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Open now playing'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Open this folder'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close player'), findsNothing);
    expect(find.byTooltip('Back to folders'), findsOneWidget);
    await tester.tap(find.text('Second song'));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('playSongs 1 0'));
    // The tap also opens the player, out of the row.
    await tester.tap(find.byTooltip('Close player'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back to folders'));
    await tester.pumpAndSettle();
    expect(find.text('1 song'), findsOneWidget);
  });
}
