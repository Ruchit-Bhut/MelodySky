import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_event.dart';
import '../data/widget_platform.dart';

/// Carries out what is tapped on a home screen widget to open the app. The
/// state counts the times the full player was asked for.
class HomeWidgetCubit extends Cubit<int> {
  HomeWidgetCubit(WidgetPlatform platform, this._player) : super(0) {
    _taps = platform.taps.listen(_onTap, onError: addError);
  }

  final PlayerBloc _player;
  late final StreamSubscription<Uri?> _taps;

  /// melodysky://player, ://shuffle or ://queue/(place in what is next).
  void _onTap(Uri? uri) {
    switch (uri?.host) {
      case 'shuffle':
        _player.add(const ShuffleAllRequested());
      case 'queue':
        final index = int.tryParse(uri!.pathSegments.firstOrNull ?? '');
        if (index != null) _player.add(QueueItemTapped(index));
      case 'player':
        emit(state + 1);
    }
  }

  @override
  Future<void> close() async {
    await _taps.cancel();
    return super.close();
  }
}
