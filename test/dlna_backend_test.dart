import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:melodysky/features/cast/data/cast_backend.dart';
import 'package:melodysky/features/cast/data/dlna_backend.dart';

class _Fake implements CastBackend {
  _Fake(this.name, this.log);

  final String name;
  final List<String> log;
  final list = StreamController<List<CastTarget>>.broadcast();
  final up = StreamController<bool>.broadcast();

  @override
  Stream<List<CastTarget>> get targets => list.stream;
  @override
  Future<void> startDiscovery() async => log.add('$name search');
  @override
  Future<void> stopDiscovery() async {}
  @override
  Future<bool> connect(CastTarget target) async {
    log.add('$name connect ${target.name}');
    return true;
  }

  @override
  Stream<bool> get connected => up.stream;
  @override
  Future<void> load({
    required String url,
    required String mime,
    required String title,
    required String artist,
    String? album,
    String? artUrl,
    required Duration position,
    required bool playing,
  }) async => log.add('$name load $title');
  @override
  Future<void> play() async => log.add('$name play');
  @override
  Future<void> pause() async => log.add('$name pause');
  @override
  Future<void> seek(Duration position) async => log.add('$name seek');
  @override
  Future<void> disconnect() async => log.add('$name disconnect');
}

void main() {
  test('seek times are HH:MM:SS', () {
    expect(hms(const Duration(seconds: 90)), '00:01:30');
    expect(hms(const Duration(hours: 1, minutes: 2, seconds: 3)), '01:02:03');
  });

  test('the DIDL-Lite request carries the song, escaped', () {
    final xml = setUriRequest(
      url: 'http://1.2.3.4:80/stream/a?t=x&y=1',
      mime: 'audio/mpeg',
      title: 'Tom & Jerry <3',
      artist: 'A',
      album: 'B',
      artUrl: 'http://1.2.3.4:80/art/a',
    );
    expect(
      xml,
      contains(
        '<CurrentURI>http://1.2.3.4:80/stream/a?t=x&amp;y=1</CurrentURI>',
      ),
    );
    // The DIDL sits inside CurrentURIMetaData, so it is escaped a second time.
    expect(xml, contains('Tom &amp;amp; Jerry &amp;lt;3'));
    expect(xml, contains('http-get:*:audio/mpeg:*'));
    expect(xml, contains('object.item.audioItem.musicTrack'));
    expect(xml, contains('albumArtURI'));
  });

  test('the combined list, and each action reaching the chosen kind', () async {
    final log = <String>[];
    final cast = _Fake('cast', log);
    final dlna = _Fake('dlna', log);
    final both = CompositeBackend({'cast': cast, 'dlna': dlna});
    final lists = <List<CastTarget>>[];
    both.targets.listen(lists.add);
    await both.startDiscovery();
    cast.list.add([const CastTarget('cast:1', 'Chromecast', null)]);
    dlna.list.add([const CastTarget('dlna:x', 'Samsung TV', 'DLNA')]);
    await Future<void>.delayed(Duration.zero);
    expect(lists.last.map((t) => t.name), ['Chromecast', 'Samsung TV']);

    log.clear();
    expect(await both.connect(lists.last[1]), isTrue);
    await both.pause();
    await both.seek(Duration.zero);
    expect(log, ['dlna connect Samsung TV', 'dlna pause', 'dlna seek']);

    // Only the chosen kind can report a lost connection.
    final lost = <bool>[];
    both.connected.listen(lost.add);
    cast.up.add(false);
    dlna.up.add(false);
    await Future<void>.delayed(Duration.zero);
    expect(lost, [false]);
  });
}
