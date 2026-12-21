import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/song.dart';
import '../../../core/repositories/music_repository.dart';
import '../../library/cubit/library_cubit.dart';
import '../data/tag_repository.dart';

/// One file to change. A null [art] keeps its cover.
typedef TagChange = ({Song song, TagMap fields, Uint8List? art});

enum TagBatchStatus { idle, running, done, failed }

class TagBatchState extends Equatable {
  const TagBatchState({
    this.status = TagBatchStatus.idle,
    this.done = 0,
    this.total = 0,
    this.updated = 0,
    this.message,
    this.canUndo = false,
  });

  final TagBatchStatus status;
  final int done;
  final int total;
  final int updated;
  final String? message;
  final bool canUndo;

  @override
  List<Object?> get props => [status, done, total, updated, message, canUndo];
}

/// Changes many files, one after another, and can put the last batch back.
class TagBatchCubit extends Cubit<TagBatchState> {
  TagBatchCubit(this._tags, this._repository, this._library)
    : super(TagBatchState(canUndo: _tags.undoEntries.isNotEmpty));

  static const _denied = 'Access was not given, so nothing was changed.';

  final TagRepository _tags;
  final MusicRepository _repository;
  final LibraryCubit _library;

  /// Forgets the last summary, ready for a new review.
  void reset() {
    if (state.status == TagBatchStatus.running) return;
    emit(TagBatchState(canUndo: state.canUndo));
  }

  Future<void> apply(List<TagChange> changes) async {
    if (state.status == TagBatchStatus.running) return;
    final wanted = [
      for (final change in changes)
        if (TagRepository.supports(change.song)) change,
    ];
    final unsupported = changes.length - wanted.length;
    if (wanted.isEmpty) {
      return _fail('Editing isn\'t supported for this file type.');
    }
    await _run(
      ids: [for (final change in wanted) change.song.id],
      skipped: unsupported,
      before: _tags.clearUndo,
      write: (i) async {
        final (:song, :fields, :art) = wanted[i];
        final old = await _tags.read(song.id);
        // Kept before writing, so even a half-done change can be put back.
        await _tags.remember((
          id: song.id,
          path: song.path!,
          fields: {
            for (final name in fields.keys) name: old.fields[name] ?? const [],
          },
          art: art == null ? null : old.art ?? Uint8List(0),
        ));
        try {
          await _tags.write(song.id, song.path!, fields, art: art);
        } catch (_) {
          // The file was put back as it was.
          await _tags.forget(song.id);
          rethrow;
        }
      },
    );
  }

  Future<void> undo() async {
    if (state.status == TagBatchStatus.running) return;
    final entries = _tags.undoEntries;
    if (entries.isEmpty) return;
    await _run(
      ids: [for (final entry in entries) entry.id],
      undoing: true,
      write: (i) async {
        final (:id, :path, :fields, :art) = entries[i];
        await _tags.write(id, path, fields, art: art);
        await _tags.forget(id);
      },
    );
  }

  Future<void> _run({
    required List<String> ids,
    required Future<void> Function(int i) write,
    Future<void> Function()? before,
    int skipped = 0,
    bool undoing = false,
  }) async {
    emit(
      TagBatchState(
        status: TagBatchStatus.running,
        total: ids.length,
        canUndo: state.canUndo,
      ),
    );
    var failed = skipped;
    var updated = 0;
    try {
      if (!await _tags.requestAccess(ids)) return _fail(_denied);
      await before?.call();
      for (var i = 0; i < ids.length; i++) {
        try {
          await write(i);
          updated++;
        } catch (error, stackTrace) {
          failed++;
          addError(error, stackTrace);
        }
        emit(
          TagBatchState(
            status: TagBatchStatus.running,
            done: i + 1,
            total: ids.length,
          ),
        );
      }
      await _repository.refreshSongs();
      await _library.refresh();
      final songs = updated == 1 ? 'song' : 'songs';
      emit(
        TagBatchState(
          status: TagBatchStatus.done,
          updated: updated,
          message:
              '${undoing ? 'Undone' : 'Done'} – $updated $songs '
              '${undoing ? 'restored' : 'updated'}'
              '${failed == 0 ? '' : ', $failed could not be changed'}',
          canUndo: _tags.undoEntries.isNotEmpty,
        ),
      );
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      _fail('Could not change your files.');
    }
  }

  void _fail(String message) => emit(
    TagBatchState(
      status: TagBatchStatus.failed,
      message: message,
      canUndo: _tags.undoEntries.isNotEmpty,
    ),
  );
}
