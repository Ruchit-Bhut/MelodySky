import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

import '../models/play_queue.dart';
import '../models/song.dart';
import 'device_library.dart';
import 'music_repository.dart';

/// just_audio plays; audio_service drives the notification and lock screen.
///
/// The player's source list is always in playing order. Shuffle reorders the
/// upcoming songs instead of using just_audio's shuffle, so the queue the user
/// sees, drags and edits is exactly what plays.
class MusicPlayerHandler extends BaseAudioHandler implements MusicRepository {
  MusicPlayerHandler(this._library, this._filter) {
    _player.positionDiscontinuityStream.listen(_addGapOnAutoAdvance);
    // Unplayable files are skipped by maxSkipsOnError.
    _player.playbackEventStream.listen(
      (_) => _broadcastState(),
      onError: (Object _, StackTrace _) {},
    );
    _player.playingStream.listen((_) => _broadcastState());
    _sequence.listen((sequence) {
      final song = _current(sequence);
      final art = _item?.id == song?.id ? _item?.artUri : null;
      _item = song == null
          ? null
          : MediaItem(
              id: song.id,
              title: song.title,
              artist: song.artist,
              album: song.album,
              duration: song.duration,
              artUri: art,
            );
      _publishItem();
      if (song != null && art == null) unawaited(_addArtwork(song));
    });
    _player.processingStateStream.listen((processing) async {
      if (processing != ProcessingState.completed) return;
      await _player.pause();
      await _player.seek(Duration.zero, index: 0);
    });
  }

  static const _gap = Duration(seconds: 1);
  static const _extendAction = 'extendSleep';
  static const _restartAfter = Duration(seconds: 3);

  final DeviceLibrary _library;

  /// Read on every scan, so it always reflects the current settings.
  final LibraryFilter Function() _filter;
  final _equalizer = AndroidEqualizer();
  final _loudness = AndroidLoudnessEnhancer();
  late final _player = AudioPlayer(
    maxSkipsOnError: 3,
    // just_audio switches on every listed effect on every platform, so iOS
    // must be given none or nothing would play.
    audioPipeline: AudioPipeline(
      androidAudioEffects: Platform.isAndroid ? [_loudness, _equalizer] : [],
    ),
  );
  final _extendRequests = StreamController<void>.broadcast();

  /// "Sleep in 12 min", while a sleep timer runs.
  String? _sleepLabel;
  MediaItem? _item;

  /// Where each scanned song can be read from.
  final _uris = <String, Uri>{};

  /// Songs as their files read now, for sources queued before an edit.
  final _latest = <String, Song>{};
  final _edits = BehaviorSubject<void>.seeded(null);

  /// The queue's state, repeated when a queued song's file is edited.
  Stream<SequenceState> get _sequence => Rx.combineLatest2(
    _player.sequenceStateStream,
    _edits,
    (sequence, _) => sequence,
  );

  Song _songOf(IndexedAudioSource source) {
    final song = source.tag as Song;
    return _latest[song.id] ?? song;
  }

  Song? _current(SequenceState sequence) {
    final source = sequence.currentSource;
    return source == null ? null : _songOf(source);
  }

  /// The unshuffled order of what is queued.
  List<Song> _original = const [];
  bool _shuffle = false;
  RepeatMode _repeat = RepeatMode.off;
  bool _gapless = true;
  Timer? _gapTimer;

  @override
  Stream<Song?> get currentSong => _sequence.map(_current).distinct();

  @override
  Stream<PlayQueue> get playQueue => _sequence.map(
    (sequence) => (
      songs: [for (final source in sequence.sequence) _songOf(source)],
      index: sequence.currentIndex ?? 0,
    ),
  );

  @override
  Stream<PlayModes> get playModes => playbackState
      .map(
        (state) => (
          shuffle: state.shuffleMode == AudioServiceShuffleMode.all,
          repeat: switch (state.repeatMode) {
            AudioServiceRepeatMode.one => RepeatMode.one,
            AudioServiceRepeatMode.all ||
            AudioServiceRepeatMode.group => RepeatMode.all,
            AudioServiceRepeatMode.none => RepeatMode.off,
          },
        ),
      )
      .distinct();

  @override
  Stream<bool> get isPlaying => _player.playerStateStream
      .map(
        (state) =>
            state.playing && state.processingState != ProcessingState.completed,
      )
      .distinct();

  @override
  Stream<Duration> get position => _player.positionStream;

  @override
  Stream<int?> get audioSessionId => _player.androidAudioSessionIdStream;

  Future<List<DeviceSong>> _songs() async {
    if (!await _library.requestPermission()) {
      throw const MusicUnavailableException(
        'Allow music access in Settings to play your songs.',
      );
    }
    final songs = filterSongs(await _library.songs(), _filter());
    for (final entry in songs) {
      _uris[entry.song.id] = entry.uri;
      _latest[entry.song.id] = entry.song;
    }
    return songs;
  }

  @override
  Future<List<Song>> librarySongs() async => [
    for (final entry in await _songs()) entry.song,
  ];

  @override
  Future<void> refreshSongs() async {
    await _songs();
    _original = [for (final song in _original) _latest[song.id] ?? song];
    _edits.add(null);
  }

  @override
  Future<void> shuffleAll() async {
    final songs = [for (final entry in await _songs()) entry.song];
    if (songs.isEmpty) {
      throw const MusicUnavailableException('No songs found on this phone.');
    }
    _original = songs;
    _shuffle = true;
    await _start([...songs]..shuffle(Random()), 0);
  }

  @override
  Future<void> playSongs(
    List<Song> songs,
    int index, {
    Duration from = Duration.zero,
  }) async {
    _original = songs;
    if (!_shuffle) return _start(songs, index, from);
    final others = [...songs]..removeAt(index);
    await _start([songs[index], ...others..shuffle()], 0, from);
  }

  AudioSource _source(Song song) {
    return AudioSource.uri(_uris[song.id]!, tag: _latest[song.id] ?? song);
  }

  Future<void> _start(
    List<Song> songs,
    int index, [
    Duration from = Duration.zero,
  ]) async {
    await _player.setAudioSources(
      [for (final song in songs) _source(song)],
      initialIndex: index,
      initialPosition: from,
    );
    _broadcastState();
    await play();
  }

  List<Song> get _queued => [
    for (final source in _player.sequence) _songOf(source),
  ];

  @override
  Future<void> setShuffle(bool shuffle) async {
    _shuffle = shuffle;
    _broadcastState();
    final index = _player.currentIndex;
    if (index == null) return;
    final queued = _queued;
    final upcoming = queued.sublist(index + 1);
    final reordered = shuffle
        ? (upcoming..shuffle())
        : restoreOrder(upcoming, _original, queued[index]);
    // The playing source is untouched, so the sound does not stop.
    await clearUpNext();
    await _player.addAudioSources([
      for (final song in reordered) _source(song),
    ]);
  }

  @override
  Future<void> setRepeat(RepeatMode repeat) async {
    _repeat = repeat;
    await _player.setLoopMode(switch (repeat) {
      RepeatMode.off => LoopMode.off,
      RepeatMode.all => LoopMode.all,
      RepeatMode.one => LoopMode.one,
    });
    _broadcastState();
  }

  @override
  Future<void> skipToIndex(int index) async {
    await _player.seek(Duration.zero, index: index);
    await play();
  }

  @override
  Future<void> moveInQueue(int from, int to) =>
      _player.moveAudioSource(from, to);

  @override
  Future<void> removeFromQueue(int index) => _player.removeAudioSourceAt(index);

  @override
  Future<void> insertInQueue(int index, Song song) => _player.insertAudioSource(
    min(index, _player.sequence.length),
    _source(song),
  );

  @override
  Future<void> clearUpNext() async {
    final start = (_player.currentIndex ?? 0) + 1;
    final length = _player.sequence.length;
    if (length > start) await _player.removeAudioSourceRange(start, length);
  }

  @override
  Future<Uint8List?> artwork(Song song) {
    return _library.artwork(song.id);
  }

  // Not awaited: just_audio's play() completes only when playback stops.
  @override
  Future<void> play() async {
    _gapTimer?.cancel();
    // Play from the home screen widget or a headset with nothing loaded yet.
    if (_player.sequence.isEmpty) {
      try {
        await shuffleAll();
      } catch (_) {
        // No access or no songs: the app says so when it is opened.
      }
      return;
    }
    unawaited(_player.play());
  }

  @override
  Future<void> pause() {
    _gapTimer?.cancel();
    return _player.pause();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  // Index based, so the next button also moves on while repeating one song.
  @override
  Future<void> skipToNext() async {
    final index = _player.currentIndex;
    if (index == null) return;
    if (index + 1 < _player.sequence.length) {
      await _player.seek(Duration.zero, index: index + 1);
    } else if (_repeat != RepeatMode.off) {
      await _player.seek(Duration.zero, index: 0);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    final index = _player.currentIndex;
    if (index == null) return;
    final wraps = index == 0 && _repeat != RepeatMode.off;
    if (_player.position > _restartAfter || (index == 0 && !wraps)) {
      await _player.seek(Duration.zero);
    } else {
      await _player.seek(
        Duration.zero,
        index: wraps ? _player.sequence.length - 1 : index - 1,
      );
    }
  }

  @override
  Future<void> setSpeed(double speed) async {
    await _player.setSpeed(speed);
    _broadcastState();
  }

  @override
  Future<bool> setPitch(double pitch) async {
    try {
      await _player.setPitch(pitch);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> setGapless(bool gapless) async => _gapless = gapless;

  @override
  double get volume => _player.volume;

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Stream<void> get extendRequests => _extendRequests.stream;

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    if (name == _extendAction) _extendRequests.add(null);
  }

  @override
  Future<void> setSleepRemaining(Duration? remaining) async {
    // By the minute, so the notification is not redrawn every second.
    final label = remaining == null
        ? null
        : 'Sleep in ${(remaining.inSeconds / 60).ceil()} min';
    if (label == _sleepLabel) return;
    _sleepLabel = label;
    _publishItem();
    _broadcastState();
  }

  var _artSlot = 0;

  /// The cover for the notification and lock screen, which take a file. Two
  /// names alternate, so the cache does not grow with the library.
  Future<void> _addArtwork(Song song) async {
    final bytes = await _library
        .artwork(song.id)
        .catchError((Object _) => null);
    if (bytes == null || bytes.isEmpty || _item?.id != song.id) return;
    final file = File(
      '${Directory.systemTemp.path}/now_playing_${_artSlot ^= 1}.img',
    );
    await file.writeAsBytes(bytes);
    if (_item?.id != song.id) return;
    _item = _item!.copyWith(artUri: Uri.file(file.path));
    _publishItem();
  }

  void _publishItem() {
    final item = _item;
    final label = _sleepLabel;
    mediaItem.add(
      item == null || label == null
          ? item
          : item.copyWith(artist: '${item.artist} · $label'),
    );
  }

  @override
  bool get hasEqualizer => Platform.isAndroid;

  @override
  Future<EqualizerBands?> equalizerBands() async {
    if (!hasEqualizer) return null;
    final parameters = await _equalizer.parameters;
    return (
      min: parameters.minDecibels,
      max: parameters.maxDecibels,
      frequencies: [for (final band in parameters.bands) band.centerFrequency],
    );
  }

  @override
  Future<void> setEqualizer({
    required bool enabled,
    required List<double> gains,
  }) async {
    if (!hasEqualizer) return;
    await _equalizer.setEnabled(enabled);
    if (gains.isEmpty) return;
    final bands = (await _equalizer.parameters).bands;
    for (var i = 0; i < bands.length && i < gains.length; i++) {
      await bands[i].setGain(gains[i]);
    }
  }

  @override
  Future<void> setLoudness(double gain) async {
    if (!hasEqualizer) return;
    await _loudness.setTargetGain(gain);
    await _loudness.setEnabled(gain > 0);
  }

  // Swiping the app out of the recent apps ends playback and the notification.
  @override
  Future<void> onTaskRemoved() => stop();

  @override
  Future<void> stop() async {
    _gapTimer?.cancel();
    await _player.stop();
    await super.stop();
  }

  // just_audio is gapless by itself; turning that off adds a short pause.
  void _addGapOnAutoAdvance(PositionDiscontinuity discontinuity) {
    if (_gapless ||
        !_player.playing ||
        discontinuity.reason != PositionDiscontinuityReason.autoAdvance) {
      return;
    }
    _player.pause();
    _gapTimer = Timer(_gap, play);
  }

  void _broadcastState() {
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          _player.playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          if (_sleepLabel != null)
            MediaControl.custom(
              androidIcon: 'drawable/ic_add_5',
              label: '+5 min',
              name: _extendAction,
            ),
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (_player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: _player.playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        shuffleMode: _shuffle
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
        repeatMode: switch (_repeat) {
          RepeatMode.off => AudioServiceRepeatMode.none,
          RepeatMode.all => AudioServiceRepeatMode.all,
          RepeatMode.one => AudioServiceRepeatMode.one,
        },
      ),
    );
  }
}
