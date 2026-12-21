import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../history/cubit/history_cubit.dart';
import '../../library/cubit/library_cubit.dart';
import '../models/album.dart';

class AlbumsState extends Equatable {
  const AlbumsState({
    this.albums = const [],
    this.sort = AlbumSort.artist,
    this.showAlbums = false,
  });

  final List<Album> albums;
  final AlbumSort sort;

  /// Library shows albums instead of playlists.
  final bool showAlbums;

  AlbumsState copyWith({
    List<Album>? albums,
    AlbumSort? sort,
    bool? showAlbums,
  }) => AlbumsState(
    albums: albums ?? this.albums,
    sort: sort ?? this.sort,
    showAlbums: showAlbums ?? this.showAlbums,
  );

  @override
  List<Object?> get props => [albums, sort, showAlbums];
}

/// The library's albums, grouped again when songs or play counts change.
class AlbumsCubit extends Cubit<AlbumsState> {
  AlbumsCubit(this._library, this._history) : super(const AlbumsState()) {
    _subscriptions = [
      _library.stream.map((s) => s.songs).distinct().listen((_) => _rebuild()),
      _history.stream.map((s) => s.plays).distinct().listen((_) => _rebuild()),
    ];
    _rebuild();
  }

  final LibraryCubit _library;
  final HistoryCubit _history;
  late final List<StreamSubscription<Object?>> _subscriptions;

  void _rebuild([AlbumSort? sort]) => emit(
    state.copyWith(
      sort: sort,
      albums: buildAlbums(
        _library.state.songs,
        _history.state.plays,
        sort ?? state.sort,
      ),
    ),
  );

  void setSort(AlbumSort sort) => _rebuild(sort);

  void setShowAlbums(bool value) => emit(state.copyWith(showAlbums: value));

  @override
  Future<void> close() async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    return super.close();
  }
}
