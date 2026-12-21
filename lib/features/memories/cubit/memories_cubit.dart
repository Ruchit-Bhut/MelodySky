import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/song.dart';
import '../data/memory_store.dart';
import '../models/memory.dart';

class MemoriesState extends Equatable {
  const MemoriesState([this.memories = const []]);

  /// Newest first.
  final List<Memory> memories;

  List<Memory> forSong(String songId) => [
    for (final m in memories)
      if (m.songId == songId) m,
  ];

  @override
  List<Object?> get props => [memories];
}

class MemoriesCubit extends Cubit<MemoriesState> {
  MemoriesCubit(this._store) : super(const MemoriesState()) {
    _emit();
  }

  final MemoryStore _store;

  void _emit() => emit(
    MemoriesState(_store.all()..sort((a, b) => b.when.compareTo(a.when))),
  );

  File? photoOf(Memory memory) => _store.photoFile(memory);

  /// Null when the note is empty; the note is cut to 500 characters.
  Future<Memory?> add(
    Song song, {
    required String note,
    DateTime? date,
    String? place,
    File? photo,
  }) async {
    final text = note.trim();
    if (text.isEmpty) return null;
    final now = DateTime.now();
    final placeText = place?.trim();
    final memory = await _store.save(
      Memory(
        id: now.microsecondsSinceEpoch.toString(),
        songId: song.id,
        songTitle: song.title,
        songArtist: song.artist,
        note: text.length > Memory.maxNote
            ? text.substring(0, Memory.maxNote)
            : text,
        createdAt: now,
        date: date == null ? null : DateTime(date.year, date.month, date.day),
        place: placeText == null || placeText.isEmpty ? null : placeText,
      ),
      picked: photo,
    );
    _emit();
    return memory;
  }

  Future<void> delete(Memory memory) async {
    await _store.delete(memory);
    _emit();
  }
}
