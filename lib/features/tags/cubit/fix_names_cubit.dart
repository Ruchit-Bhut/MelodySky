import 'package:flutter_bloc/flutter_bloc.dart';

/// The ids of the checked rows.
class FixNamesCubit extends Cubit<Set<String>> {
  FixNamesCubit(super.initial);

  void toggle(String id) =>
      emit(state.contains(id) ? ({...state}..remove(id)) : {...state, id});

  void selectAll(Iterable<String> ids) => emit(ids.toSet());

  void selectNone() => emit(const {});
}
