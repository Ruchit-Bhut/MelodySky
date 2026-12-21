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
  for (final size in const [Size(360, 740), Size(800, 360)]) {
    testWidgets('practice mode from the player menu at $size', (tester) async {
      tester.view.physicalSize = size;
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
      await tester.tap(find.byIcon(PhosphorIconsRegular.dotsThreeVertical));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Practice mode'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Practice mode'));
      await tester.pumpAndSettle();

      expect(find.text('Key: 0'), findsOneWidget);
      expect(find.text('A –'), findsOneWidget);
      await tester.tap(find.text('A –'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Exit practice mode'));
      await tester.tap(find.text('Exit practice mode'));
      await tester.pumpAndSettle();
      expect(find.text('Key: 0'), findsNothing);
      expect(repository.calls, contains('pitch 1.000'));
    });
  }
}
