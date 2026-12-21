import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/core/repositories/music_repository.dart';
import 'package:melodysky/core/widgets/equalizer_bars.dart';
import 'package:melodysky/core/widgets/floating_nav_bar.dart';
import 'package:melodysky/core/widgets/now_playing_button.dart';
import 'package:melodysky/core/widgets/song_artwork.dart';
import 'package:melodysky/features/favorites/cubit/favorites_cubit.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

const _second = Song(
  id: '2',
  title: 'Second song',
  artist: 'Someone',
  duration: Duration(minutes: 3),
  folder: '/music/Road trip',
);

final _close = find.byTooltip('Close player');

/// Walks through a transition a frame at a time, failing on the first error.
Future<void> _frames(WidgetTester tester, [int count = 40]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.takeException(), isNull);
  }
}

Future<FakeMusicRepository> _app(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  HydratedBloc.storage = MemoryStorage();
  final repository = FakeMusicRepository()..library = const [testSong, _second];
  await tester.pumpWidget(
    MyApp(
      repository: repository,
      settings: SettingsCubit(),
      lyrics: fakeLyrics(),
      history: PlayHistory(MemoryBox()),
    ),
  );
  repository.songs.add(testSong);
  await _frames(tester);
  return repository;
}

Future<void> _openFolderSongs(WidgetTester tester) async {
  await tester.tap(find.byIcon(PhosphorIconsRegular.folder).last);
  await _frames(tester);
  await tester.tap(find.text('Road trip').last);
  await _frames(tester);
}

void main() {
  testWidgets('a tapped row grows into the player, which shrinks back', (
    tester,
  ) async {
    final repository = await _app(tester);
    await _openFolderSongs(tester);
    final row = tester.getRect(find.byType(ListTile));

    await tester.tap(find.text('Second song'));
    await tester.pump();
    expect(repository.calls, contains('playSongs 1 0'));
    await tester.pump(const Duration(milliseconds: 16));
    // Still close to the row it came from.
    expect(tester.getRect(_close).top, greaterThan(row.top / 2));
    await _frames(tester);
    expect(tester.getRect(_close).top, lessThan(60));

    await tester.tap(_close);
    await _frames(tester);
    expect(_close, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a short pull springs back; a long one closes', (tester) async {
    await _app(tester);
    await tester.tap(find.byType(NowPlayingButton));
    await _frames(tester);
    final top = tester.getRect(_close).top;

    Future<void> pull(double distance) async {
      final drag = await tester.startGesture(const Offset(20, 250));
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(Offset(0, distance / 10));
        await tester.pump(const Duration(milliseconds: 100));
      }
      // The page follows the finger.
      expect(tester.getRect(_close).top, greaterThan(top + distance / 2));
      await drag.up();
      await _frames(tester);
    }

    await pull(120);
    expect(tester.getRect(_close).top, moreOrLessEquals(top, epsilon: 1));

    await pull(400);
    expect(_close, findsNothing);
  });

  testWidgets('the button cover stays round while it flies', (tester) async {
    await _app(tester);
    final square = find.byWidgetPredicate(
      (w) => w is SongArtwork && w.radius == 0,
    );
    final before = square.evaluate().length;
    await tester.tap(find.byType(NowPlayingButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // The flight carries the disc's own cover, not the square one of a tile.
    expect(square.evaluate().length, before);
    await _frames(tester);
  });

  testWidgets('the playing song has bars; the nav circle moves', (
    tester,
  ) async {
    final repository = await _app(tester);
    await tester.tap(find.byIcon(PhosphorIconsRegular.folder).last);
    await _frames(tester);
    double circle() => tester
        .getRect(
          find
              .descendant(
                of: find.byType(FloatingNavBar),
                matching: find.byType(AnimatedPositioned),
              )
              .last,
        )
        .left;
    final folders = circle();
    await tester.tap(find.byIcon(PhosphorIconsRegular.gear).last);
    await _frames(tester);
    expect(circle(), moreOrLessEquals(folders + 150, epsilon: 0.1));

    await tester.tap(find.byIcon(PhosphorIconsRegular.folder).last);
    await _frames(tester);
    repository.songs.add(_second);
    repository.playing.add(true);
    await tester.tap(find.text('Road trip').last);
    await _frames(tester);
    Finder bars({required bool playing}) => find.byWidgetPredicate(
      (w) => w is EqualizerBars && w.playing == playing,
    );
    expect(bars(playing: true), findsOneWidget);
    repository.playing.add(false);
    await _frames(tester);
    expect(bars(playing: false), findsOneWidget);
  });

  testWidgets('a Home chip grows into its list, which can open the player', (
    tester,
  ) async {
    final repository = await _app(tester);
    tester
        .element(find.byType(FloatingNavBar))
        .read<FavoritesCubit>()
        .toggle(_second);
    await tester.tap(find.text('Favorites'));
    await _frames(tester);
    expect(find.text('Second song'), findsOneWidget);
    await tester.tap(find.text('Second song'));
    await _frames(tester);
    expect(_close, findsOneWidget);
    await tester.tap(_close);
    await _frames(tester);
    await tester.pageBack();
    await _frames(tester);
    expect(find.text('Second song'), findsNothing);

    // An error message sits above the floating bar, not on it.
    repository.shuffleError = const MusicUnavailableException('No music.');
    await tester.tap(find.byType(NowPlayingButton));
    await _frames(tester);
    await tester.tap(_close);
    await _frames(tester);
    ScaffoldMessenger.of(tester.element(find.byType(FloatingNavBar)))
        .showSnackBar(const SnackBar(content: Text('Hello')));
    await _frames(tester);
    expect(
      tester.getRect(find.byType(SnackBar)).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(FloatingNavBar)).top),
    );
  });

  testWidgets('with motion off the player opens and closes at once', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _app(tester);
    await tester.tap(find.byType(NowPlayingButton));
    await tester.pump();
    await tester.pump();
    expect(tester.getRect(_close).top, lessThan(60));
    await tester.tap(_close);
    await tester.pump();
    await tester.pump();
    expect(_close, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
