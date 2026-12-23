import 'package:flutter/services.dart';

import '../models/song.dart';
import '../utils/display_name.dart';
import '../utils/format.dart';

typedef DeviceSong = ({Song song, Uri uri});

/// Songs stored on the phone, read by MainActivity.kt and AppDelegate.swift.
class DeviceLibrary {
  const DeviceLibrary();

  static const channel = MethodChannel('melodysky/library');

  /// Android 13+ shows no notification (so no media controls) until allowed.
  Future<bool> requestNotifications() async =>
      await channel.invokeMethod<bool>('requestNotifications') ?? false;

  Future<bool> requestPermission() async =>
      await channel.invokeMethod<bool>('requestPermission') ?? false;

  Future<List<DeviceSong>> songs() async {
    final rows = await channel.invokeListMethod<Map<Object?, Object?>>('songs');
    return [
      for (final row in rows ?? const <Map<Object?, Object?>>[])
        (song: _song(row), uri: Uri.parse(row['uri']! as String)),
    ];
  }

  /// Names are tidied here, once, so every screen shows the same ones.
  static Song _song(Map<Object?, Object?> row) {
    final title = row['title'] as String? ?? 'Unknown title';
    final artist = row['artist'] as String?;
    final folder = row['folder'] as String?;
    final shown = DisplayNameFormatter.format(
      title: title,
      artist: artist,
      folder: folder,
    );
    final missing =
        artist == null || artist == DisplayNameFormatter.unknownArtist;
    return Song(
      id: row['id']! as String,
      title: shown.title,
      artist: shown.artist,
      rawTitle: shown.title == title ? null : title,
      rawArtist: missing || shown.artist == artist ? null : artist,
      modified: switch (row['modifiedSeconds']) {
        final int seconds => DateTime.fromMillisecondsSinceEpoch(
          seconds * 1000,
        ),
        _ => null,
      },
      artistMissing: missing,
      // Split out of the title it is a real name; only the folder is not.
      artistFromFolder:
          missing &&
          folder != null &&
          shown.artist == DisplayNameFormatter.clean(folderName(folder)),
      duration: Duration(milliseconds: row['durationMs'] as int? ?? 0),
      album: row['album'] as String?,
      folder: folder,
      path: row['path'] as String?,
      sizeBytes: row['sizeBytes'] as int?,
      mimeType: row['mimeType'] as String?,
      bitrate: row['bitrate'] as int?,
      dateAdded: switch (row['addedSeconds']) {
        final int seconds => DateTime.fromMillisecondsSinceEpoch(
          seconds * 1000,
        ),
        _ => null,
      },
    );
  }

  /// True on devices too weak for effects like blur.
  Future<bool> isLowRamDevice() async =>
      await channel.invokeMethod<bool>('isLowRam') ?? false;

  /// What opened the app: normal, notification or widget.
  Future<String> launchSource() async =>
      await channel.invokeMethod<String>('launchSource') ?? 'normal';

  Future<bool> isOnWifi() async =>
      await channel.invokeMethod<bool>('isOnWifi') ?? false;

  /// Lyrics stored in the iOS music library. Android reads the file instead.
  Future<String?> lyrics(String id) =>
      channel.invokeMethod<String>('lyrics', id);

  /// Fires when the phone is shaken. The sensor runs only while listened to.
  Stream<void> shakes() =>
      const EventChannel('melodysky/shake').receiveBroadcastStream();

  Future<Uint8List?> artwork(String id) =>
      channel.invokeMethod<Uint8List>('artwork', id);
}

typedef LibraryFilter = ({
  Duration minDuration,
  List<String> excludedFolders,
  List<String> hiddenSongs,
});

/// Drops short clips and hidden folders. An unknown (zero) length is kept.
List<DeviceSong> filterSongs(List<DeviceSong> songs, LibraryFilter filter) => [
  for (final entry in songs)
    if ((entry.song.duration == Duration.zero ||
            entry.song.duration >= filter.minDuration) &&
        !filter.excludedFolders.contains(entry.song.folder) &&
        !filter.hiddenSongs.contains(entry.song.id))
      entry,
];
