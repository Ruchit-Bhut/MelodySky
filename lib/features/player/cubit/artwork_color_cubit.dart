import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/player_bloc.dart';

/// The main colour of the current cover, or null without one.
class ArtworkColorCubit extends Cubit<Color?> {
  ArtworkColorCubit(PlayerBloc player) : super(null) {
    _load(player.state.artwork);
    _subscription = player.stream
        .map((state) => state.artwork)
        .distinct(identical)
        .listen(_load);
  }

  late final StreamSubscription<Uint8List?> _subscription;
  Object? _request;

  Future<void> _load(Uint8List? artwork) async {
    final request = _request = Object();
    Color? color;
    if (artwork != null) {
      try {
        final scheme = await ColorScheme.fromImageProvider(
          // Small is enough to find a main colour, and quick.
          provider: ResizeImage(MemoryImage(artwork), width: 64),
          brightness: Brightness.dark,
        );
        color = scheme.primary;
      } catch (_) {
        // A cover that cannot be read gives the usual background.
      }
    }
    // A newer song may have asked meanwhile.
    if (!isClosed && request == _request) emit(color);
  }

  @override
  Future<void> close() {
    _subscription.cancel();
    return super.close();
  }
}
