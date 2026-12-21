import 'package:flutter_bloc/flutter_bloc.dart';

/// Whether the player shows lyrics in place of the record.
class LyricsModeCubit extends Cubit<bool> {
  LyricsModeCubit() : super(false);

  void toggle() => emit(!state);

  void hide() => emit(false);
}
