import 'package:equatable/equatable.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

import '../../../core/models/song.dart';

class FavoritesState extends Equatable {
  const FavoritesState([this.favoriteIds = const {}]);

  final Set<String> favoriteIds;

  FavoritesState copyWith({Set<String>? favoriteIds}) =>
      FavoritesState(favoriteIds ?? this.favoriteIds);

  @override
  List<Object?> get props => [favoriteIds];
}

class FavoritesCubit extends HydratedCubit<FavoritesState> {
  FavoritesCubit() : super(const FavoritesState());

  bool isFavorite(String id) => state.favoriteIds.contains(id);

  void toggle(Song song) {
    final ids = {...state.favoriteIds};
    if (!ids.remove(song.id)) ids.add(song.id);
    emit(state.copyWith(favoriteIds: ids));
  }

  @override
  FavoritesState fromJson(Map<String, dynamic> json) {
    final ids = json['ids'];
    return FavoritesState(
      ids is List ? ids.whereType<String>().toSet() : const {},
    );
  }

  @override
  Map<String, dynamic> toJson(FavoritesState state) => {
    'ids': state.favoriteIds.toList(),
  };
}
