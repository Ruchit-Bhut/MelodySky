import 'package:equatable/equatable.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

class RecentSearchesState extends Equatable {
  const RecentSearchesState([this.queries = const []]);

  /// Newest first.
  final List<String> queries;

  RecentSearchesState copyWith({List<String>? queries}) =>
      RecentSearchesState(queries ?? this.queries);

  @override
  List<Object?> get props => [queries];
}

class RecentSearchesCubit extends HydratedCubit<RecentSearchesState> {
  RecentSearchesCubit() : super(const RecentSearchesState());

  static const limit = 10;

  void add(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    emit(
      state.copyWith(
        queries: [
          trimmed,
          for (final other in state.queries)
            if (other.toLowerCase() != trimmed.toLowerCase()) other,
        ].take(limit).toList(),
      ),
    );
  }

  void remove(String query) => emit(
    state.copyWith(
      queries: [
        for (final other in state.queries)
          if (other != query) other,
      ],
    ),
  );

  void clearAll() => emit(const RecentSearchesState());

  @override
  RecentSearchesState fromJson(Map<String, dynamic> json) {
    final queries = json['queries'];
    return RecentSearchesState(
      queries is List ? queries.whereType<String>().toList() : const [],
    );
  }

  @override
  Map<String, dynamic> toJson(RecentSearchesState state) => {
    'queries': state.queries,
  };
}
