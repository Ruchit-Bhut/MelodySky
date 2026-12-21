import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:melodysky/features/library/cubit/library_cubit.dart';
import 'package:melodysky/features/splash/cubit/splash_cubit.dart';
import 'package:melodysky/features/splash/cubit/splash_state.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  Future<void> start(WidgetTester tester) => tester.pumpWidget(
    MyApp(
      repository: FakeMusicRepository(),
      settings: SettingsCubit(),
      lyrics: fakeLyrics(),
      history: PlayHistory(MemoryBox()),
      splash: true,
    ),
  );

  testWidgets('the splash covers the app, then leaves it usable', (
    tester,
  ) async {
    await start(tester);
    await tester.pump(const Duration(milliseconds: 700));
    // Once on the splash, once as Home's title behind it.
    expect(find.text('MelodySky'), findsNWidgets(2));
    expect(find.byIcon(PhosphorIconsRegular.gear).hitTestable(), findsNothing);

    await tester.pumpAndSettle();
    expect(find.text('MelodySky'), findsOneWidget);
    expect(
      find.byIcon(PhosphorIconsRegular.gear).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('with motion off it is still, then fades to Home', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await start(tester);
    expect(find.text('MelodySky'), findsNWidgets(2));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('MelodySky'), findsNWidgets(2));
    await tester.pumpAndSettle();
    expect(find.text('MelodySky'), findsOneWidget);
  });

  testWidgets('a tap skips to the hand-off', (tester) async {
    await start(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('MelodySky'), findsNWidgets(2));
    await tester.tapAt(const Offset(100, 300));
    await tester.pumpAndSettle();
    expect(find.text('MelodySky'), findsOneWidget);
  });

  group('SplashCubit', () {
    late LibraryCubit library;
    setUp(() {
      library = LibraryCubit(FakeMusicRepository(), SettingsCubit());
    });

    test('waits for the music if the intro ends first', () async {
      final cubit = SplashCubit(library, intro: true);
      expect(cubit.state, const Animating());
      cubit.introOver();
      expect(cubit.state, const WaitingForData());
      await library.load();
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state, const Ready(SplashTarget.home));
    });

    test('hands over at once when the music is already there', () async {
      await library.load();
      final cubit = SplashCubit(library, intro: true)..introOver();
      expect(cubit.state, const Ready(SplashTarget.home));
    });

    test('goes straight in without an intro', () {
      expect(
        SplashCubit(library, intro: false).state,
        const Ready(SplashTarget.direct),
      );
    });

    test('only a plain cold start with the setting on plays it', () {
      bool plays(bool enabled, LaunchSource source) =>
          SplashCubit.playsIntro(enabled: enabled, source: source);
      expect(plays(true, LaunchSource.normal), isTrue);
      expect(plays(false, LaunchSource.normal), isFalse);
      expect(plays(true, LaunchSource.notification), isFalse);
      expect(plays(true, LaunchSource.widget), isFalse);
      expect(plays(true, LaunchSource.shortcut), isFalse);
      expect(LaunchSource.parse('widget'), LaunchSource.widget);
      expect(LaunchSource.parse(null), LaunchSource.normal);
    });
  });
}
