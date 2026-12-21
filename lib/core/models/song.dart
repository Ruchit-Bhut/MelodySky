import 'package:equatable/equatable.dart';

class Song extends Equatable {
  const Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.duration,
    this.album,
    this.folder,
    this.path,
    this.sizeBytes,
    this.mimeType,
    this.bitrate,
    this.dateAdded,
    this.rawTitle,
    this.rawArtist,
    this.modified,
    this.artistMissing = false,
    this.artistFromFolder = false,
  });

  final String id;
  final String title;
  final String artist;
  final Duration duration;
  final String? album;

  /// Parent directory of the file. iOS has no folders or file paths, so the
  /// fields below are null there.
  final String? folder;
  final String? path;
  final int? sizeBytes;
  final String? mimeType;

  /// Bits per second. Android 11 and later only.
  final int? bitrate;
  final DateTime? dateAdded;

  /// The stored title, when [title] is a tidied form of it.
  final String? rawTitle;

  /// The stored artist, when [artist] is a tidied form of it.
  final String? rawArtist;

  /// When the file last changed, so an edit refreshes what was read from it.
  final DateTime? modified;

  /// The file has no artist tag, whatever [artist] shows.
  final bool artistMissing;

  /// [artist] is only the folder's name, so no good for looking songs up.
  final bool artistFromFolder;

  @override
  List<Object?> get props => [
    id,
    title,
    artist,
    duration,
    album,
    folder,
    path,
    sizeBytes,
    mimeType,
    bitrate,
    dateAdded,
    rawTitle,
    rawArtist,
    modified,
    artistMissing,
    artistFromFolder,
  ];
}
