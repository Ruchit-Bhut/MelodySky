import 'package:flutter_bloc/flutter_bloc.dart';

import '../../history/data/play_history.dart';
import '../models/wrapped_period.dart';

/// The story Home should announce, or null.
class WrappedBannerCubit extends Cubit<WrappedPeriod?> {
  WrappedBannerCubit(this._history, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now,
      super(null) {
    check();
  }

  final PlayHistory _history;
  final DateTime Function() _now;

  void check() {
    final records = _history.all();
    bool ready(WrappedPeriod period) =>
        !_history.wasSeen(period.id) &&
        records
                .where(
                  (r) =>
                      !r.skipped &&
                      !r.startedAt.isBefore(period.from) &&
                      r.startedAt.isBefore(period.to),
                )
                .length >=
            WrappedPeriod.minPlays;
    final now = _now();
    // The year is the bigger news, so it goes first.
    emit(
      [
        WrappedPeriod.lastYear(now),
        WrappedPeriod.lastMonth(now),
      ].where(ready).firstOrNull,
    );
  }

  Future<void> dismiss(WrappedPeriod period) async {
    await _history.markSeen(period.id);
    check();
  }
}
