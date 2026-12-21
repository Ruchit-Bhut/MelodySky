import 'format.dart';

typedef DisplayName = ({String title, String artist});

/// Turns file-like song names into readable ones. For showing only: no file or
/// tag is changed.
abstract final class DisplayNameFormatter {
  static const unknownArtist = 'Unknown artist';

  static final _ignoreCase = <String, RegExp>{};
  static RegExp _re(String pattern) =>
      _ignoreCase[pattern] ??= RegExp(pattern, caseSensitive: false);

  static const _junk =
      r'official\s*(music\s*|lyric\s*|hd\s*)?(video|audio)|lyrics?(\s*video)?'
      r'|full\s*(hd\s*)?(video|audio|song)|(full\s*)?hd|\d{2,3}\s*kbps';
  // A site: something.tld, with or without www.
  static const _site =
      r'(www\.)?[a-z0-9-]+\.(com|in|net|org|info|pk|se|io|co|me|cc|to)\b';

  static DisplayName format({
    required String title,
    String? artist,
    String? folder,
  }) {
    var name = clean(title);
    var by = artist == null || artist == unknownArtist ? '' : clean(artist);
    if (by.isEmpty) {
      // "Artist - Song" in a file name stands in for the missing tag.
      final parts = RegExp(r'^(.+?)\s+[-–—]\s+(.+)$').firstMatch(name);
      if (parts != null) {
        by = parts[1]!;
        name = parts[2]!;
      }
    }
    if (by.isEmpty) {
      by = folder == null ? unknownArtist : clean(folderName(folder));
    }
    return (title: name, artist: by);
  }

  /// [text] without codes, underscores, download-site junk and track numbers.
  static String clean(String text) {
    var s = text.replaceFirst(_re(r'\.(mp3|m4a|flac|wav|ogg|aac)$'), '');
    s = s.replaceAllMapped(
      RegExp(r'%([2-7][0-9A-Fa-f])'),
      (m) => String.fromCharCode(int.parse(m[1]!, radix: 16)),
    );
    // "_28 ... _29" is "( ... )" with the % lost. Only as a pair, so a name
    // that just has a 28 in it is left alone.
    s = s.replaceAllMapped(RegExp(r'_28(.*?)_29'), (m) => ' (${m[1]}) ');
    s = s.replaceAll('_', ' ');
    s = s
        .replaceAll(
          _re(
            '[\\(\\[\\{][^\\)\\]\\}]*($_junk|$_site)[^\\)\\]\\}]*[\\)\\]\\}]',
          ),
          ' ',
        )
        .replaceAll(
          _re(r'\bofficial\s*(music\s*|lyric\s*)?(video|audio)\b'),
          ' ',
        )
        .replaceAll(_re(r'\b\d{2,3}\s*kbps\b'), ' ')
        .replaceAll(_re(_site), ' ');
    s = s.replaceFirst(RegExp(r'^\s*(\d{1,3}\s*[.)\]-]\s+|0\d\s+)'), '');
    // These are words of real titles too, so only a trailing one goes.
    final tail = _re(r'[\s\-–—|]+(lyrics|hd|full song)?\s*$');
    for (var before = ''; before != s;) {
      before = s;
      s = s.replaceFirst(tail, '');
    }
    s = s
        .replaceAll(RegExp(r'[\(\[\{]\s*[\)\]\}]'), ' ')
        .replaceAll(RegExp(r'\(\s+'), '(')
        .replaceAll(RegExp(r'\s+\)'), ')')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceFirst(RegExp(r'^[\s\-–—|]+'), '')
        .trim();
    // Better the raw name than none.
    return s.isEmpty ? text.trim() : s;
  }
}
