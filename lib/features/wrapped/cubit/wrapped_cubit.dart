import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/repositories/music_repository.dart';
import '../../history/data/play_history.dart';
import '../../stats/cubit/listening_stats.dart';
import '../models/wrapped_period.dart';

sealed class WrappedState extends Equatable {
  const WrappedState();

  @override
  List<Object?> get props => const [];
}

final class WrappedLoading extends WrappedState {
  const WrappedLoading();
}

final class WrappedTooLittle extends WrappedState {
  const WrappedTooLittle();
}

final class WrappedReady extends WrappedState {
  const WrappedReady(this.stats, {this.artwork});

  final ListeningStats stats;

  /// The top song's cover, when it has one.
  final Uint8List? artwork;

  @override
  List<Object?> get props => [stats, artwork];
}

class WrappedCubit extends Cubit<WrappedState> {
  WrappedCubit(this._repository, this._history, this.period)
    : super(const WrappedLoading());

  final MusicRepository _repository;
  final PlayHistory _history;
  final WrappedPeriod period;

  Future<void> load() async {
    final stats = ListeningStats.of(
      _history.all(),
      now: DateTime.now(),
      from: period.from,
      to: period.to,
    );
    if (stats.plays < WrappedPeriod.minPlays) {
      return emit(const WrappedTooLittle());
    }
    Uint8List? artwork;
    try {
      final top = stats.songs.first.key;
      final song = (await _repository.librarySongs())
          .where((s) => s.id == top)
          .firstOrNull;
      if (song != null) artwork = await _repository.artwork(song);
    } catch (error, stackTrace) {
      // The story still works without a cover.
      if (!isClosed) addError(error, stackTrace);
    }
    if (!isClosed) emit(WrappedReady(stats, artwork: artwork));
  }
}
