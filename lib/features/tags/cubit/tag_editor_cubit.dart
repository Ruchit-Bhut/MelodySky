import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/song.dart';
import '../../../core/repositories/music_repository.dart';
import '../../library/cubit/library_cubit.dart';
import '../data/tag_repository.dart';

/// The fields of the editor and TagLib's names for them.
enum TagField {
  title('TITLE', 'Title'),
  artist('ARTIST', 'Artist'),
  album('ALBUM', 'Album'),
  albumArtist('ALBUMARTIST', 'Album artist'),
  genre('GENRE', 'Genre'),
  year('DATE', 'Year'),
  track('TRACKNUMBER', 'Track number');

  const TagField(this.tag, this.label);
  final String tag;
  final String label;

  /// What the field shows for the file's values.
  String read(TagMap tags) {
    final values = tags[tag] ?? const <String>[];
    return switch (this) {
      // "2003-05-01" and "3/12" show as the number alone.
      year => values.firstOrNull?.split('-').first ?? '',
      track => values.firstOrNull?.split('/').first ?? '',
      _ => values.join(', '),
    };
  }

  /// Why [text] cannot be saved, or null.
  String? problem(String text) => switch (this) {
    _ when text.isEmpty => null,
    year when !RegExp(r'^\d{4}$').hasMatch(text) => 'Use 4 digits',
    track when !RegExp(r'^\d+$').hasMatch(text) => 'Use a number',
    _ => null,
  };
}

enum TagEditorStatus { loading, editing, saving, saved, error }

class TagEditorState extends Equatable {
  const TagEditorState({
    this.status = TagEditorStatus.loading,
    this.original = const {},
    this.values = const {},
    this.originalArt,
    this.art,
    this.message,
  });

  final TagEditorStatus status;
  final Map<TagField, String> original;
  final Map<TagField, String> values;
  final Uint8List? originalArt;
  final Uint8List? art;
  final String? message;

  /// False when the file could not be read, so there is nothing to edit.
  bool get loaded => original.isNotEmpty;

  bool get changed =>
      !mapEquals(original, values) || !identical(originalArt, art);

  bool get valid => values.entries.every(
    (e) => e.value == original[e.key] || e.key.problem(e.value) == null,
  );

  TagEditorState copyWith({
    TagEditorStatus? status,
    Map<TagField, String>? values,
    Uint8List? Function()? art,
    String? message,
  }) => TagEditorState(
    status: status ?? this.status,
    original: original,
    values: values ?? this.values,
    originalArt: originalArt,
    art: art == null ? this.art : art(),
    message: message,
  );

  @override
  List<Object?> get props => [
    status,
    original,
    values,
    originalArt,
    art,
    message,
  ];
}

class TagEditorCubit extends Cubit<TagEditorState> {
  TagEditorCubit(this._tags, this._repository, this._library, this.song)
    : super(const TagEditorState());

  static const unsupported = 'Editing isn\'t supported for this file type.';

  final TagRepository _tags;
  final MusicRepository _repository;
  final LibraryCubit _library;
  final Song song;

  Future<void> load() async {
    if (!TagRepository.supports(song)) return _error(unsupported);
    try {
      final tags = await _tags.read(song.id);
      final values = {
        for (final field in TagField.values) field: field.read(tags.fields),
      };
      if (isClosed) return;
      emit(
        TagEditorState(
          status: TagEditorStatus.editing,
          original: values,
          values: values,
          originalArt: tags.art,
          art: tags.art,
        ),
      );
    } catch (error, stackTrace) {
      if (isClosed) return;
      addError(error, stackTrace);
      _error('Could not read this file.');
    }
  }

  void change(TagField field, String value) => emit(
    state.copyWith(
      status: TagEditorStatus.editing,
      values: {...state.values, field: value},
    ),
  );

  Future<void> pickArt() => _setArt(_tags.pickImage, null);

  Future<void> useFolderImage() => _setArt(
    () => _tags.folderImage(song.folder!),
    'No cover picture in this folder.',
  );

  void removeArt() =>
      emit(state.copyWith(status: TagEditorStatus.editing, art: () => null));

  Future<void> _setArt(Future<Uint8List?> Function() pick, String? none) async {
    try {
      final art = await pick();
      if (isClosed) return;
      if (art == null) {
        if (none != null) _error(none);
        return;
      }
      emit(state.copyWith(status: TagEditorStatus.editing, art: () => art));
    } catch (error, stackTrace) {
      if (isClosed) return;
      addError(error, stackTrace);
      _error('Could not open that picture.');
    }
  }

  Future<void> save() async {
    final before = state;
    if (before.status == TagEditorStatus.saving || !before.valid) return;
    final artChanged = !identical(before.originalArt, before.art);
    // Only what was changed is written; the rest of the file stays.
    final fields = {
      for (final MapEntry(key: field, :value) in before.values.entries)
        if (value != before.original[field])
          field.tag: value.trim().isEmpty ? <String>[] : [value.trim()],
    };
    if (fields.isEmpty && !artChanged) {
      return emit(before.copyWith(status: TagEditorStatus.saved));
    }
    emit(before.copyWith(status: TagEditorStatus.saving));
    try {
      if (!await _tags.requestAccess([song.id])) {
        return _error('Access was not given, so nothing was changed.');
      }
      await _tags.write(
        song.id,
        song.path!,
        fields,
        art: artChanged ? before.art ?? Uint8List(0) : null,
      );
      await _repository.refreshSongs();
      await _library.refresh();
      emit(state.copyWith(status: TagEditorStatus.saved));
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      _error('Could not save. The file was left as it was.');
    }
  }

  void _error(String message) =>
      emit(state.copyWith(status: TagEditorStatus.error, message: message));
}
