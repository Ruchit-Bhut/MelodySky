import 'dart:typed_data';

import '../models/play_queue.dart';
import '../models/song.dart';

/// The device's equalizer: its gain range in decibels and band centres in hertz.
typedef EqualizerBands = ({double min, double max, List<double> frequencies});

/// What the app needs from the audio engine and the music library.
/// Queue indexes are positions in the whole queue.
abstract class MusicRepository {
  Stream<Song?> get currentSong;
  Stream<bool> get isPlaying;
  Stream<Duration> get position;
  Stream<PlayQueue> get playQueue;
  Stream<PlayModes> get playModes;

  /// Android's audio session, which effects attach to. Null while there is none.
  Stream<int?> get audioSessionId;

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> skipToNext();

  /// Restarts the song when it is more than 3 seconds in.
  Future<void> skipToPrevious();
  Future<void> setSpeed(double speed);

  /// Changes the key without the speed; false where the phone cannot.
  Future<bool> setPitch(double pitch);
  Future<void> setGapless(bool gapless);
  Future<void> setShuffle(bool shuffle);
  Future<void> setRepeat(RepeatMode repeat);

  /// From 0 to 1.
  double get volume;
  Future<void> setVolume(double volume);

  /// Shows the sleep timer in the notification. Null removes it.
  Future<void> setSleepRemaining(Duration? remaining);

  /// "+5 min" pressed in the notification.
  Stream<void> get extendRequests;

  bool get hasEqualizer;

  /// Completes once a song has loaded. Null without an equalizer.
  Future<EqualizerBands?> equalizerBands();
  Future<void> setEqualizer({
    required bool enabled,
    required List<double> gains,
  });

  /// Extra loudness in decibels; 0 turns it off.
  Future<void> setLoudness(double gain);

  Future<void> skipToIndex(int index);
  Future<void> moveInQueue(int from, int to);
  Future<void> removeFromQueue(int index);
  Future<void> insertInQueue(int index, Song song);
  Future<void> clearUpNext();

  /// Throws [MusicUnavailableException] when there is nothing it may play.
  Future<void> shuffleAll();

  /// Plays [songs], starting with the one at [index], from [from].
  Future<void> playSongs(
    List<Song> songs,
    int index, {
    Duration from = Duration.zero,
  });
  Future<Uint8List?> artwork(Song song);

  /// Every song the settings allow. Throws [MusicUnavailableException].
  Future<List<Song>> librarySongs();

  /// Reads the queued songs again after their files changed.
  Future<void> refreshSongs();
}

/// The message is shown to the user.
class MusicUnavailableException implements Exception {
  const MusicUnavailableException(this.message);
  final String message;
}
