import 'package:equatable/equatable.dart';

/// A note about a song, with an optional photo, date and place.
class Memory extends Equatable {
  const Memory({
    required this.id,
    required this.songId,
    required this.songTitle,
    required this.songArtist,
    required this.note,
    required this.createdAt,
    this.date,
    this.place,
    this.photo,
  });

  static const maxNote = 500;

  /// Null for anything that is not a memory.
  static Memory? fromMap(Object? map) {
    if (map case {
      'id': final String id,
      'songId': final String songId,
      'songTitle': final String songTitle,
      'songArtist': final String songArtist,
      'note': final String note,
      'createdAt': final int createdAt,
    }) {
      final date = map['date'];
      return Memory(
        id: id,
        songId: songId,
        songTitle: songTitle,
        songArtist: songArtist,
        note: note,
        createdAt: DateTime.fromMillisecondsSinceEpoch(createdAt),
        date: date is int ? DateTime.fromMillisecondsSinceEpoch(date) : null,
        place: map['place'] as String?,
        photo: map['photo'] as String?,
      );
    }
    return null;
  }

  final String id;
  final String songId;

  /// Kept so a memory still has a name when its song is gone.
  final String songTitle;
  final String songArtist;
  final String note;
  final DateTime createdAt;

  /// When it happened, dates only.
  final DateTime? date;
  final String? place;

  /// The file name in the memories' photo folder.
  final String? photo;

  /// The date it is shown and sorted by.
  DateTime get when => date ?? createdAt;

  Map<String, dynamic> toMap() => {
    'id': id,
    'songId': songId,
    'songTitle': songTitle,
    'songArtist': songArtist,
    'note': note,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'date': ?date?.millisecondsSinceEpoch,
    'place': ?place,
    'photo': ?photo,
  };

  @override
  List<Object?> get props => [id, songId, note, createdAt, date, place, photo];
}
