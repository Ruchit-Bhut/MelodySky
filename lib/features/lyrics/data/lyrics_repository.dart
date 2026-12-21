import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:clock/clock.dart';
import 'package:hive_ce/hive.dart';

import '../../../core/models/song.dart';
import 'lrclib_client.dart';

/// Finds a song's lyrics: the .lrc beside it, its tags, then lrclib.net.
/// What tags and the server say is kept in [box], "not found" included.
class LyricsRepository {
  LyricsRepository({
    required this.box,
    required this.client,
    required this.isOnWifi,
    this.embedded = readTagLyrics,
  });

  final Box<dynamic> box;
  final LrcLibClient client;
  final Future<bool> Function() isOnWifi;
  final Future<String?> Function(Song song) embedded;

  /// A "not found" is asked about again after this long.
  static const recheckAfter = Duration(days: 7);

  static Future<String?> readTagLyrics(Song song) async {
    final path = song.path;
    if (path == null) return null;
    try {
      return await Isolate.run(() => readMetadata(File(path)).lyrics);
    } catch (_) {
      // An unreadable or unsupported file simply has no tag lyrics.
      return null;
    }
  }

  /// song.mp3 → song.lrc. Null when missing or Android will not let us read it.
  static Future<String?> readSidecar(Song song) async {
    final path = song.path;
    if (path == null) return null;
    try {
      final file = File('${path.replaceFirst(RegExp(r'\.[^./]*$'), '')}.lrc');
      final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
      final clean = text.replaceFirst('﻿', '').trim();
      return clean.isEmpty ? null : clean;
    } on FileSystemException {
      return null;
    }
  }

  /// Null means nothing is saved and downloading was not allowed.
  /// [refresh] always asks again; what was saved stays until that succeeds.
  Future<Lyrics?> load(
    Song song, {
    required bool autoDownload,
    required bool wifiOnly,
    bool refresh = false,
  }) async {
    final saved = refresh ? null : box.get(song.id);
    // Chosen by the user, or removed by them: beats the files.
    if (saved is Map && saved['pinned'] == true) return _read(saved);

    final sidecar = await readSidecar(song);
    if (sidecar != null) {
      // The file wins again, so an earlier choice must not come back later.
      if (refresh) await box.delete(song.id);
      return (text: sidecar, instrumental: false);
    }
    if (saved is Map && !_stale(saved)) return _read(saved);

    final tag = (await embedded(song))?.trim();
    if (tag != null && tag.isNotEmpty) {
      return _save(song.id, (text: tag, instrumental: false));
    }
    if (!refresh && (!autoDownload || wifiOnly && !await isOnWifi())) {
      return saved is Map ? _read(saved) : null;
    }
    try {
      return await _save(song.id, await client.find(song) ?? noLyrics);
    } catch (_) {
      // Offline at the weekly re-check: it is still "not found".
      if (saved is Map) return _read(saved);
      rethrow;
    }
  }

  bool _stale(Map<dynamic, dynamic> saved) {
    if (saved['text'] != null || saved['instrumental'] == true) return false;
    final at = saved['at'];
    return at is! int ||
        clock.now().millisecondsSinceEpoch - at >= recheckAfter.inMilliseconds;
  }

  Lyrics _read(Map<dynamic, dynamic> saved) => (
    text: saved['text'] as String?,
    instrumental: saved['instrumental'] == true,
  );

  Future<Lyrics> _save(String id, Lyrics lyrics, {bool pinned = false}) async {
    await box.put(id, {
      'text': lyrics.text,
      'instrumental': lyrics.instrumental,
      'pinned': pinned,
      'at': clock.now().millisecondsSinceEpoch,
    });
    return lyrics;
  }

  Future<void> choose(String songId, Lyrics lyrics) =>
      _save(songId, lyrics, pinned: true);

  /// Hides the lyrics until refreshed. The user's files are not touched.
  Future<void> remove(String songId) => choose(songId, noLyrics);

  Future<List<LyricsMatch>> search(String query) => client.search(query);

  Duration offset(String songId) {
    final value = box.get('offset:$songId');
    return Duration(milliseconds: value is int ? value : 0);
  }

  Future<void> setOffset(String songId, Duration offset) =>
      box.put('offset:$songId', offset.inMilliseconds);
}
