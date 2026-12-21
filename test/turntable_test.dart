import 'dart:async';
import 'dart:math';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/core/widgets/rotating_artwork.dart';
import 'package:melodysky/features/history/data/play_history.dart';
import 'package:melodysky/features/player/bloc/player_state.dart';
import 'package:melodysky/features/player/cubit/turntable_cubit.dart';
import 'package:melodysky/features/player/widgets/marquee_text.dart';
import 'package:melodysky/features/player/widgets/player_controls.dart';
import 'package:melodysky/features/player/widgets/seek_bar.dart';
import 'package:melodysky/features/player/widgets/turntable/record_disc.dart';
import 'package:melodysky/features/player/widgets/turntable/tonearm.dart';
import 'package:melodysky/features/player/widgets/turntable/turntable.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/main.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

const other = Song(
  id: '2',
  title: 'Other song',
  artist: 'Other artist',
  duration: Duration(minutes: 3),
);

PlayerState playing([Song song = testSong]) =>
    PlayerState(currentSong: song, isPlaying: true, duration: song.duration);
const paused = PlayerState(currentSong: testSong);

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  group('TurntableCubit', () {
    late StreamController<PlayerState> player;
    setUp(() => player = StreamController<PlayerState>(sync: true));
    tearDown(() => player.close());

    blocTest<TurntableCubit, TurntableState>(
      'play brings the arm in, pause takes it out',
      build: () => TurntableCubit(paused, player.stream),
      act: (cubit) {
        player.add(playing());
        cubit.settled();
        // Position updates change nothing.
        player.add(playing().copyWith(position: const Duration(seconds: 9)));
        player.add(paused);
        cubit.settled();
      },
      expect: () => const [
        TurntableState(arm: ArmState.movingIn, songId: '1'),
        TurntableState(arm: ArmState.onRecord, songId: '1'),
        TurntableState(arm: ArmState.movingOut, songId: '1'),
        TurntableState(songId: '1'),
      ],
    );

    blocTest<TurntableCubit, TurntableState>(
      'opened on a playing song the arm is down; a new song moves it again',
      build: () => TurntableCubit(playing(), player.stream),
      act: (cubit) {
        expect(cubit.state.arm, ArmState.onRecord);
        player.add(playing(other));
        cubit.settled();
      },
      expect: () => const [
        TurntableState(arm: ArmState.movingIn, songId: '2'),
        TurntableState(arm: ArmState.onRecord, songId: '2'),
      ],
    );

    blocTest<TurntableCubit, TurntableState>(
      'a new song while paused leaves the arm at rest; play mid-way out',
      build: () => TurntableCubit(paused, player.stream),
      act: (cubit) {
        player.add(const PlayerState(currentSong: other));
        player.add(playing(other));
        player.add(const PlayerState(currentSong: other));
        player.add(playing(other));
      },
      expect: () => const [
        TurntableState(songId: '2'),
        TurntableState(arm: ArmState.movingIn, songId: '2'),
        TurntableState(arm: ArmState.movingOut, songId: '2'),
        TurntableState(arm: ArmState.movingIn, songId: '2'),
      ],
    );
  });

  test('the arm rests off the record and tracks inward', () {
    for (final (width, diameter) in const [
      (320.0, 150.0),
      (360.0, 225.0),
      (360.0, 296.0),
      (412.0, 348.0),
    ]) {
      final arm = ArmGeometry(width: width, top: 14, diameter: diameter);
      final centre = Offset(width / 2, 14 + diameter / 2);
      final radius = diameter / 2;
      double out(double down, double progress) =>
          (arm.needle(down, progress) - centre).distance / radius;
      final phone = 'width $width, record $diameter';

      expect(out(1, 0), closeTo(0.9, 0.001), reason: phone);
      expect(out(1, 1), inExclusiveRange(0.4, 0.75), reason: phone);
      // Clear of the platter and half the headshell, and still on screen.
      expect(out(0, 0) * radius - 8, greaterThan(radius * 1.03), reason: phone);
      expect(arm.needle(0, 0).dx + 13, lessThan(width), reason: phone);
      expect(arm.pivot.dx + 28, lessThan(width), reason: phone);
    }
  });

  Future<FakeMusicRepository> openPlayer(
    WidgetTester tester, {
    bool scratch = false,
    bool still = false,
    Size size = const Size(360, 640),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (still) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }
    final repository = FakeMusicRepository();
    await tester.pumpWidget(
      MyApp(
        repository: repository,
        settings: SettingsCubit()..setScratchToSeek(scratch),
        lyrics: fakeLyrics(),
        history: PlayHistory(MemoryBox()),
      ),
    );
    repository.songs.add(
      const Song(
        id: '1',
        title: 'Test song',
        artist: 'Test artist',
        duration: Duration(minutes: 4),
        folder: '/music/Album',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Open now playing'));
    await tester.pumpAndSettle();
    return repository;
  }

  Finder record(String state) => find.bySemanticsLabel('Record player, $state');

  Future<void> frames(WidgetTester tester, int ms) async {
    for (var i = 0; i < ms; i += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('the record is centred, with its gaps above and below', (
    tester,
  ) async {
    for (final size in const [Size(360, 640), Size(412, 915)]) {
      await openPlayer(tester, size: size);
      final record = tester.getRect(find.byType(RecordDisc));
      expect(record.center.dx, closeTo(size.width / 2, 0.01));
      final diameter = record.width / RecordDisc.platterScale;
      final top = record.center.dy - diameter / 2;
      final bottom = record.center.dy + diameter / 2;
      final chip = tester.getRect(find.byType(ActionChip));
      final line = tester.getRect(find.byKey(SeekBar.trackKey)).center.dy - 2;
      expect(line - bottom, closeTo(28, 0.01), reason: '$size');
      // Spare room is shared: as much above the record as under the times.
      final spare =
          tester.getRect(find.byType(PlayerControls)).top -
          tester.getRect(find.byType(SeekBar)).bottom;
      expect(top - chip.bottom, closeTo(14 + spare, 0.01), reason: '$size');
      expect(diameter, lessThan(size.width - 63.9));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the seek bar grows under a finger without moving', (
    tester,
  ) async {
    final repository = await openPlayer(tester);
    final bar = find.byKey(SeekBar.trackKey);
    SeekTrackPainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.descendant(of: bar, matching: find.byType(CustomPaint)),
                )
                .painter!
            as SeekTrackPainter;
    final rest = tester.getRect(bar);
    expect(painter().thickness, 4);

    final finger = await tester.startGesture(rest.center);
    await finger.moveBy(const Offset(40, 0));
    await finger.moveBy(const Offset(10, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(painter().thickness, 10);
    expect(tester.getRect(bar), rest);
    await finger.up();
    await tester.pumpAndSettle();
    expect(painter().thickness, 4);
    expect(repository.calls.where((c) => c.startsWith('seek')), hasLength(1));

    // A tap grows it too, then lets it back.
    await tester.tapAt(rest.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    expect(painter().thickness, greaterThan(8));
    await tester.pumpAndSettle();
    expect(painter().thickness, 4);
  });

  testWidgets('a new song flips the record, with the arm out of the way', (
    tester,
  ) async {
    final repository = await openPlayer(tester);
    Future<void> frames(int milliseconds) async {
      for (var i = 0; i < milliseconds; i += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    String cover() => tester
        .widget<CoverImage>(
          find.descendant(
            of: find.byType(RecordDisc),
            matching: find.byType(CoverImage),
          ),
        )
        .title;
    final turntable = tester
        .element(find.byType(Turntable))
        .read<TurntableCubit>();

    repository.playing.add(true);
    await frames(1500);
    expect(turntable.state.arm, ArmState.onRecord);

    repository.songs.add(
      const Song(
        id: '2',
        title: 'Second song',
        artist: 'Test artist',
        duration: Duration(minutes: 3),
        folder: '/music/Album',
      ),
    );
    await frames(500);
    expect(cover(), 'Test song', reason: 'old side still up');
    await frames(400);
    expect(cover(), 'Second song');
    expect(turntable.state.arm, ArmState.movingIn);
    await frames(1500);
    expect(turntable.state.arm, ArmState.onRecord);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tap plays and pauses; the record spins up and coasts', (
    tester,
  ) async {
    final repository = await openPlayer(tester);
    final turns = RotatingArtwork.turns;
    final still = turns.value;
    await tester.pump(const Duration(seconds: 1));
    expect(turns.value, still);

    await tester.tap(record('paused'));
    await frames(tester, 1500);
    expect(repository.calls, contains('play'));
    expect(record('playing'), findsOneWidget);
    expect(turns.value, isNot(still));

    await tester.tap(record('playing'));
    await frames(tester, 1500);
    expect(repository.calls, contains('pause'));
    final stopped = turns.value;
    await tester.pumpAndSettle();
    expect(turns.value, stopped);

    await tester.drag(record('paused'), const Offset(-200, 0));
    await tester.pumpAndSettle();
    await tester.fling(record('paused'), const Offset(-200, 0), 1200);
    await tester.pumpAndSettle();
    expect(repository.calls, contains('next'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('turning the record seeks, 10 s a turn', (tester) async {
    final repository = await openPlayer(tester, scratch: true);
    final centre = tester.getCenter(record('paused'));
    Offset at(double degrees) =>
        centre + Offset(cos(degrees * pi / 180), sin(degrees * pi / 180)) * 80;

    // Two turns clockwise from the right.
    final finger = await tester.startGesture(at(0));
    for (var degrees = 15.0; degrees <= 720; degrees += 15) {
      await finger.moveTo(
        at(degrees),
        timeStamp: Duration(milliseconds: degrees.round() * 3),
      );
      await tester.pump();
    }
    expect(find.text('0:20'), findsOneWidget);
    expect(repository.calls, isNot(contains('seek 20')));
    await finger.up();
    await tester.pumpAndSettle();
    expect(repository.calls, contains('seek 20'));

    // A still finger is a tap.
    await tester.tapAt(at(0));
    await frames(tester, 1200);
    expect(repository.calls, contains('play'));
  });

  testWidgets('a tap on the seek bar jumps there', (tester) async {
    final repository = await openPlayer(tester);
    await tester.tapAt(tester.getCenter(find.byKey(SeekBar.trackKey)));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('seek 120'));
    expect(find.text('2:00'), findsOneWidget);
  });

  testWidgets('with motion off nothing turns', (tester) async {
    await openPlayer(tester, still: true);
    final turns = RotatingArtwork.turns.value;
    await tester.tap(record('paused'));
    await tester.pumpAndSettle();
    expect(record('playing'), findsOneWidget);
    expect(RotatingArtwork.turns.value, turns);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a long title scrolls; a short one stays put', (tester) async {
    Future<void> show(String text) => tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 200,
            child: MarqueeText(text, style: const TextStyle(fontSize: 28)),
          ),
        ),
      ),
    );
    await show('Short');
    // Would time out if anything scrolled.
    await tester.pumpAndSettle();
    expect(find.text('Short'), findsOneWidget);

    const long = 'A very long song title that cannot fit on one line';
    await show(long);
    double x() => tester.getTopLeft(find.text(long).first).dx;
    final start = x();
    await tester.pump(const Duration(milliseconds: 1400));
    expect(x(), start, reason: 'rests first');
    await tester.pump(const Duration(seconds: 2));
    expect(x(), lessThan(start - 40));
    // The loop ends exactly where it began, so nothing jumps or stays cut.
    final copies = tester.getTopLeft(find.text(long).last).dx - x();
    final loop = 1.5 + copies / 35;
    await tester.pumpWidget(const SizedBox());
    await show(long);
    await tester.pump(Duration(milliseconds: (loop * 1000).round() - 20));
    expect(
      tester.getTopLeft(find.text(long).last).dx,
      closeTo(start, 1.5),
      reason: 'second copy arrives at the start',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
