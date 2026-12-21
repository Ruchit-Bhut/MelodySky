import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
// Every screen at small and large phones and tablets, both ways round: an
// overflow ("pixel error") anywhere fails the test.
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/equalizer/view/equalizer_page.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:melodysky/features/search/data/search_scope.dart';
import 'package:melodysky/features/search/view/search_page.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/features/settings/view/hidden_folders_page.dart';
import 'package:melodysky/features/tags/view/fix_names_page.dart';
import 'package:melodysky/features/wrapped/models/wrapped_period.dart';
import 'package:melodysky/features/wrapped/view/wrapped_page.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

const _sizes = [
  Size(320, 568),
  Size(360, 640),
  Size(412, 915),
  Size(600, 960),
  Size(800, 1280),
];

void main() {
  final songs = [
    for (var i = 1; i <= 8; i++)
      Song(
        id: '$i',
        title: '$i. A very long song title that goes on and on (Official)',
        artist: 'An artist with a rather long name as well',
        duration: const Duration(minutes: 63),
        folder: '/music/A folder with a long name',
        path: '/music/A folder with a long name/$i.mp3',
      ),
  ];

  for (final portrait in _sizes) {
    for (final size in [portrait, portrait.flipped]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('fits ${size.width.toInt()}x${size.height.toInt()} '
            'at text scale $scale', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          HydratedBloc.storage = MemoryStorage();
          final repository = FakeMusicRepository()..library = songs;
          final history = PlayHistory(MemoryBox());
          final now = DateTime.now();
          for (var i = 0; i < 30; i++) {
            await history.save(
              PlayRecord(
                songId: songs[i % 3].id,
                title: songs[i % 3].title,
                artist: songs[i % 3].artist,
                folderPath: songs[i % 3].folder,
                startedAt: DateTime(now.year, now.month - 1, 2 + i % 20, 22),
                listened: const Duration(minutes: 3),
              ),
            );
          }

          var step = 'start';
          final problems = <String>{};
          final report = FlutterError.onError;
          FlutterError.onError = (details) {
            final where = details
                .toString()
                .split('\n')
                .where((line) => line.contains('file:///'))
                .map((line) => line.split('/lib/').last)
                .take(1)
                .join();
            problems.add('$step: ${details.exceptionAsString()} $where');
          };

          // Long enough for any transition, without waiting for loops.
          Future<void> settle() async {
            for (var i = 0; i < 12; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
          }

          Future<void> tap(String name, Finder finder) async {
            step = name;
            if (finder.evaluate().isEmpty) {
              problems.add('$name: nothing to tap');
              return;
            }
            await tester.tap(finder.first, warnIfMissed: false);
            // Frame by frame, to catch errors during the flight.
            for (var i = 0; i < 10; i++) {
              await tester.pump(const Duration(milliseconds: 40));
            }
            await settle();
          }

          Future<void> scroll(String name) async {
            step = name;
            final view = find.byType(CustomScrollView).hitTestable();
            if (view.evaluate().isEmpty) return;
            for (final dy in const [-60.0, -500.0, 900.0]) {
              await tester.drag(view.first, Offset(0, dy), warnIfMissed: false);
              await settle();
            }
          }

          await tester.pumpWidget(
            MyApp(
              repository: repository,
              settings: SettingsCubit(),
              lyrics: fakeLyrics(),
              history: history,
            ),
          );
          await settle();
          await scroll('home');
          await tap('folders', find.byIcon(PhosphorIconsRegular.folder));
          await scroll('folders');
          await tap(
            'folder',
            find.text('A folder with a long name').hitTestable(),
          );
          await scroll('folder songs');
          await tap('open song', find.text(songs[0].title).hitTestable());
          step = 'playing';
          repository.songs.add(songs[0]);
          repository.playing.add(true);
          repository.queues.add((songs: songs, index: 0));
          await settle();
          await tap('lyrics', find.text('Lyrics'));
          await tap('lyrics off', find.text('Lyrics'));
          await tap(
            'options',
            find.byIcon(PhosphorIconsRegular.dotsThreeVertical),
          );
          step = 'close options';
          await tester.binding.handlePopRoute();
          await settle();
          await tap('sleep timer', find.byIcon(PhosphorIconsRegular.moonStars));
          step = 'close sleep timer';
          await tester.binding.handlePopRoute();
          await settle();
          await tap(
            'close player',
            find.byIcon(PhosphorIconsRegular.caretDown),
          );
          await tap('open from nav', find.bySemanticsLabel('Open now playing'));
          await tap('close again', find.byIcon(PhosphorIconsRegular.caretDown));
          await tap('playing tile', find.text(songs[0].title).hitTestable());
          step = 'back';
          final navigator = tester.state<NavigatorState>(
            find.byType(Navigator).first,
          );
          navigator.popUntil((route) => route.isFirst);
          await settle();
          await tap('library', find.byIcon(PhosphorIconsRegular.musicNotes));
          await scroll('library');
          await tap('insights', find.byIcon(PhosphorIconsRegular.chartLineUp));
          await scroll('insights');
          await tap('settings', find.byIcon(PhosphorIconsRegular.gear));
          await scroll('settings');

          final context = tester.element(find.byType(Navigator).first);
          final pages = <String, Route<void>>{
            'search': MaterialPageRoute(
              builder: (_) => const SearchPage(scope: SearchScope.all),
            ),
            'equalizer': MaterialPageRoute(
              builder: (_) => const EqualizerPage(),
            ),
            'hidden folders': MaterialPageRoute(
              builder: (_) => const HiddenFoldersPage(),
            ),
            'fix names': FixNamesPage.route(
              context,
              title: 'Messy file names',
              select: (library) => library,
            ),
            'wrapped': WrappedPage.route(WrappedPeriod.lastMonth(now)),
          };
          for (final MapEntry(:key, :value) in pages.entries) {
            step = key;
            navigator.push(value);
            await settle();
            if (key == 'wrapped') {
              for (var card = 1; card < 8; card++) {
                step = 'wrapped card $card';
                await tester.tapAt(Offset(size.width * 0.8, size.height / 2));
                await settle();
              }
            }
            navigator.popUntil((route) => route.isFirst);
            await settle();
          }

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
          FlutterError.onError = report;
          expect(problems, isEmpty, reason: problems.join('\n'));
        });
      }
    }
  }
}
