import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/player_state.dart';

enum ArmState { rest, movingIn, onRecord, movingOut }

class TurntableState extends Equatable {
  const TurntableState({this.arm = ArmState.rest, this.songId});

  final ArmState arm;

  /// The song the arm is set down for.
  final String? songId;

  TurntableState copyWith({ArmState? arm, String? songId}) =>
      TurntableState(arm: arm ?? this.arm, songId: songId ?? this.songId);

  @override
  List<Object?> get props => [arm, songId];
}

/// Where the tonearm should go, from what the player is doing. The widget moves
/// it there and calls [settled].
class TurntableCubit extends Cubit<TurntableState> {
  TurntableCubit(PlayerState initial, Stream<PlayerState> changes)
    // Opened on a playing song, the arm is already down.
    : super(
        TurntableState(
          arm: _plays(initial) ? ArmState.onRecord : ArmState.rest,
          songId: initial.currentSong?.id,
        ),
      ) {
    _changes = changes.listen(_follow);
  }

  late final StreamSubscription<PlayerState> _changes;

  static bool _plays(PlayerState player) =>
      player.isPlaying && player.currentSong != null;

  void _follow(PlayerState player) {
    final songId = player.currentSong?.id;
    final down =
        state.arm == ArmState.movingIn || state.arm == ArmState.onRecord;
    if (!_plays(player)) {
      emit(
        state.copyWith(songId: songId, arm: down ? ArmState.movingOut : null),
      );
    } else if (!down || songId != state.songId) {
      // Also for a new song: the arm lifts, goes back out and drops again.
      emit(TurntableState(arm: ArmState.movingIn, songId: songId));
    }
  }

  /// The arm has arrived.
  void settled() {
    switch (state.arm) {
      case ArmState.movingIn:
        emit(state.copyWith(arm: ArmState.onRecord));
      case ArmState.movingOut:
        emit(state.copyWith(arm: ArmState.rest));
      case ArmState.rest || ArmState.onRecord:
    }
  }

  @override
  Future<void> close() async {
    await _changes.cancel();
    return super.close();
  }
}
