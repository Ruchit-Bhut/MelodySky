import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/core/models/song.dart';
import 'package:melodysky/features/library/cubit/library_cubit.dart';
import 'package:melodysky/features/settings/cubit/settings_cubit.dart';
import 'package:melodysky/features/tags/cubit/tag_batch_cubit.dart';
import 'package:melodysky/features/tags/cubit/tag_editor_cubit.dart';
import 'package:melodysky/features/tags/data/name_fix.dart';
import 'package:melodysky/features/tags/data/tag_repository.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

import 'fake_lyrics.dart';
import 'fake_music_repository.dart';
import 'memory_storage.dart';

Song song(
  String title, {
  String id = '1',
  String artist = 'Folder',
  String? rawArtist,
  bool missing = false,
  String path = '/music/a.mp3',
}) => Song(
  id: id,
  title: title,
  artist: artist,
  rawArtist: rawArtist,
  artistMissing: missing,
  path: path,
  duration: const Duration(minutes: 3),
);

/// Keeps tags in memory. Writing [broken] fails.
class FakeTags extends TagRepository {
  FakeTags([super.undo]);

  final files = <String, TagMap>{};
  final art = <String, Uint8List?>{};
  String? broken;
  bool allow = true;

  @override
  Future<bool> requestAccess(List<String> ids) async => allow;

  @override
  Future<SongTags> read(String id) async =>
      SongTags(fields: {...?files[id]}, art: art[id]);

  @override
  Future<void> write(
    String id,
    String path,
    TagMap fields, {
    Uint8List? art,
  }) async {
    if (id == broken) throw Exception('full disk');
    final file = files[id] ??= {};
    for (final MapEntry(:key, :value) in fields.entries) {
      value.isEmpty ? file.remove(key) : file[key] = value;
    }
    if (art != null) this.art[id] = art.isEmpty ? null : art;
  }
}

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  group('what Fix names proposes', () {
    test('cleans a file name and takes the artist out of it', () {
      final fix = suggestFix(
        song(
          'Song',
          missing: true,
        ).copyRaw('01. Arijit_Singh - Tum Hi Ho (Official Video) 320kbps'),
      );
      expect(fix, (title: 'Tum Hi Ho', artist: 'Arijit Singh'));
    });

    test('tidies a stored artist', () {
      final fix = suggestFix(
        song(
          'Kesariya',
          artist: 'Pritam',
          rawArtist: 'Pritam_(pagalworld.com)',
        ),
      );
      expect(fix, (title: null, artist: 'Pritam'));
    });

    test('never writes the folder name as the artist', () {
      expect(suggestFix(song('Clean name', missing: true)), (
        title: null,
        artist: null,
      ));
    });
  });

  test('a cover is picked by name', () {
    expect(TagRepository.coverName(['me.jpg', 'Folder.JPG']), 'Folder.JPG');
    expect(TagRepository.coverName(['folder.png', 'cover.jpg']), 'cover.jpg');
    expect(TagRepository.coverName(['AlbumArtSmall.jpg']), isNotNull);
    expect(TagRepository.coverName(['holiday.jpg']), isNull);
  });

  test('only mp3, m4a, mp4, flac, ogg and opus can be edited', () {
    expect(TagRepository.supports(song('a', path: '/m/a.OGG')), isTrue);
    expect(TagRepository.supports(song('a', path: '/m/a.wav')), isFalse);
  });

  test('a batch skips what fails, and undo puts the old tags back', () async {
    final repository = FakeMusicRepository();
    final tags = FakeTags(MemoryBox())
      ..files['1'] = {
        'TITLE': ['old'],
        'COMPOSER': ['kept'],
      }
      ..broken = '2';
    final library = LibraryCubit(repository, SettingsCubit());
    final batch = TagBatchCubit(tags, repository, library);
    final art = Uint8List.fromList([1]);

    await batch.apply([
      for (final id in ['1', '2'])
        (
          song: song('a', id: id),
          fields: {
            'TITLE': ['new'],
            'ALBUM': ['added'],
          },
          art: art,
        ),
    ]);
    expect(
      batch.state.message,
      'Done – 1 song updated, 1 could not be changed',
    );
    expect(batch.state.canUndo, isTrue);
    expect(tags.files['1']!['TITLE'], ['new']);
    expect(repository.calls, contains('refreshSongs'));

    await batch.undo();
    expect(tags.files['1'], {
      'TITLE': ['old'],
      'COMPOSER': ['kept'],
    });
    expect(tags.art['1'], isNull);
    expect(batch.state.canUndo, isFalse);
  });

  test('saying no changes nothing', () async {
    final repository = FakeMusicRepository();
    final tags = FakeTags(MemoryBox())..allow = false;
    final batch = TagBatchCubit(
      tags,
      repository,
      LibraryCubit(repository, SettingsCubit()),
    );
    await batch.apply([
      (
        song: song('a'),
        fields: {
          'TITLE': ['new'],
        },
        art: null,
      ),
    ]);
    expect(batch.state.status, TagBatchStatus.failed);
    expect(tags.files, isEmpty);
  });

  test('the editor checks the year and writes only what changed', () async {
    final repository = FakeMusicRepository();
    final tags = FakeTags()
      ..files['1'] = {
        'TITLE': ['old'],
        'DATE': ['2003-05-01'],
        'TRACKNUMBER': ['3/12'],
      };
    final editor = TagEditorCubit(
      tags,
      repository,
      LibraryCubit(repository, SettingsCubit()),
      song('old'),
    );
    await editor.load();
    expect(editor.state.values[TagField.year], '2003');
    expect(editor.state.values[TagField.track], '3');

    editor.change(TagField.year, '03');
    expect(editor.state.valid, isFalse);
    editor.change(TagField.year, '2003');
    editor.change(TagField.title, 'New');
    await editor.save();
    expect(editor.state.status, TagEditorStatus.saved);
    expect(tags.files['1'], {
      'TITLE': ['New'],
      'DATE': ['2003-05-01'],
      'TRACKNUMBER': ['3/12'],
    });
  });

  test('an unsupported file says so', () async {
    final repository = FakeMusicRepository();
    final editor = TagEditorCubit(
      FakeTags(),
      repository,
      LibraryCubit(repository, SettingsCubit()),
      song('a', path: '/m/a.wma'),
    );
    await editor.load();
    expect(editor.state.message, TagEditorCubit.unsupported);
  });
}

extension on Song {
  Song copyRaw(String raw) => Song(
    id: id,
    title: title,
    artist: artist,
    rawTitle: raw,
    artistMissing: artistMissing,
    path: path,
    duration: duration,
  );
}
