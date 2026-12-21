import 'package:equatable/equatable.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

class Playlist extends Equatable {
  const Playlist({
    required this.id,
    required this.name,
    this.songIds = const [],
  });

  final String id;
  final String name;

  /// In the order they were added.
  final List<String> songIds;

  Playlist copyWith({String? name, List<String>? songIds}) => Playlist(
    id: id,
    name: name ?? this.name,
    songIds: songIds ?? this.songIds,
  );

  @override
  List<Object?> get props => [id, name, songIds];
}

class PlaylistsState extends Equatable {
  const PlaylistsState([this.playlists = const []]);

  final List<Playlist> playlists;

  Playlist? byId(String id) {
    for (final playlist in playlists) {
      if (playlist.id == id) return playlist;
    }
    return null;
  }

  PlaylistsState copyWith({List<Playlist>? playlists}) =>
      PlaylistsState(playlists ?? this.playlists);

  @override
  List<Object?> get props => [playlists];
}

class PlaylistsCubit extends HydratedCubit<PlaylistsState> {
  PlaylistsCubit() : super(const PlaylistsState());

  /// Returns the new id, or null when the name is blank.
  String? create(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    var number = DateTime.now().microsecondsSinceEpoch;
    while (state.byId('$number') != null) {
      number++;
    }
    final playlist = Playlist(id: '$number', name: trimmed);
    emit(state.copyWith(playlists: [...state.playlists, playlist]));
    return playlist.id;
  }

  void delete(String id) => emit(
    state.copyWith(
      playlists: [
        for (final playlist in state.playlists)
          if (playlist.id != id) playlist,
      ],
    ),
  );

  /// False when the song was already there.
  bool addSong(String id, String songId) {
    final playlist = state.byId(id);
    if (playlist == null || playlist.songIds.contains(songId)) return false;
    _replace(playlist.copyWith(songIds: [...playlist.songIds, songId]));
    return true;
  }

  void removeSong(String id, String songId) {
    final playlist = state.byId(id);
    if (playlist == null) return;
    _replace(
      playlist.copyWith(
        songIds: [
          for (final other in playlist.songIds)
            if (other != songId) other,
        ],
      ),
    );
  }

  void _replace(Playlist changed) => emit(
    state.copyWith(
      playlists: [
        for (final playlist in state.playlists)
          playlist.id == changed.id ? changed : playlist,
      ],
    ),
  );

  @override
  PlaylistsState fromJson(Map<String, dynamic> json) {
    final rows = json['playlists'];
    return PlaylistsState([
      if (rows is List)
        for (final row in rows)
          if (row case {
            'id': final String id,
            'name': final String name,
            'songs': final List<dynamic> songs,
          })
            Playlist(
              id: id,
              name: name,
              songIds: songs.whereType<String>().toList(),
            ),
    ]);
  }

  @override
  Map<String, dynamic> toJson(PlaylistsState state) => {
    'playlists': [
      for (final p in state.playlists)
        {'id': p.id, 'name': p.name, 'songs': p.songIds},
    ],
  };
}
