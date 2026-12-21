import 'package:equatable/equatable.dart';

/// Where the app opened from.
enum LaunchSource {
  normal,
  notification,
  widget,
  shortcut;

  static LaunchSource parse(String? name) => values.asNameMap()[name] ?? normal;
}

/// Where the splash hands over to.
enum SplashTarget {
  /// After the intro, to Home.
  home,

  /// No intro: straight to the screen the app was opened for.
  direct,
}

sealed class SplashState extends Equatable {
  const SplashState();

  @override
  List<Object?> get props => [];
}

/// The intro is playing.
final class Animating extends SplashState {
  const Animating();
}

/// The intro is over but the music is not loaded yet.
final class WaitingForData extends SplashState {
  const WaitingForData();
}

final class Ready extends SplashState {
  const Ready(this.target);

  final SplashTarget target;

  @override
  List<Object?> get props => [target];
}
