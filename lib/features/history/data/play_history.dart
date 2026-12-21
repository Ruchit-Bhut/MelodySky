import 'package:equatable/equatable.dart';
import 'package:hive_ce/hive.dart';

/// One listen of one song. The title is kept so a deleted song still has a name.
class PlayRecord extends Equatable {
  const PlayRecord({
    required this.songId,
    required this.title,
    required this.artist,
    required this.startedAt,
    required this.listened,
    this.folderPath,
    this.skipped = false,
  });

  final String songId;
  final String title;
  final String artist;
  final String? folderPath;
  final DateTime startedAt;
  final Duration listened;

  /// Left before it counted as a play.
  final bool skipped;

  /// Null for anything that is not a record.
  static PlayRecord? fromMap(Object? map) {
    if (map is! Map) return null;
    final songId = map['songId'];
    final startedAt = map['startedAt'];
    final listened = map['listenedMs'];
    if (songId is! String || startedAt is! int || listened is! int) return null;
    String? text(Object? value) => value is String ? value : null;
    return PlayRecord(
      songId: songId,
      title: text(map['title']) ?? '',
      artist: text(map['artist']) ?? '',
      folderPath: text(map['folderPath']),
      startedAt: DateTime.fromMillisecondsSinceEpoch(startedAt),
      listened: Duration(milliseconds: listened),
      skipped: map['skipped'] == true,
    );
  }

  Map<String, Object?> toMap() => {
    'songId': songId,
    'title': title,
    'artist': artist,
    'folderPath': folderPath,
    'startedAt': startedAt.millisecondsSinceEpoch,
    'listenedMs': listened.inMilliseconds,
    'skipped': skipped,
  };

  @override
  List<Object?> get props => [
    songId,
    title,
    artist,
    folderPath,
    startedAt,
    listened,
    skipped,
  ];
}

/// Every listen, on disk. The id of a record is the moment it started.
///
/// shortcut: nothing is ever pruned and all records sit in memory; summarise
/// years older than two once a box passes about 100,000 entries.
class PlayHistory {
  PlayHistory(this._box);

  final Box<dynamic> _box;

  /// Writing the same start time again replaces that record.
  Future<void> save(PlayRecord record) => _box.put(
    'play:${record.startedAt.millisecondsSinceEpoch}',
    record.toMap(),
  );

  List<PlayRecord> all() => [
    for (final value in _box.values) ?PlayRecord.fromMap(value),
  ];

  /// Which "Wrapped" stories the user has already opened.
  bool wasSeen(String id) => _box.get('seen:$id') == true;
  Future<void> markSeen(String id) => _box.put('seen:$id', true);
}
