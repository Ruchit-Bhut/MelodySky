import 'dart:async';

import 'package:clock/clock.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../history/data/play_history.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../models/festival.dart';

class FestivalState extends Equatable {
  const FestivalState([this.festival, this.banner = false]);

  /// The festival on today's date, or null.
  final Festival? festival;

  /// Its first day, and the banner has not been dismissed.
  final bool banner;

  @override
  List<Object?> get props => [festival, banner];
}

/// Today's festival, found again at midnight and when Settings change.
class FestivalCubit extends Cubit<FestivalState> {
  FestivalCubit(this._all, this._settings, this._history)
    : super(const FestivalState()) {
    _settingsSub = _settings.stream
        .map((s) => (s.festivalDecorations, s.disabledFestivals))
        .distinct()
        .listen((_) => _update());
    _update();
  }

  final List<Festival> _all;
  final SettingsCubit _settings;
  final PlayHistory _history;
  late final StreamSubscription<Object?> _settingsSub;
  Timer? _midnight;

  String _key(Festival f) => 'festival:${f.id}:${f.start.toIso8601String()}';

  void _update() {
    final now = clock.now();
    final settings = _settings.state;
    final festival = settings.festivalDecorations
        ? Festival.on(_all, now, disabled: settings.disabledFestivals.toSet())
        : null;
    emit(
      FestivalState(
        festival,
        festival != null &&
            now.year == festival.start.year &&
            now.month == festival.start.month &&
            now.day == festival.start.day &&
            !_history.wasSeen(_key(festival)),
      ),
    );
    _midnight?.cancel();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), _update);
  }

  Future<void> dismissBanner() async {
    final festival = state.festival;
    if (festival == null) return;
    await _history.markSeen(_key(festival));
    emit(FestivalState(festival));
  }

  @override
  Future<void> close() async {
    _midnight?.cancel();
    await _settingsSub.cancel();
    return super.close();
  }
}
