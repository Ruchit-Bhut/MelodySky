import 'dart:convert';
import 'dart:io';

import '../../../core/models/song.dart';

/// [text] is LRC or plain. Both null and false means nothing was found.
typedef Lyrics = ({String? text, bool instrumental});

const Lyrics noLyrics = (text: null, instrumental: false);

typedef LyricsMatch = ({
  String title,
  String artist,
  String album,
  Duration duration,
  Lyrics lyrics,
});

typedef HttpGet = Future<({int status, String body})> Function(Uri uri);

/// lrclib.net. Sends only the song's title, artist, album and length.
class LrcLibClient {
  LrcLibClient([this._get = httpGet]);

  final HttpGet _get;

  static const _userAgent = 'MelodySky/1.0';
  static const _tolerance = Duration(seconds: 3);
  static const _unknownArtist = 'Unknown artist';

  static Future<({int status, String body})> httpGet(Uri uri) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 15));
      return (status: response.statusCode, body: body);
    } finally {
      client.close();
    }
  }

  Uri _uri(String path, Map<String, String> query) =>
      Uri.https('lrclib.net', '/api/$path', query);

  /// The exact match, else the closest search result. Null when there is none.
  /// Throws when the server cannot be asked.
  Future<Lyrics?> find(Song song) async {
    // A folder name standing in for the artist would only spoil the search.
    final artist = song.artist == _unknownArtist || song.artistFromFolder
        ? ''
        : song.artist;
    if (artist.isNotEmpty) {
      final response = await _get(
        _uri('get', {
          'track_name': song.title,
          'artist_name': artist,
          'album_name': song.album ?? '',
          'duration': '${song.duration.inSeconds}',
        }),
      );
      if (response.status == 200) {
        final match = _match(jsonDecode(response.body));
        if (match != null) return match.lyrics;
      } else if (response.status >= 500 || response.status == 429) {
        throw HttpException('lrclib answered ${response.status}');
      }
    }

    final close = [
      for (final match in await search('${song.title} $artist'.trim()))
        if ((match.duration - song.duration).abs() <= _tolerance) match,
    ];
    int score(LyricsMatch m) =>
        (m.lyrics.text?.startsWith('[') ?? false ? 0 : 100000) +
        (m.duration - song.duration).inMilliseconds.abs();
    close.sort((a, b) => score(a).compareTo(score(b)));
    return close.firstOrNull?.lyrics;
  }

  Future<List<LyricsMatch>> search(String query) async {
    final response = await _get(_uri('search', {'q': query}));
    if (response.status != 200) {
      throw HttpException('lrclib answered ${response.status}');
    }
    final rows = jsonDecode(response.body);
    return [
      if (rows is List)
        for (final row in rows) ?_match(row),
    ];
  }

  // Null for rows without lyrics or in an unexpected shape.
  static LyricsMatch? _match(Object? row) {
    if (row is! Map) return null;
    String? string(Object? value) =>
        value is String && value.trim().isNotEmpty ? value : null;
    final text = string(row['syncedLyrics']) ?? string(row['plainLyrics']);
    final instrumental = row['instrumental'] == true;
    if (text == null && !instrumental) return null;
    final seconds = row['duration'];
    return (
      title: string(row['trackName']) ?? '',
      artist: string(row['artistName']) ?? '',
      album: string(row['albumName']) ?? '',
      duration: Duration(seconds: seconds is num ? seconds.round() : 0),
      lyrics: (text: text, instrumental: instrumental),
    );
  }
}
