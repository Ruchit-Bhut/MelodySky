import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce/hive.dart';

import '../../../core/models/song.dart';

/// TagLib's tag names to their values. When writing, an empty list removes one.
typedef TagMap = Map<String, List<String>>;

/// The tags of one file.
class SongTags extends Equatable {
  const SongTags({this.fields = const {}, this.art});

  final TagMap fields;
  final Uint8List? art;

  @override
  List<Object?> get props => [fields, art];
}

/// One file before a batch changed it.
typedef UndoEntry = ({String id, String path, TagMap fields, Uint8List? art});

/// Tags inside the files, read and written by Tags.kt. Android only.
class TagRepository {
  /// [undo] keeps what the last batch replaced.
  const TagRepository([this._undo]);

  static const _channel = MethodChannel('melodysky/tags');
  static const _formats = {'mp3', 'm4a', 'mp4', 'flac', 'ogg', 'opus'};

  /// Android asks about at most this many files at once.
  static const _perRequest = 2000;

  final Box<dynamic>? _undo;

  static bool supports(Song song) =>
      _formats.contains(song.path?.split('.').last.toLowerCase());

  /// Asks to change these files. False when the user says no.
  Future<bool> requestAccess(List<String> ids) async {
    for (var from = 0; from < ids.length; from += _perRequest) {
      final granted = await _channel.invokeMethod<bool>(
        'requestAccess',
        ids.skip(from).take(_perRequest).toList(),
      );
      if (granted != true) return false;
    }
    return true;
  }

  Future<SongTags> read(String id) async {
    final row = (await _channel.invokeMapMethod<String, Object?>('read', id))!;
    final fields = row['fields']! as Map<Object?, Object?>;
    return SongTags(
      fields: {
        for (final MapEntry(:key, :value) in fields.entries)
          key! as String: (value! as List).cast<String>(),
      },
      art: row['art'] as Uint8List?,
    );
  }

  /// A null [art] keeps the cover; an empty one removes it.
  Future<void> write(String id, String path, TagMap fields, {Uint8List? art}) =>
      _channel.invokeMethod<void>('write', {
        'id': id,
        'path': path,
        'fields': fields,
        'art': art,
      });

  /// A picture chosen by the user, or null.
  Future<Uint8List?> pickImage() =>
      _channel.invokeMethod<Uint8List>('pickImage');

  /// The cover picture lying in [folder], or null.
  Future<Uint8List?> folderImage(String folder) async {
    final found = await _channel.invokeMapMethod<String, String>(
      'folderImages',
      folder,
    );
    final name = found == null ? null : coverName(found.keys);
    return name == null
        ? null
        : _channel.invokeMethod<Uint8List>('image', found![name]);
  }

  /// The file most likely to be the album's cover.
  static String? coverName(Iterable<String> names) {
    const best = ['cover', 'folder', 'front', 'album', 'albumart'];
    for (final wanted in best) {
      for (final name in names) {
        final stem = name.toLowerCase().split('.').first;
        // Windows writes names like "AlbumArtSmall.jpg".
        if (stem == wanted || wanted == 'albumart' && stem.startsWith(wanted)) {
          return name;
        }
      }
    }
    return null;
  }

  List<UndoEntry> get undoEntries => [
    for (final value in _undo?.values ?? const <Object?>[])
      if (value case {
        'id': final String id,
        'path': final String path,
        'fields': final Map<Object?, Object?> fields,
      })
        (
          id: id,
          path: path,
          fields: {
            for (final MapEntry(:key, :value) in fields.entries)
              key! as String: (value! as List).cast<String>(),
          },
          art: value['art'] as Uint8List?,
        ),
  ];

  Future<void> clearUndo() async => _undo?.clear();

  Future<void> remember(UndoEntry entry) async => _undo?.put(entry.id, {
    'id': entry.id,
    'path': entry.path,
    'fields': entry.fields,
    'art': entry.art,
  });

  Future<void> forget(String id) async => _undo?.delete(id);
}
