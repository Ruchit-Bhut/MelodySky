import 'package:hive_ce/hive.dart';
import 'package:melodysky/features/lyrics/data/lrclib_client.dart';
import 'package:melodysky/features/lyrics/data/lyrics_repository.dart';

/// Stands in for the Hive box; only what the repository calls.
class MemoryBox implements Box<dynamic> {
  final data = <dynamic, dynamic>{};

  @override
  dynamic get(dynamic key, {dynamic defaultValue}) => data[key] ?? defaultValue;
  @override
  Future<void> put(dynamic key, dynamic value) async => data[key] = value;
  @override
  Future<void> delete(dynamic key) async => data.remove(key);
  @override
  Future<int> clear() async {
    final length = data.length;
    data.clear();
    return length;
  }

  @override
  Iterable<dynamic> get values => data.values;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Answers every request with [respond] and remembers what was asked.
class FakeServer {
  ({int status, String body}) Function(Uri uri) respond = (_) =>
      (status: 404, body: '');
  final requests = <Uri>[];

  Future<({int status, String body})> call(Uri uri) async {
    requests.add(uri);
    return respond(uri);
  }
}

LyricsRepository fakeLyrics({
  FakeServer? server,
  MemoryBox? box,
  bool wifi = true,
  String? tag,
}) => LyricsRepository(
  box: box ?? MemoryBox(),
  client: LrcLibClient((server ?? FakeServer()).call),
  isOnWifi: () async => wifi,
  embedded: (_) async => tag,
);
