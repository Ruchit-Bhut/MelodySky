import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../../../core/models/play_queue.dart';
import '../../../core/models/song.dart';

class PlayerState extends Equatable {
  const PlayerState({
    this.currentSong,
    this.isPlaying = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.artwork,
    this.queue = const [],
    this.currentIndex = 0,
    this.shuffleEnabled = false,
    this.repeatMode = RepeatMode.off,
    this.errorMessage,
  });

  final Song? currentSong;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final Uint8List? artwork;

  /// In playing order.
  final List<Song> queue;
  final int currentIndex;
  final bool shuffleEnabled;
  final RepeatMode repeatMode;

  /// Why music could not start. Any later state clears it.
  final String? errorMessage;

  List<Song> get upNext => currentIndex + 1 < queue.length
      ? queue.sublist(currentIndex + 1)
      : const [];

  double get progress => duration.inMilliseconds == 0
      ? 0
      : (position.inMilliseconds / duration.inMilliseconds)
            .clamp(0, 1)
            .toDouble();

  // The song and its cover can become null, so they are passed as functions.
  PlayerState copyWith({
    Song? Function()? currentSong,
    bool? isPlaying,
    Duration? position,
    Duration? duration,
    Uint8List? Function()? artwork,
    List<Song>? queue,
    int? currentIndex,
    bool? shuffleEnabled,
    RepeatMode? repeatMode,
    String? errorMessage,
  }) => PlayerState(
    currentSong: currentSong == null ? this.currentSong : currentSong(),
    isPlaying: isPlaying ?? this.isPlaying,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    artwork: artwork == null ? this.artwork : artwork(),
    queue: queue ?? this.queue,
    currentIndex: currentIndex ?? this.currentIndex,
    shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
    repeatMode: repeatMode ?? this.repeatMode,
    errorMessage: errorMessage,
  );

  @override
  List<Object?> get props => [
    currentSong,
    isPlaying,
    position,
    duration,
    artwork,
    queue,
    currentIndex,
    shuffleEnabled,
    repeatMode,
    errorMessage,
  ];
}
