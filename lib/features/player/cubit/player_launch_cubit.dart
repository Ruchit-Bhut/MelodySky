import 'package:flutter_bloc/flutter_bloc.dart';

/// The tile whose artwork is flying into the player. A null [owner] is the
/// Now Playing button.
typedef PlayerLaunch = ({Object? owner, String? songId});

/// Set while the player opens, so only one artwork on the page is a Hero.
class PlayerLaunchCubit extends Cubit<PlayerLaunch?> {
  PlayerLaunchCubit() : super(null);

  void start(Object? owner, String? songId) =>
      emit((owner: owner, songId: songId));

  void finish() => emit(null);
}
