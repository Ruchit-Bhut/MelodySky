import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/repositories/music_repository.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../settings/cubit/settings_state.dart';
import 'library_state.dart';

class LibraryCubit extends Cubit<LibraryState> {
  LibraryCubit(this._repository, SettingsCubit settings)
    : super(const LibraryState()) {
    var filter = _filterOf(settings.state);
    _settingsSubscription = settings.stream.listen((next) {
      final changed = _filterOf(next) != filter;
      filter = _filterOf(next);
      // Only an already loaded library needs filtering again.
      if (changed && state.status == LibraryStatus.loaded) load();
    });
  }

  static (Duration, String, String) _filterOf(SettingsState state) => (
    state.minSongDuration,
    state.excludedFolders.join('\n'),
    state.hiddenSongs.join('\n'),
  );

  final MusicRepository _repository;
  late final StreamSubscription<SettingsState> _settingsSubscription;
  Future<void>? _loading;

  /// Scans the phone. Calls made while a scan runs share it.
  Future<void> load() =>
      _loading ??= _load().whenComplete(() => _loading = null);

  /// Reads the songs again without the loading screen, after files were edited.
  Future<void> refresh() async {
    if (state.status != LibraryStatus.loaded) return;
    try {
      final songs = await _repository.librarySongs();
      emit(LibraryState(status: LibraryStatus.loaded, songs: songs));
    } catch (error, stackTrace) {
      // The old list stays; the next scan puts it right.
      addError(error, stackTrace);
    }
  }

  Future<void> _load() async {
    emit(state.copyWith(status: LibraryStatus.loading));
    try {
      final songs = await _repository.librarySongs();
      emit(LibraryState(status: LibraryStatus.loaded, songs: songs));
    } on MusicUnavailableException catch (error) {
      emit(
        state.copyWith(
          status: LibraryStatus.failed,
          errorMessage: error.message,
        ),
      );
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      emit(
        state.copyWith(
          status: LibraryStatus.failed,
          errorMessage: 'Could not read your music.',
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _settingsSubscription.cancel();
    return super.close();
  }
}
