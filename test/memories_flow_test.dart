import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

void main() {
  testWidgets('add a memory from the player, see its mark and the timeline', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    HydratedBloc.storage = MemoryStorage();
    final repository = FakeMusicRepository();
    await tester.pumpWidget(
      MyApp(
        repository: repository,
        settings: SettingsCubit(),
        lyrics: fakeLyrics(),
        history: PlayHistory(MemoryBox()),
      ),
    );
    repository.songs.add(testSong);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Open now playing'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Memories of this song'), findsNothing);

    await tester.tap(find.byIcon(PhosphorIconsRegular.dotsThreeVertical));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add memory'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Road trip');
    await tester.pump();
    await tester.tap(find.text('Save memory'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Memories of this song'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Memories of this song'));
    await tester.pumpAndSettle();
    expect(find.text('Road trip'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
