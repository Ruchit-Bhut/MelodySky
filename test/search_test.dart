import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/playlists/cubit/playlists_cubit.dart';
import 'package:melodysky/features/search/bloc/search_bloc.dart';
import 'package:melodysky/features/search/bloc/search_event.dart';
import 'package:melodysky/features/search/bloc/search_state.dart';
import 'package:melodysky/features/search/cubit/recent_searches_cubit.dart';
import 'package:melodysky/features/search/data/search_engine.dart';
import 'package:melodysky/features/search/data/search_scope.dart';

import 'memory_storage.dart';

Song _song(String id, String title, String artist, {String? folder}) => Song(
  id: id,
  title: title,
  artist: artist,
  duration: const Duration(minutes: 3),
  folder: folder,
);

final _songs = [
  _song('1', 'Tum Hi Ho', 'Arijit Singh', folder: '/m/Hindi'),
  _song('2', 'Autumn', 'Someone'),
  _song('3', 'My Tum', 'Other'),
  _song('4', 'Tumse', 'Other'),
  _song('5', 'Déjà Vu', 'Beyoncé'),
];

List<String> _titles(String query) => [
  for (final song in search((
    songs: _songs,
    playlists: const [],
    query: query,
  )).songs)
    song.title,
];

SearchBloc _bloc() => SearchBloc(
  recents: RecentSearchesCubit(),
  songs: () => _songs,
  playlists: () => const [Playlist(id: 'p', name: 'Tum mix')],
);

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  test('start of name, then word start, then anywhere', () {
    expect(_titles('tum'), ['Tum Hi Ho', 'Tumse', 'My Tum', 'Autumn']);
  });

  test('words match apart, across fields, without accents', () {
    expect(_titles('arijit tum'), ['Tum Hi Ho']);
    expect(_titles('deja beyonce'), ['Déjà Vu']);
    expect(_titles('hindi'), ['Tum Hi Ho']);
    expect(_titles('zzz'), isEmpty);
  });

  test('a scope keeps only its own section', () {
    final all = search((
      songs: _songs,
      playlists: const [Playlist(id: 'p', name: 'Tum mix')],
      query: 'tum',
    ));
    expect(all.top, _songs[0]);
    final lists = all.only(SearchScope.playlists);
    expect(lists.songs, isEmpty);
    expect(lists.top, isNull);
    expect(lists.playlists.single.name, 'Tum mix');
    expect(all.only(SearchScope.folders).isEmpty, isTrue);
  });

  blocTest<SearchBloc, SearchState>(
    'only the last of quick keystrokes is searched',
    build: _bloc,
    act: (bloc) => bloc
      ..add(const QueryChanged('t'))
      ..add(const QueryChanged('tu'))
      ..add(const QueryChanged('arijit')),
    wait: const Duration(milliseconds: 400),
    expect: () => [
      isA<SearchFound>().having((s) => s.query, 'query', 'arijit'),
    ],
  );

  blocTest<SearchBloc, SearchState>(
    'nothing is searched before the pause; no match says so',
    build: _bloc,
    act: (bloc) async {
      bloc.add(const QueryChanged('zzz'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(bloc.state, isA<SearchIdle>());
    },
    wait: const Duration(milliseconds: 400),
    expect: () => const [SearchNoResults(SearchScope.all, 'zzz')],
  );

  blocTest<SearchBloc, SearchState>(
    'recents are saved on a tap, newest first, and can be removed',
    build: _bloc,
    act: (bloc) => bloc
      ..add(const ResultTapped('tum'))
      ..add(const ResultTapped('deja'))
      ..add(const ResultTapped('TUM'))
      ..add(const RecentRemoved('deja'))
      ..add(const RecentsCleared()),
    expect: () => const [
      SearchIdle(SearchScope.all, ['tum']),
      SearchIdle(SearchScope.all, ['deja', 'tum']),
      SearchIdle(SearchScope.all, ['TUM', 'deja']),
      SearchIdle(SearchScope.all, ['TUM']),
      SearchIdle(SearchScope.all),
    ],
  );

  test('recents keep ten and survive a restart', () {
    final cubit = RecentSearchesCubit();
    for (var i = 0; i < 12; i++) {
      cubit.add('q$i');
    }
    expect(cubit.state.queries, hasLength(10));
    expect(RecentSearchesCubit().state.queries.first, 'q11');
  });
}
