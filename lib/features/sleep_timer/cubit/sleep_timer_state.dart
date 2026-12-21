import 'package:equatable/equatable.dart';

sealed class SleepTimerState extends Equatable {
  const SleepTimerState();

  /// Time left. Null when off, or when the song's length is unknown.
  Duration? get remaining => null;

  /// Stops when the current song finishes.
  bool get endOfSong => false;

  @override
  List<Object?> get props => [remaining, endOfSong];
}

final class SleepTimerOff extends SleepTimerState {
  const SleepTimerOff();
}

final class SleepTimerRunning extends SleepTimerState {
  const SleepTimerRunning(this.remaining, {this.endOfSong = false});

  @override
  final Duration? remaining;
  @override
  final bool endOfSong;
}

/// The last seconds, with the volume going down.
final class SleepTimerFading extends SleepTimerState {
  const SleepTimerFading(this.remaining, {this.endOfSong = false});

  @override
  final Duration remaining;
  @override
  final bool endOfSong;
}
