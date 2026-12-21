import 'package:equatable/equatable.dart';

class LyricWord extends Equatable {
  const LyricWord(this.time, this.text);

  final Duration time;

  /// Keeps its trailing space.
  final String text;

  @override
  List<Object?> get props => [time, text];
}

class LyricLine extends Equatable {
  const LyricLine(this.time, this.text, [this.words = const []]);

  final Duration time;
  final String text;

  /// Empty unless the file times each word.
  final List<LyricWord> words;

  @override
  List<Object?> get props => [time, text, words];
}

/// Reads LRC text: [mm:ss.xx] stamps (several per line), the [offset:] tag and
/// enhanced <mm:ss.xx> word stamps.
abstract final class LrcParser {
  static const _time = r'(\d{1,3}):([0-5]?\d)(?:[.:](\d{1,3}))?';
  static final _lineStamp = RegExp('^\\s*\\[$_time\\]');
  static final _wordStamp = RegExp('<$_time>');
  static final _offset = RegExp(r'\[offset:\s*([+-]?\d+)\s*\]');

  static Duration _duration(RegExpMatch m) => Duration(
    minutes: int.parse(m[1]!),
    seconds: int.parse(m[2]!),
    milliseconds: int.parse((m[3] ?? '').padRight(3, '0')),
  );

  /// Lines in time order. Empty when [source] has no time stamps.
  static List<LyricLine> parse(String source) {
    // A positive offset shows the lyrics earlier.
    final offset = Duration(
      milliseconds: int.tryParse(_offset.firstMatch(source)?[1] ?? '') ?? 0,
    );
    Duration shifted(Duration time) {
      final result = time - offset;
      return result.isNegative ? Duration.zero : result;
    }

    final lines = <LyricLine>[];
    for (var rest in source.split('\n')) {
      final times = <Duration>[];
      for (
        var stamp = _lineStamp.firstMatch(rest);
        stamp != null;
        stamp = _lineStamp.firstMatch(rest)
      ) {
        times.add(_duration(stamp));
        rest = rest.substring(stamp.end);
      }
      if (times.isEmpty) continue;

      final stamps = _wordStamp.allMatches(rest).toList();
      final words = <LyricWord>[
        for (final (i, stamp) in stamps.indexed)
          LyricWord(
            _duration(stamp),
            rest.substring(
              stamp.end,
              i + 1 < stamps.length ? stamps[i + 1].start : rest.length,
            ),
          ),
      ]..removeWhere((word) => word.text.trim().isEmpty);
      final text = rest.replaceAll(_wordStamp, '').trim();

      for (final time in times) {
        // A repeated line keeps its word timing relative to each start.
        final shift = time - times.first;
        lines.add(
          LyricLine(shifted(time), text, [
            for (final word in words)
              LyricWord(shifted(word.time + shift), word.text.trimLeft()),
          ]),
        );
      }
    }
    return lines..sort((a, b) => a.time.compareTo(b.time));
  }
}

/// The last line that has started at [position], or -1 before the first.
int lineIndexAt(List<LyricLine> lines, Duration position) {
  var low = 0;
  var high = lines.length;
  while (low < high) {
    final middle = (low + high) ~/ 2;
    if (lines[middle].time <= position) {
      low = middle + 1;
    } else {
      high = middle;
    }
  }
  return low - 1;
}
