import 'dart:math';

import 'package:equatable/equatable.dart';

import '../../../core/models/song.dart';
import '../../../core/utils/format.dart';
import '../../history/data/play_history.dart';

/// A playlist the app puts together from what was listened to.
class Mix extends Equatable {
  const Mix({
    required this.id,
    required this.name,
    required this.description,
    required this.songIds,
  });

  /// Null for anything that is not a mix.
  static Mix? fromJson(Object? json) {
    if (json case {
      'id': final String id,
      'name': final String name,
      'description': final String description,
      'songIds': final List<dynamic> songIds,
    }) {
      return Mix(
        id: id,
        name: name,
        description: description,
        songIds: songIds.whereType<String>().toList(),
      );
    }
    return null;
  }

  final String id;
  final String name;
  final String description;
  final List<String> songIds;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'songIds': songIds,
  };

  @override
  List<Object?> get props => [id, name, description, songIds];
}

const maxMixes = 4;
const _folderMixSize = 50;

/// 10 pm to 5 am.
bool _isNight(DateTime at) => at.hour >= 22 || at.hour < 5;

/// At most [maxMixes], in the order: two folders, forgotten, late night, fresh.
/// The same day always shuffles the same way.
List<Mix> buildMixes(
  List<Song> songs,
  Map<String, int> plays,
  List<PlayRecord> records,
  DateTime now,
) {
  final random = Random(now.year * 10000 + now.month * 100 + now.day);
  final mixes = <Mix>[];
  void add(String id, String name, String description, Iterable<Song> list) {
    final ids = [for (final song in list) song.id];
    if (ids.isNotEmpty) {
      mixes.add(
        Mix(id: id, name: name, description: description, songIds: ids),
      );
    }
  }

  int played(Song song) => plays[song.id] ?? 0;
  List<Song> mostFirst(Iterable<Song> list) =>
      [...list]..sort((a, b) => played(b).compareTo(played(a)));

  final folders = <String, List<Song>>{};
  final folderPlays = <String, int>{};
  for (final song in songs) {
    final folder = song.folder;
    if (folder == null) continue;
    (folders[folder] ??= []).add(song);
    folderPlays[folder] = (folderPlays[folder] ?? 0) + played(song);
  }
  final top = folderPlays.keys.where((f) => folderPlays[f]! > 0).toList()
    ..sort((a, b) => folderPlays[b]!.compareTo(folderPlays[a]!));
  for (final folder in top.take(2)) {
    add(
      'folder:$folder',
      '${folderName(folder)} mix',
      'Your favourites',
      mostFirst(folders[folder]!).take(_folderMixSize).toList()
        ..shuffle(random),
    );
  }

  final count = <String, int>{};
  final night = <String, int>{};
  final last = <String, DateTime>{};
  var total = 0;
  for (final record in records) {
    if (record.skipped) continue;
    total++;
    final id = record.songId;
    count[id] = (count[id] ?? 0) + 1;
    if (_isNight(record.startedAt)) night[id] = (night[id] ?? 0) + 1;
    if (last[id]?.isBefore(record.startedAt) ?? true) {
      last[id] = record.startedAt;
    }
  }

  final monthAgo = now.subtract(const Duration(days: 30));
  add(
    'forgotten',
    'Forgotten favorites',
    'Not heard in a while',
    mostFirst(
      songs.where(
        (s) => (count[s.id] ?? 0) >= 3 && last[s.id]!.isBefore(monthAgo),
      ),
    ),
  );
  // Fewer plays than this say nothing about the hour.
  if (total >= 20) {
    add(
      'night',
      'Late night',
      'Played after 10 pm',
      mostFirst(
        songs.where((s) => (night[s.id] ?? 0) * 2 > (count[s.id] ?? 0)),
      ),
    );
  }
  final twoWeeksAgo = now.subtract(const Duration(days: 14));
  add(
    'fresh',
    'Fresh finds',
    'New, not played yet',
    songs.where(
      (s) =>
          (s.dateAdded?.isAfter(twoWeeksAgo) ?? false) &&
          played(s) == 0 &&
          !count.containsKey(s.id),
    ),
  );
  return mixes.take(maxMixes).toList();
}
