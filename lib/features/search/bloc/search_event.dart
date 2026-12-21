import 'package:equatable/equatable.dart';

import '../data/search_scope.dart';

sealed class SearchEvent extends Equatable {
  const SearchEvent();

  @override
  List<Object?> get props => [];
}

/// The text changed, or the library under it did.
final class QueryChanged extends SearchEvent {
  const QueryChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class ScopeChanged extends SearchEvent {
  const ScopeChanged(this.scope);

  final SearchScope scope;

  @override
  List<Object?> get props => [scope];
}

/// A result was opened, or the keyboard's search key pressed.
final class ResultTapped extends SearchEvent {
  const ResultTapped(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class RecentRemoved extends SearchEvent {
  const RecentRemoved(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class RecentsCleared extends SearchEvent {
  const RecentsCleared();
}
