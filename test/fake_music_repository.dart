import 'dart:async';
import 'dart:typed_data';

import 'package:melodysky/core/models/play_queue.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/core/repositories/music_repository.dart';

const testSong = Song(
  id: '1',
  title: 'Test song',
  artist: 'Test artist',
  duration: Duration(minutes: 4),
);

class FakeMusicRepository implements MusicRepository {
  final songs = StreamController<Song?>.broadcast();
  final playing = StreamController<bool>.broadcast();
  final positions = StreamController<Duration>.broadcast();
  final queues = StreamController<PlayQueue>.broadcast();
  final modes = StreamController<PlayModes>.broadcast();
  final calls = <String>[];
  MusicUnavailableException? shuffleError;
  final extendTaps = StreamController<void>.broadcast(sync: true);
  EqualizerBands? bands;
  List<double> gains = const [];
  double loudness = 0;
  Duration? sleepShown;

  @override
  double volume = 0.8;
  @override
  bool hasEqualizer = false;
  @override
  Future<void> setVolume(double volume) async => this.volume = volume;
  @override
  Future<void> setSleepRemaining(Duration? remaining) async =>
      sleepShown = remaining;
  final sessions = StreamController<int?>.broadcast();

  @override
  Stream<int?> get audioSessionId => sessions.stream;

  @override
  Stream<void> get extendRequests => extendTaps.stream;
  @override
  Future<EqualizerBands?> equalizerBands() async => bands;
  @override
  Future<void> setEqualizer({
    required bool enabled,
    required List<double> gains,
  }) async {
    this.gains = gains;
    calls.add('eq $enabled');
  }

  @override
  Future<void> setLoudness(double gain) async => loudness = gain;
  List<Song> library = const [testSong];

  @override
  Stream<Song?> get currentSong => songs.stream;
  @override
  Stream<bool> get isPlaying => playing.stream;
  @override
  Stream<Duration> get position => positions.stream;

  @override
  Future<void> play() async {
    calls.add('play');
    playing.add(true);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    playing.add(false);
  }

  @override
  Future<void> shuffleAll() async {
    calls.add('shuffleAll');
    final error = shuffleError;
    if (error != null) throw error;
  }

  @override
  Future<Uint8List?> artwork(Song song) async => null;

  @override
  Future<List<Song>> librarySongs() async {
    calls.add('librarySongs');
    final error = shuffleError;
    if (error != null) throw error;
    return library;
  }

  @override
  Future<void> refreshSongs() async => calls.add('refreshSongs');

  @override
  Future<void> seek(Duration position) async =>
      calls.add('seek ${position.inSeconds}');
  @override
  Future<void> skipToNext() async => calls.add('next');
  @override
  Future<void> skipToPrevious() async => calls.add('previous');
  @override
  Future<void> setSpeed(double speed) async => calls.add('speed $speed');

  bool pitchWorks = true;
  @override
  Future<bool> setPitch(double pitch) async {
    calls.add('pitch ${pitch.toStringAsFixed(3)}');
    return pitchWorks;
  }

  @override
  Future<void> setGapless(bool gapless) async => calls.add('gapless $gapless');

  @override
  Stream<PlayQueue> get playQueue => queues.stream;
  @override
  Stream<PlayModes> get playModes => modes.stream;

  @override
  Future<void> setShuffle(bool shuffle) async => calls.add('shuffle $shuffle');
  @override
  Future<void> setRepeat(RepeatMode repeat) async =>
      calls.add('repeat ${repeat.name}');
  @override
  Future<void> skipToIndex(int index) async => calls.add('jump $index');
  @override
  Future<void> moveInQueue(int from, int to) async =>
      calls.add('move $from $to');
  @override
  Future<void> removeFromQueue(int index) async => calls.add('remove $index');
  @override
  Future<void> insertInQueue(int index, Song song) async =>
      calls.add('insert $index ${song.id}');
  @override
  Future<void> clearUpNext() async => calls.add('clear');
  @override
  Future<void> playSongs(
    List<Song> songs,
    int index, {
    Duration from = Duration.zero,
  }) async => calls.add(
    'playSongs ${songs.length} $index'
    '${from == Duration.zero ? '' : ' from ${from.inSeconds}'}',
  );
}
