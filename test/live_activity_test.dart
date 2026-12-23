import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/features/live_activity/data/live_activity_service.dart';

import 'fake_music_repository.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

void main() {
  test(
    'follows the song, play state and seeks; ends when paused too long',
    () async {
      final repo = FakeMusicRepository();
      final calls = <String>[];
      final service = LiveActivityService(
        repo,
        pausedLimit: const Duration(milliseconds: 60),
        call: (method, arguments) async {
          final a = arguments as Map<Object?, Object?>?;
          calls.add(
            a == null
                ? method
                : '$method ${a['title']} ${a['playing']} ${a['positionMs']}',
          );
          return true;
        },
      )..start();
      addTearDown(service.stop);

      repo.songs.add(testSong);
      await settle();
      expect(calls.last, 'update Test song false 0');

      repo.playing.add(true);
      await settle();
      expect(calls.last, 'update Test song true 0');

      repo.positions.add(const Duration(seconds: 1)); // ordinary progress
      await settle();
      final before = calls.length;
      repo.positions.add(const Duration(minutes: 2)); // a seek
      await settle();
      expect(calls.length, before + 1);
      expect(calls.last, 'update Test song true 120000');

      repo.playing.add(false);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(calls.last, 'end');

      repo.songs.add(null);
      await settle();
      expect(calls.last, 'end');
    },
  );

  test('an unsupported device never breaks playback', () async {
    final repo = FakeMusicRepository();
    final service = LiveActivityService(
      repo,
      call: (_, _) async => throw PlatformException(code: 'x'),
    )..start();
    addTearDown(service.stop);
    repo.songs.add(testSong);
    await settle();
  });

  test(
    'resume posts the current song again, after the system ended it',
    () async {
      final repo = FakeMusicRepository();
      final calls = <String>[];
      final service = LiveActivityService(
        repo,
        call: (method, _) async => calls.add(method),
      )..start();
      addTearDown(service.stop);
      repo.songs.add(testSong);
      repo.playing.add(true);
      await settle();
      calls.clear();
      service.resume();
      await settle();
      expect(calls, ['update']);
    },
  );
}
