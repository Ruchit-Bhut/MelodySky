import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class SeekDragState extends Equatable {
  const SeekDragState({
    this.isDragging = false,
    this.dragPosition = Duration.zero,
  });

  final bool isDragging;
  final Duration dragPosition;

  SeekDragState copyWith({bool? isDragging, Duration? dragPosition}) =>
      SeekDragState(
        isDragging: isDragging ?? this.isDragging,
        dragPosition: dragPosition ?? this.dragPosition,
      );

  @override
  List<Object?> get props => [isDragging, dragPosition];
}

/// Holds a ring drag, so the player only hears about the final position.
class SeekDragCubit extends Cubit<SeekDragState> {
  SeekDragCubit() : super(const SeekDragState());

  void start(Duration position) =>
      emit(SeekDragState(isDragging: true, dragPosition: position));

  void update(Duration position) {
    if (state.isDragging) emit(state.copyWith(dragPosition: position));
  }

  /// Returns where to seek to, or null when nothing was being dragged.
  Duration? end() {
    if (!state.isDragging) return null;
    final target = state.dragPosition;
    emit(state.copyWith(isDragging: false));
    return target;
  }
}
