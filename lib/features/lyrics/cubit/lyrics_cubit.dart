import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/song.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_state.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../data/lrclib_client.dart';
import '../data/lyrics_repository.dart';
import '../models/lrc_parser.dart';
import 'lyrics_state.dart';

/// The lyrics of whatever is playing, and which line is being sung.
class LyricsCubit extends Cubit<LyricsState> {
  LyricsCubit(PlayerBloc player, this._repository, this._settings)
    : super(const LyricsLoading()) {
    _subscription = player.stream.listen(_onPlayer);
    _song = player.state.currentSong;
    _position = player.state.position;
    _load();
  }

  final LyricsRepository _repository;
  final SettingsCubit _settings;
  late final StreamSubscription<PlayerState> _subscription;
  Song? _song;
  Duration _position = Duration.zero;

  /// Only the newest load may show its result.
  int _request = 0;

  void _onPlayer(PlayerState player) {
    _position = player.position;
    if (player.currentSong?.id != _song?.id) {
      _song = player.currentSong;
      _load();
      return;
    }
    final current = state;
    if (current is! LyricsSynced) return;
    final index = lineIndexAt(current.lines, _position - current.offset);
    if (index != current.index) emit(current.copyWith(index: index));
  }

  Future<void> _load({bool refresh = false}) async {
    final song = _song;
    final request = ++_request;
    if (song == null) return emit(const LyricsNotFound());
    emit(const LyricsLoading());
    LyricsState next;
    try {
      final lyrics = await _repository.load(
        song,
        autoDownload: _settings.state.autoDownloadLyrics,
        wifiOnly: _settings.state.lyricsWifiOnly,
        refresh: refresh,
      );
      next = _stateFor(song, lyrics);
    } catch (error, stackTrace) {
      if (isClosed) return;
      addError(error, stackTrace);
      next = const LyricsError('Could not load lyrics. Check your connection.');
    }
    if (!isClosed && request == _request) emit(next);
  }

  LyricsState _stateFor(Song song, Lyrics? lyrics) {
    if (lyrics == null) return const LyricsNotFound(notDownloaded: true);
    if (lyrics.instrumental) return const LyricsInstrumental();
    final text = lyrics.text;
    if (text == null) return const LyricsNotFound();
    final lines = LrcParser.parse(text);
    if (lines.isEmpty) return LyricsPlain(text);
    final offset = _repository.offset(song.id);
    return LyricsSynced(
      lines,
      offset: offset,
      index: lineIndexAt(lines, _position - offset),
    );
  }

  /// Also used by the Download button and after an error.
  Future<void> refresh() => _load(refresh: true);

  Future<void> remove() async {
    final song = _song;
    if (song == null) return;
    await _repository.remove(song.id);
    await _load();
  }

  /// Keeps a search result for the song it was searched for.
  Future<void> choose(Song song, Lyrics lyrics) async {
    await _repository.choose(song.id, lyrics);
    if (song.id == _song?.id) await _load();
  }

  Future<List<LyricsMatch>> search(String query) => _repository.search(query);

  Future<void> shift(Duration by) async {
    final current = state;
    final song = _song;
    if (current is! LyricsSynced || song == null) return;
    final offset = current.offset + by;
    emit(
      current.copyWith(
        offset: offset,
        index: lineIndexAt(current.lines, _position - offset),
      ),
    );
    await _repository.setOffset(song.id, offset);
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
