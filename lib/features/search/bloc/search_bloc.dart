import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rxdart/rxdart.dart';

import '../../../core/models/song.dart';
import '../../playlists/cubit/playlists_cubit.dart';
import '../cubit/recent_searches_cubit.dart';
import '../data/search_engine.dart';
import '../data/search_scope.dart';
import 'search_event.dart';
import 'search_state.dart';

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc({
    required this.recents,
    required this.songs,
    required this.playlists,
    SearchScope scope = SearchScope.all,
  }) : super(SearchIdle(scope, recents.state.queries)) {
    on<QueryChanged>(
      _onQuery,
      // Waits for a pause in typing and drops a search that is still running.
      // Clearing the field needs no wait.
      transformer: (events, mapper) => events
          .debounce(
            (event) => TimerStream<void>(
              null,
              event.query.trim().isEmpty ? Duration.zero : debounce,
            ),
          )
          .switchMap(mapper),
    );
    on<ScopeChanged>((event, emit) => emit(state.withScope(event.scope)));
    on<ResultTapped>((event, emit) {
      recents.add(event.query);
      _refreshIdle(emit);
    });
    on<RecentRemoved>((event, emit) {
      recents.remove(event.query);
      _refreshIdle(emit);
    });
    on<RecentsCleared>((event, emit) {
      recents.clearAll();
      _refreshIdle(emit);
    });
  }

  static const debounce = Duration(milliseconds: 250);

  /// From this many songs the search leaves the UI isolate.
  static const _background = 5000;

  final RecentSearchesCubit recents;

  /// The library and playlists as they are now.
  final List<Song> Function() songs;
  final List<Playlist> Function() playlists;

  void _refreshIdle(Emitter<SearchState> emit) {
    if (state is SearchIdle) {
      emit(SearchIdle(state.scope, recents.state.queries));
    }
  }

  Future<void> _onQuery(QueryChanged event, Emitter<SearchState> emit) async {
    final query = event.query.trim();
    if (query.isEmpty) {
      return emit(SearchIdle(state.scope, recents.state.queries));
    }
    final SearchInput input = (
      songs: songs(),
      playlists: playlists(),
      query: query,
    );
    final SearchResults results;
    if (input.songs.length >= _background) {
      // Old results stay on screen while the next ones are worked out.
      if (state is! SearchFound) emit(SearchLoading(state.scope));
      results = await compute(search, input);
      if (emit.isDone) return;
    } else {
      results = search(input);
    }
    emit(
      results.isEmpty
          ? SearchNoResults(state.scope, query)
          : SearchFound(state.scope, query, results),
    );
  }
}
