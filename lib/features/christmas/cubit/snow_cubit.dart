import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class SnowState extends Equatable {
  const SnowState({this.depth = 0, this.plowing = false});

  /// How much snow sits on the bar: 0 is bare, 1 is the most there is.
  final double depth;

  /// The truck is driving along it.
  final bool plowing;

  @override
  List<Object?> get props => [depth, plowing];
}

/// Snow settles on the bar until it is deep, then the truck clears it and the
/// snow starts again.
// shortcut: the snow follows a clock, not the weather. Upgrade if real weather
// is ever wanted.
class SnowCubit extends Cubit<SnowState> {
  SnowCubit({
    this.fillTime = const Duration(seconds: 60),
    this.plowTime = const Duration(seconds: 8),
  }) : super(const SnowState());

  /// Bare to deep.
  final Duration fillTime;

  /// The truck's drive across.
  final Duration plowTime;

  static const _step = Duration(milliseconds: 100);
  Timer? _timer;

  void start() => _timer ??= Timer.periodic(_step, (_) => tick());

  /// One step of falling snow. The truck comes when it is deep.
  void tick() {
    if (state.plowing) return;
    final depth = state.depth + _step.inMilliseconds / fillTime.inMilliseconds;
    // Adding tenths in floating point can stop just short of 1.
    if (depth < 0.999) {
      emit(SnowState(depth: depth));
    } else {
      emit(const SnowState(depth: 1, plowing: true));
      Timer(plowTime, cleared);
    }
  }

  /// The truck has gone by.
  void cleared() {
    if (!isClosed) emit(const SnowState());
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
