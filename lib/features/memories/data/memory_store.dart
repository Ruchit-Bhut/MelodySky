import 'dart:io';

import 'package:hive_ce/hive.dart';

import '../models/memory.dart';

/// Memories in a Hive box, and their photos copied into the app's own folder,
/// so a photo survives being deleted from the gallery.
class MemoryStore {
  MemoryStore({this.box, this.photos});

  /// Null keeps memories for this session only.
  final Box<dynamic>? box;

  /// Null where photos cannot be kept.
  final Directory? photos;

  final _session = <String, Map<String, dynamic>>{};

  List<Memory> all() => [
    for (final value in box?.values ?? _session.values) ?Memory.fromMap(value),
  ];

  File? photoFile(Memory memory) {
    final name = memory.photo;
    return name == null || photos == null
        ? null
        : File('${photos!.path}/$name');
  }

  /// Saves [memory]; [picked] is copied in and named after it.
  Future<Memory> save(Memory memory, {File? picked}) async {
    var saved = memory;
    if (picked != null && photos != null) {
      await photos!.create(recursive: true);
      final dot = picked.path.lastIndexOf('.');
      final extension = dot < 0 ? '' : picked.path.substring(dot);
      final name = '${memory.id}$extension';
      await picked.copy('${photos!.path}/$name');
      saved = Memory(
        id: memory.id,
        songId: memory.songId,
        songTitle: memory.songTitle,
        songArtist: memory.songArtist,
        note: memory.note,
        createdAt: memory.createdAt,
        date: memory.date,
        place: memory.place,
        photo: name,
      );
    }
    if (box != null) {
      await box!.put(saved.id, saved.toMap());
    } else {
      _session[saved.id] = saved.toMap();
    }
    return saved;
  }

  Future<void> delete(Memory memory) async {
    final file = photoFile(memory);
    if (file != null && file.existsSync()) await file.delete();
    if (box != null) {
      await box!.delete(memory.id);
    } else {
      _session.remove(memory.id);
    }
  }
}
