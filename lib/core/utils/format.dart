/// 2:05, or 1:02:05 from an hour up.
String formatTime(Duration time) {
  String two(int value) => value.toString().padLeft(2, '0');
  final seconds = two(time.inSeconds % 60);
  if (time.inHours == 0) return '${time.inMinutes}:$seconds';
  return '${time.inHours}:${two(time.inMinutes % 60)}:$seconds';
}

String folderName(String path) => path.split('/').last;

/// 1 song, 2 songs.
String counted(int count, String noun) =>
    '$count $noun${count == 1 ? '' : 's'}';
