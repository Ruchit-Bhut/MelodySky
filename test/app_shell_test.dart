import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/features/settings/cubit/settings_state.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

void main() {
  testWidgets('fits 360 dp; Settings changes the theme; player controls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    HydratedBloc.storage = MemoryStorage();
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

    await tester.tap(find.byIcon(PhosphorIconsRegular.gear));
    await tester.pumpAndSettle();
    // Light theme: the AMOLED row is not offered.
    expect(find.text('Pure black (AMOLED)'), findsNothing);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(settings.state.themeMode, AppThemeMode.dark);
    expect(find.text('Pure black (AMOLED)'), findsOneWidget);

    repository.songs.add(testSong);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Open now playing'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next song'));
    await tester.tap(find.byTooltip('Previous song'));
    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    expect(repository.calls, containsAllInOrder(['next', 'previous', 'play']));
    expect(tester.takeException(), isNull);
  });
}
