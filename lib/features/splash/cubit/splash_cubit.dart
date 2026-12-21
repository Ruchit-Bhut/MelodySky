import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../library/cubit/library_cubit.dart';
import '../../library/cubit/library_state.dart';
import 'splash_state.dart';

/// Decides when the intro hands over: when it has played, or been skipped, and
/// the music is loaded.
class SplashCubit extends Cubit<SplashState> {
  SplashCubit(this._library, {required bool intro})
    : super(intro ? const Animating() : const Ready(SplashTarget.direct)) {
    _subscription = _library.stream.listen((_) => _decide());
  }

  /// The intro plays on a cold start only. It is part of the widget tree made
  /// when the process starts, so coming back from the background never shows
  /// it. Opening from a notification, a widget or a shortcut goes straight to
  /// that screen.
  static bool playsIntro({
    required bool enabled,
    required LaunchSource source,
  }) => enabled && source == LaunchSource.normal;

  final LibraryCubit _library;
  late final StreamSubscription<LibraryState> _subscription;
  bool _introOver = false;

  bool get _loaded =>
      _library.state.status == LibraryStatus.loaded ||
      _library.state.status == LibraryStatus.failed;

  /// The timeline ended, or a tap skipped the rest of it.
  void introOver() {
    _introOver = true;
    _decide();
  }

  void _decide() {
    if (!_introOver || state is Ready) return;
    emit(_loaded ? const Ready(SplashTarget.home) : const WaitingForData());
  }

  @override
  Future<void> close() {
    _subscription.cancel();
    return super.close();
  }
}
