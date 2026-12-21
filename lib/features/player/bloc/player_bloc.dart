import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/play_queue.dart';
import '../../../core/models/song.dart';
import '../../../core/repositories/music_repository.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../settings/cubit/settings_state.dart';
import 'player_event.dart';
import 'player_state.dart';

class PlayerBloc extends Bloc<PlayerEvent, PlayerState> {
  PlayerBloc(this._repository, this._settings) : super(const PlayerState()) {
    on<PlayerStarted>(_onStarted);
    on<PlayerSettingsChanged>(_onSettingsChanged);
    on<PlayPauseToggled>(_onPlayPause);
    on<ShuffleAllRequested>(
      (_, emit) => _startMusic(_repository.shuffleAll, emit),
    );
    on<SongsPlayRequested>(_onSongsPlay);
    on<PositionUpdated>(
      (event, emit) => emit(state.copyWith(position: event.position)),
    );
    on<PlaybackStateChanged>(
      (event, emit) => emit(state.copyWith(isPlaying: event.isPlaying)),
    );
    on<SongChanged>(_onSongChanged);
    on<QueueChanged>(
      (event, emit) => emit(
        state.copyWith(
          queue: event.queue.songs,
          currentIndex: event.queue.index,
        ),
      ),
    );
    on<ModesChanged>(
      (event, emit) => emit(
        state.copyWith(
          shuffleEnabled: event.modes.shuffle,
          repeatMode: event.modes.repeat,
        ),
      ),
    );
    on<SeekRequested>(_onSeek);
    on<NextRequested>((_, _) => _repository.skipToNext());
    on<PreviousRequested>((_, _) => _repository.skipToPrevious());
    on<ShuffleToggled>((_, _) => _repository.setShuffle(!state.shuffleEnabled));
    on<RepeatModeCycled>(
      (_, _) => _repository.setRepeat(
        RepeatMode.values[(state.repeatMode.index + 1) %
            RepeatMode.values.length],
      ),
    );
    on<QueueItemTapped>(_onItemTapped);
    on<QueueReordered>(_onReordered);
    on<QueueItemRemoved>(_onItemRemoved);
    on<QueueItemRestored>(_onItemRestored);
    on<QueueCleared>(_onCleared);
  }

  static const _positionInterval = Duration(milliseconds: 250);

  final MusicRepository _repository;
  final SettingsCubit _settings;
  SettingsState? _applied;
  final _subscriptions = <StreamSubscription<Object?>>[];
  final _sinceLastPosition = Stopwatch();
  bool _isStarting = false;
  // shortcut: keeps every cover in memory; add an LRU limit for big libraries.
  final _artworkCache = <String, Future<Uint8List?>>{};

  final _loadedArtwork = <String, Uint8List?>{};

  /// A cover that has already been loaded, so it can be drawn at once.
  Uint8List? loadedArtwork(Song song) => _loadedArtwork[_artworkKey(song)];

  /// A song's cover, loaded once. Null when it has none.
  Future<Uint8List?> loadArtwork(Song song) =>
      _artworkCache[_artworkKey(song)] ??= _fetchArtwork(song);

  // An edited file has a new time, so its cover is read again.
  String _artworkKey(Song song) => '${song.id}:${song.modified}';

  Future<Uint8List?> _fetchArtwork(Song song) async {
    try {
      return _loadedArtwork[_artworkKey(song)] = await _repository.artwork(
        song,
      );
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      return null;
    }
  }

  void _onStarted(PlayerStarted event, Emitter<PlayerState> emit) {
    if (_subscriptions.isNotEmpty) return;
    _subscriptions.addAll([
      _repository.currentSong.listen(
        (song) => add(SongChanged(song)),
        onError: addError,
      ),
      _repository.isPlaying.listen(
        (playing) => add(PlaybackStateChanged(playing)),
        onError: addError,
      ),
      _repository.position.listen(_onPosition, onError: addError),
      _repository.playQueue.listen(
        (queue) => add(QueueChanged(queue)),
        onError: addError,
      ),
      _repository.playModes.listen(
        (modes) => add(ModesChanged(modes)),
        onError: addError,
      ),
      _settings.stream.listen(
        (settings) => add(PlayerSettingsChanged(settings)),
      ),
    ]);
    // The stream only reports changes, so apply the saved values now.
    add(PlayerSettingsChanged(_settings.state));
  }

  Future<void> _onSettingsChanged(
    PlayerSettingsChanged event,
    Emitter<PlayerState> emit,
  ) async {
    final previous = _applied;
    final next = _applied = event.settings;
    if (previous?.gaplessPlayback != next.gaplessPlayback) {
      await _repository.setGapless(next.gaplessPlayback);
    }
    if (previous?.playbackSpeed != next.playbackSpeed) {
      await _repository.setSpeed(next.playbackSpeed);
    }
  }

  Future<void> _onSeek(SeekRequested event, Emitter<PlayerState> emit) async {
    // Shown at once, so the ring does not jump back while seeking.
    emit(state.copyWith(position: event.position));
    await _repository.seek(event.position);
  }

  void _onPosition(Duration position) {
    // While paused, updates come from seeking, so none are dropped.
    if (state.isPlaying &&
        _sinceLastPosition.isRunning &&
        _sinceLastPosition.elapsed < _positionInterval) {
      return;
    }
    _sinceLastPosition
      ..reset()
      ..start();
    add(PositionUpdated(position));
  }

  Future<void> _startMusic(
    Future<void> Function() start,
    Emitter<PlayerState> emit,
  ) async {
    // A second tap while the permission dialog is open is ignored.
    if (_isStarting) return;
    _isStarting = true;
    // Cleared first, so the same message is reported again on a retry.
    if (state.errorMessage != null) emit(state.copyWith());
    try {
      await start();
    } on MusicUnavailableException catch (error) {
      emit(state.copyWith(errorMessage: error.message));
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      emit(state.copyWith(errorMessage: 'Could not play your music.'));
    } finally {
      _isStarting = false;
    }
  }

  Future<void> _onSongsPlay(
    SongsPlayRequested event,
    Emitter<PlayerState> emit,
  ) async {
    if (_isStarting) return;
    final before = state.currentSong;
    // Shown before the audio is ready, so the player opens on this song
    // instead of changing to it half way.
    add(SongChanged(event.songs[event.index]));
    await _startMusic(
      () => _repository.playSongs(event.songs, event.index, from: event.from),
      emit,
    );
    if (state.errorMessage != null) add(SongChanged(before));
  }

  Future<void> _onPlayPause(
    PlayPauseToggled event,
    Emitter<PlayerState> emit,
  ) async {
    if (state.currentSong == null) return;
    await (state.isPlaying ? _repository.pause() : _repository.play());
  }

  Future<void> _onSongChanged(
    SongChanged event,
    Emitter<PlayerState> emit,
  ) async {
    final song = event.song;
    if (song == state.currentSong) return;
    // The same song again has been edited: it plays on from where it is.
    final edited = song != null && song.id == state.currentSong?.id;
    emit(
      edited
          ? state.copyWith(currentSong: () => song)
          : state.copyWith(
              currentSong: () => song,
              position: Duration.zero,
              duration: song?.duration ?? Duration.zero,
              // At once if the list already showed this cover.
              artwork: () => song == null ? null : loadedArtwork(song),
            ),
    );
    if (song == null) return;

    final artwork = await loadArtwork(song);
    // The song may have changed while the cover was loading.
    if (state.currentSong == song) {
      emit(state.copyWith(artwork: () => artwork));
    }
  }

  int _queueIndex(int upNextIndex) => state.currentIndex + 1 + upNextIndex;

  bool _isUpNext(int index) => index >= 0 && index < state.upNext.length;

  Future<void> _onItemTapped(
    QueueItemTapped event,
    Emitter<PlayerState> emit,
  ) async {
    if (_isUpNext(event.index)) {
      await _repository.skipToIndex(_queueIndex(event.index));
    }
  }

  // The list changes here first, so rows never flash back to the old order.
  Future<void> _onReordered(
    QueueReordered event,
    Emitter<PlayerState> emit,
  ) async {
    if (!_isUpNext(event.oldIndex) || !_isUpNext(event.newIndex)) return;
    final from = _queueIndex(event.oldIndex);
    final to = _queueIndex(event.newIndex);
    final queue = [...state.queue];
    queue.insert(to, queue.removeAt(from));
    emit(state.copyWith(queue: queue));
    await _repository.moveInQueue(from, to);
  }

  Future<void> _onItemRemoved(
    QueueItemRemoved event,
    Emitter<PlayerState> emit,
  ) async {
    if (!_isUpNext(event.index)) return;
    final index = _queueIndex(event.index);
    emit(state.copyWith(queue: [...state.queue]..removeAt(index)));
    await _repository.removeFromQueue(index);
  }

  Future<void> _onItemRestored(
    QueueItemRestored event,
    Emitter<PlayerState> emit,
  ) async {
    if (state.queue.isEmpty) return;
    final index = _queueIndex(event.index).clamp(0, state.queue.length);
    emit(state.copyWith(queue: [...state.queue]..insert(index, event.song)));
    await _repository.insertInQueue(index, event.song);
  }

  Future<void> _onCleared(QueueCleared event, Emitter<PlayerState> emit) async {
    if (state.upNext.isEmpty) return;
    emit(state.copyWith(queue: state.queue.sublist(0, state.currentIndex + 1)));
    await _repository.clearUpNext();
  }

  @override
  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    return super.close();
  }
}
