import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../history/data/play_history.dart';
import '../../library/cubit/library_cubit.dart';
import '../../memories/cubit/memories_cubit.dart';
import '../models/on_this_day.dart';

/// Home's "On this day", found again when the library or the memories change.
class OnThisDayCubit extends Cubit<OnThisDay> {
  OnThisDayCubit(this._history, this._library, this._memories)
    : super(const OnThisDay()) {
    _subscriptions = [
      _library.stream.map((s) => s.songs).distinct().listen((_) => _update()),
      _memories.stream.listen((_) => _update()),
    ];
    _update();
  }

  final PlayHistory _history;
  final LibraryCubit _library;
  final MemoriesCubit _memories;
  late final List<StreamSubscription<Object?>> _subscriptions;

  void _update() => emit(
    onThisDay(
      records: _history.all(),
      songs: {for (final s in _library.state.songs) s.id: s},
      memories: _memories.state.memories,
      now: clock.now(),
    ),
  );

  @override
  Future<void> close() async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    return super.close();
  }
}
