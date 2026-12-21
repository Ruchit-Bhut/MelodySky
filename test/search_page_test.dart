import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:melodysky/features/search/widgets/search_widgets.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

Future<void> _frames(WidgetTester tester, [int count = 40]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.takeException(), isNull);
  }
}

Future<FakeMusicRepository> _app(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  HydratedBloc.storage = MemoryStorage();
  final repository = FakeMusicRepository()
    ..library = [
      testSong,
      for (var i = 0; i < 30; i++)
        Song(
          id: 'f$i',
          title: i == 0 ? 'Second song' : 'Filler $i',
          artist: 'Someone',
          album: 'Album $i',
          duration: const Duration(minutes: 3),
          folder: '/music/Folder $i',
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
  await _frames(tester);
  return repository;
}

/// The round or wide search button of the tab on screen.
final _search = find.byWidgetPredicate(
  (w) => w is Hero && '${w.tag}'.startsWith('search-'),
);

void main() {
  test('highlight keeps accents and marks every word', () {
    expect(Highlighted.split('Déjà Vu', 'deja'), [
      ('Déjà', true),
      (' Vu', false),
    ]);
    expect(Highlighted.split('Tum Hi Ho', 'ho tum'), [
      ('Tum', true),
      (' Hi ', false),
      ('Ho', true),
    ]);
  });

  for (final width in const [360.0, 412.0]) {
    testWidgets('the bar narrows into a button and snaps, $width wide', (
      tester,
    ) async {
      await _app(tester, Size(width, 740));
      await tester.tap(find.byIcon(PhosphorIconsRegular.folder).last);
      await _frames(tester);
      expect(tester.getSize(_search), Size(width - 32, 48));
      final title = find.text('Folders');

      // A slow scroll, a step at a time: the bar never covers the title.
      final list = find.byType(CustomScrollView).hitTestable().first;
      expect(_search.hitTestable(), findsOneWidget);
      final drag = await tester.startGesture(tester.getCenter(list));
      for (var i = 0; i < 20; i++) {
        await drag.moveBy(const Offset(0, -8));
        await tester.pump();
        expect(
          tester.getRect(_search).overlaps(tester.getRect(title).deflate(4)),
          isFalse,
          reason: 'step $i',
        );
        expect(tester.takeException(), isNull);
      }
      await drag.up();
      await _frames(tester);
      final button = tester.getRect(_search);
      expect(button.size, const Size(40, 40));
      // Left of the folder menu, in the toolbar.
      expect(button.right, width - 56);
      expect(button.top, 8);

      // A short scroll back settles on the nearer end.
      await tester.drag(list, const Offset(0, 40));
      await _frames(tester);
      expect(tester.getSize(_search), const Size(40, 40));
      await tester.drag(list, const Offset(0, 400));
      await _frames(tester);
      expect(tester.getSize(_search), Size(width - 32, 48));
    });
  }

  testWidgets('search, play a result from its row, and come back', (
    tester,
  ) async {
    final repository = await _app(tester, const Size(390, 844));
    await tester.tap(_search);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // No keyboard while the page is still arriving.
    expect(tester.testTextInput.isVisible, isFalse);
    await _frames(tester);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(find.byTooltip('Clear search'), findsNothing);
    expect(find.text('Songs you search for show up here.'), findsOneWidget);
    expect(find.byIcon(PhosphorIconsRegular.gear).hitTestable(), findsNothing);

    await tester.enterText(find.byType(TextField), 'second');
    await tester.pump(const Duration(milliseconds: 300));
    await _frames(tester);
    expect(find.text('Top result'), findsOneWidget);
    expect(find.text('Songs · 1'), findsOneWidget);
    expect(find.byTooltip('Clear search'), findsOneWidget);

    await tester.tap(find.byType(ListTile).first);
    await _frames(tester);
    expect(repository.calls, contains('playSongs 1 0'));
    await tester.tap(find.byTooltip('Close player'));
    await _frames(tester);

    await tester.tap(find.byTooltip('Clear search'));
    await _frames(tester);
    // The tapped result made the query a recent one.
    expect(find.text('second'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await _frames(tester);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('a swipe to the right closes search', (tester) async {
    await _app(tester, const Size(390, 844));
    await tester.tap(_search);
    await _frames(tester);
    // Slow, so the distance alone has to do it.
    await tester.timedDragFrom(
      const Offset(60, 600),
      const Offset(250, 0),
      const Duration(seconds: 2),
    );
    await _frames(tester);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('a tab opens its own scope, which can be changed', (
    tester,
  ) async {
    await _app(tester, const Size(360, 740));
    await tester.tap(find.byIcon(PhosphorIconsRegular.folder).last);
    await _frames(tester);
    await tester.tap(_search);
    await _frames(tester);

    bool selected(String label) => tester
        .widget<SearchChip>(find.widgetWithText(SearchChip, label))
        .selected;
    expect(selected('Folders'), isTrue);

    await tester.enterText(find.byType(TextField), 'folder 1');
    await tester.pump(const Duration(milliseconds: 300));
    await _frames(tester);
    expect(find.text('Folders · 12'), findsOneWidget);
    expect(find.textContaining('Songs ·'), findsNothing);

    await tester.tap(find.text('All'));
    await _frames(tester);
    expect(find.textContaining('Songs ·'), findsOneWidget);
    await tester.tap(find.text('See all'));
    await _frames(tester);
    expect(selected('Songs'), isTrue);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(milliseconds: 300));
    await _frames(tester);
    expect(find.text('No matches for "zzz"'), findsOneWidget);
  });
}
