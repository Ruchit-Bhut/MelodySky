import '../../../core/models/play_queue.dart';
import '../../../core/models/song.dart';
import '../../settings/cubit/settings_state.dart';

sealed class PlayerEvent {
  const PlayerEvent();
}

final class PlayerStarted extends PlayerEvent {
  const PlayerStarted();
}

final class PlayPauseToggled extends PlayerEvent {
  const PlayPauseToggled();
}

final class ShuffleAllRequested extends PlayerEvent {
  const ShuffleAllRequested();
}

/// Play [songs] as the new queue, starting with the one at [index].
final class SongsPlayRequested extends PlayerEvent {
  const SongsPlayRequested(this.songs, this.index, {this.from = Duration.zero});
  final List<Song> songs;
  final int index;

  /// Where in the first song to start.
  final Duration from;
}

final class PositionUpdated extends PlayerEvent {
  const PositionUpdated(this.position);
  final Duration position;
}

final class SongChanged extends PlayerEvent {
  const SongChanged(this.song);
  final Song? song;
}

final class PlaybackStateChanged extends PlayerEvent {
  const PlaybackStateChanged(this.isPlaying);
  final bool isPlaying;
}

final class QueueChanged extends PlayerEvent {
  const QueueChanged(this.queue);
  final PlayQueue queue;
}

final class ModesChanged extends PlayerEvent {
  const ModesChanged(this.modes);
  final PlayModes modes;
}

final class SeekRequested extends PlayerEvent {
  const SeekRequested(this.position);
  final Duration position;
}

final class NextRequested extends PlayerEvent {
  const NextRequested();
}

final class PreviousRequested extends PlayerEvent {
  const PreviousRequested();
}

final class ShuffleToggled extends PlayerEvent {
  const ShuffleToggled();
}

final class RepeatModeCycled extends PlayerEvent {
  const RepeatModeCycled();
}

// The indexes below are positions in PlayerState.upNext.

final class QueueItemTapped extends PlayerEvent {
  const QueueItemTapped(this.index);
  final int index;
}

/// [newIndex] is where the item ends up, after being taken out.
final class QueueReordered extends PlayerEvent {
  const QueueReordered(this.oldIndex, this.newIndex);
  final int oldIndex;
  final int newIndex;
}

final class QueueItemRemoved extends PlayerEvent {
  const QueueItemRemoved(this.index);
  final int index;
}

/// Undoes a removal.
final class QueueItemRestored extends PlayerEvent {
  const QueueItemRestored(this.index, this.song);
  final int index;
  final Song song;
}

final class QueueCleared extends PlayerEvent {
  const QueueCleared();
}

final class PlayerSettingsChanged extends PlayerEvent {
  const PlayerSettingsChanged(this.settings);
  final SettingsState settings;
}
