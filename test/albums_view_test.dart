import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

void main() {
  for (final size in const [Size(360, 740), Size(900, 700)]) {
    testWidgets('albums on a shelf and in a grid at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      HydratedBloc.storage = MemoryStorage();
      final repository = FakeMusicRepository()
        ..library = [
          for (var i = 0; i < 7; i++)
            Song(
              id: '$i',
              title: 'Song $i',
              artist: 'Artist $i',
              album: 'Album $i',
              duration: const Duration(minutes: 3),
            ),
        ];
      await tester.pumpWidget(
        MyApp(
          repository: repository,
          settings: SettingsCubit(),
          lyrics: fakeLyrics(),
          history: PlayHistory(MemoryBox()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(PhosphorIconsRegular.musicNotes).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Albums'));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Album Album 0 by Artist 0'),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(PhosphorIconsRegular.books));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Album Album 0 by Artist 0'));
      await tester.pumpAndSettle();
      expect(find.text('1 song · 3 min'), findsOneWidget);
      await tester.tap(find.text('Play'));
      await tester.pumpAndSettle();
      expect(repository.calls, contains('playSongs 1 0'));
      expect(tester.takeException(), isNull);
    });
  }
}
