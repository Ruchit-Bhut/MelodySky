import 'package:equatable/equatable.dart';

import '../../../core/models/song.dart';

enum LibraryStatus { idle, loading, loaded, failed }

class LibraryState extends Equatable {
  const LibraryState({
    this.status = LibraryStatus.idle,
    this.songs = const [],
    this.errorMessage,
  });

  final LibraryStatus status;
  final List<Song> songs;
  final String? errorMessage;

  /// Songs per folder. Songs without a folder (iOS) are left out.
  Map<String, int> get folders {
    final counts = <String, int>{};
    for (final song in songs) {
      final folder = song.folder;
      if (folder != null) counts[folder] = (counts[folder] ?? 0) + 1;
    }
    return counts;
  }

  LibraryState copyWith({
    LibraryStatus? status,
    List<Song>? songs,
    String? errorMessage,
  }) => LibraryState(
    status: status ?? this.status,
    songs: songs ?? this.songs,
    errorMessage: errorMessage,
  );

  @override
  List<Object?> get props => [status, songs, errorMessage];
}
