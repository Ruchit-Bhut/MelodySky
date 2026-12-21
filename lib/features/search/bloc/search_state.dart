import 'package:equatable/equatable.dart';

import '../data/search_engine.dart';
import '../data/search_scope.dart';

sealed class SearchState extends Equatable {
  const SearchState(this.scope);

  final SearchScope scope;

  SearchState withScope(SearchScope scope);

  @override
  List<Object?> get props => [scope];
}

/// Nothing typed.
final class SearchIdle extends SearchState {
  const SearchIdle(super.scope, [this.recents = const []]);

  final List<String> recents;

  @override
  SearchIdle withScope(SearchScope scope) => SearchIdle(scope, recents);

  @override
  List<Object?> get props => [scope, recents];
}

final class SearchLoading extends SearchState {
  const SearchLoading(super.scope);

  @override
  SearchLoading withScope(SearchScope scope) => SearchLoading(scope);
}

final class SearchFound extends SearchState {
  const SearchFound(super.scope, this.query, this.all);

  final String query;

  /// Matches of every kind; [results] is what the scope shows.
  final SearchResults all;

  SearchResults get results => all.only(scope);

  @override
  SearchFound withScope(SearchScope scope) => SearchFound(scope, query, all);

  @override
  List<Object?> get props => [scope, query, all];
}

final class SearchNoResults extends SearchState {
  const SearchNoResults(super.scope, this.query);

  final String query;

  @override
  SearchNoResults withScope(SearchScope scope) => SearchNoResults(scope, query);

  @override
  List<Object?> get props => [scope, query];
}
