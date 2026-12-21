import 'package:equatable/equatable.dart';

import '../models/lrc_parser.dart';

sealed class LyricsState extends Equatable {
  const LyricsState();

  @override
  List<Object?> get props => const [];
}

final class LyricsLoading extends LyricsState {
  const LyricsLoading();
}

final class LyricsSynced extends LyricsState {
  const LyricsSynced(
    this.lines, {
    this.index = -1,
    this.offset = Duration.zero,
  });

  final List<LyricLine> lines;

  /// The line being sung, or -1 before the first one.
  final int index;

  /// Added to every line's time. Positive shows the lyrics later.
  final Duration offset;

  LyricsSynced copyWith({int? index, Duration? offset}) => LyricsSynced(
    lines,
    index: index ?? this.index,
    offset: offset ?? this.offset,
  );

  @override
  List<Object?> get props => [lines, index, offset];
}

final class LyricsPlain extends LyricsState {
  const LyricsPlain(this.text);

  final String text;

  @override
  List<Object?> get props => [text];
}

final class LyricsInstrumental extends LyricsState {
  const LyricsInstrumental();
}

final class LyricsNotFound extends LyricsState {
  const LyricsNotFound({this.notDownloaded = false});

  /// Nothing was asked, because downloading is off or waits for Wi-Fi.
  final bool notDownloaded;

  @override
  List<Object?> get props => [notDownloaded];
}

final class LyricsError extends LyricsState {
  const LyricsError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
