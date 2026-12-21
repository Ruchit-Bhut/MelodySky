import 'dart:async';

import 'package:clock/clock.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/time_phase.dart';

class TimeOfDayState extends Equatable {
  const TimeOfDayState(this.phase, {this.crossfade = false});

  final TimePhase phase;

  /// The phase changed while the app was open: the lights fade over a minute.
  final bool crossfade;

  @override
  List<Object?> get props => [phase, crossfade];
}

/// The phase of the day, changed by one timer set for the next change.
class TimeOfDayCubit extends Cubit<TimeOfDayState> {
  TimeOfDayCubit() : super(TimeOfDayState(TimePhase.at(clock.now()))) {
    _schedule();
  }

  static const fade = Duration(seconds: 60);

  Timer? _next;
  Timer? _settle;

  void _schedule() {
    final now = clock.now();
    _next = Timer(TimePhase.nextChange(now).difference(now), () {
      emit(TimeOfDayState(TimePhase.at(clock.now()), crossfade: true));
      _settle = Timer(fade, () => emit(TimeOfDayState(state.phase)));
      _schedule();
    });
  }

  @override
  Future<void> close() {
    _next?.cancel();
    _settle?.cancel();
    return super.close();
  }
}
