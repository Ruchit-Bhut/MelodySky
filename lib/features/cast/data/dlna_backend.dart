import 'dart:async';
import 'dart:convert';

import 'package:dlna_dart/dlna.dart';

import 'cast_backend.dart';

/// 90 seconds as `00:01:30`, which is how a UPnP renderer is told to seek.
String hms(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}

String _xml(String text) => htmlEncode(text);

/// The SetAVTransportURI request with its DIDL-Lite description of the song.
String setUriRequest({
  required String url,
  required String mime,
  required String title,
  required String artist,
  String? album,
  String? artUrl,
}) {
  final didl =
      '<DIDL-Lite xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" '
      'xmlns:dc="http://purl.org/dc/elements/1.1/" '
      'xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/">'
      '<item id="0" parentID="0" restricted="1">'
      '<dc:title>${_xml(title)}</dc:title>'
      '<upnp:artist>${_xml(artist)}</upnp:artist>'
      '${album == null ? '' : '<upnp:album>${_xml(album)}</upnp:album>'}'
      '${artUrl == null ? '' : '<upnp:albumArtURI>${_xml(artUrl)}</upnp:albumArtURI>'}'
      '<upnp:class>object.item.audioItem.musicTrack</upnp:class>'
      '<res protocolInfo="http-get:*:$mime:*">${_xml(url)}</res>'
      '</item></DIDL-Lite>';
  return '<?xml version="1.0" encoding="utf-8"?>'
      '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" '
      's:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/"><s:Body>'
      '<u:SetAVTransportURI xmlns:u="urn:schemas-upnp-org:service:AVTransport:1">'
      '<InstanceID>0</InstanceID><CurrentURI>${_xml(url)}</CurrentURI>'
      '<CurrentURIMetaData>${_xml(didl)}</CurrentURIMetaData>'
      '</u:SetAVTransportURI></s:Body></s:Envelope>';
}

/// UPnP/DLNA renderers: smart TVs, receivers, many speakers.
// shortcut: no volume control (the phone's volume keys do not reach a DLNA
// device); add RenderingControl SetVolume if wanted.
class DlnaBackend implements CastBackend {
  final _manager = DLNAManager();
  final _targets = StreamController<List<CastTarget>>.broadcast();
  final _connected = StreamController<bool>.broadcast();
  StreamSubscription<Map<String, DLNADevice>>? _found;
  var _devices = <String, DLNADevice>{};
  DLNADevice? _active;
  Timer? _watch;
  var _misses = 0;

  @override
  Stream<List<CastTarget>> get targets => _targets.stream;

  @override
  Future<void> startDiscovery() async {
    final manager = await _manager.start();
    await _found?.cancel();
    _found = manager.devices.stream.listen((devices) {
      _devices = devices;
      _targets.add([
        for (final e in devices.entries)
          CastTarget('dlna:${e.key}', e.value.info.friendlyName, 'DLNA'),
      ]);
    });
  }

  @override
  Future<void> stopDiscovery() async {
    await _found?.cancel();
    _found = null;
    _manager.stop();
  }

  @override
  Future<bool> connect(CastTarget target) async {
    final device = _devices[target.id.substring(5)];
    if (device == null) return false;
    try {
      await device.getTransportInfo();
    } on Object {
      return false;
    }
    _active = device;
    _misses = 0;
    // A renderer has no session, so a dead one is noticed by it not answering.
    _watch = Timer.periodic(const Duration(seconds: 4), (_) async {
      try {
        await device.getTransportInfo();
        _misses = 0;
      } on Object {
        if (++_misses >= 3) _connected.add(false);
      }
    });
    return true;
  }

  @override
  Stream<bool> get connected => _connected.stream;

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
  }) async {
    final device = _active;
    if (device == null) return;
    await device.request(
      'SetAVTransportURI',
      utf8.encode(
        setUriRequest(
          url: url,
          mime: mime,
          title: title,
          artist: artist,
          album: album,
          artUrl: artUrl,
        ),
      ),
    );
    // Most renderers only accept a seek once they are playing.
    await device.play();
    if (position > const Duration(seconds: 1)) {
      await device.seek(hms(position));
    }
    if (!playing) await device.pause();
  }

  @override
  Future<void> play() async => _active?.play();
  @override
  Future<void> pause() async => _active?.pause();
  @override
  Future<void> seek(Duration position) async => _active?.seek(hms(position));

  @override
  Future<void> disconnect() async {
    _watch?.cancel();
    final device = _active;
    _active = null;
    await device?.stop().catchError((Object _) => '');
  }
}

/// Both kinds at once: one list, and each action goes to the kind chosen.
class CompositeBackend implements CastBackend {
  CompositeBackend(this._backends);

  /// By the prefix of a target's id.
  final Map<String, CastBackend> _backends;
  CastBackend? _active;
  StreamSubscription<bool>? _watch;
  final _connected = StreamController<bool>.broadcast();
  final _lists = <String, List<CastTarget>>{};
  final _subscriptions = <StreamSubscription<List<CastTarget>>>[];
  final _merged = StreamController<List<CastTarget>>.broadcast();

  @override
  Stream<List<CastTarget>> get targets => _merged.stream;

  @override
  Future<void> startDiscovery() async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    _subscriptions.clear();
    for (final e in _backends.entries) {
      _subscriptions.add(
        e.value.targets.listen((list) {
          _lists[e.key] = list;
          _merged.add([for (final l in _lists.values) ...l]);
        }),
      );
    }
    // One kind failing to search (no multicast, say) must not hide the other.
    await Future.wait([
      for (final b in _backends.values)
        b.startDiscovery().catchError((Object _) {}),
    ]);
  }

  @override
  Future<void> stopDiscovery() async {
    await Future.wait([
      for (final b in _backends.values)
        b.stopDiscovery().catchError((Object _) {}),
    ]);
  }

  @override
  Future<bool> connect(CastTarget target) async {
    final prefix = target.id.startsWith('dlna:') ? 'dlna' : 'cast';
    final backend = _backends[prefix]!;
    if (!await backend.connect(target)) return false;
    _active = backend;
    await _watch?.cancel();
    _watch = backend.connected.listen(_connected.add);
    return true;
  }

  @override
  Stream<bool> get connected => _connected.stream;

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
  }) =>
      _active?.load(
        url: url,
        mime: mime,
        title: title,
        artist: artist,
        album: album,
        artUrl: artUrl,
        position: position,
        playing: playing,
      ) ??
      Future.value();

  @override
  Future<void> play() async => _active?.play();
  @override
  Future<void> pause() async => _active?.pause();
  @override
  Future<void> seek(Duration position) async => _active?.seek(position);

  @override
  Future<void> disconnect() async {
    await _watch?.cancel();
    final active = _active;
    _active = null;
    await active?.disconnect();
  }
}
