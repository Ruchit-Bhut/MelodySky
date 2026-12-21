import 'dart:async';
import 'dart:io';

import 'package:flutter_chrome_cast/flutter_chrome_cast.dart';

class CastTarget {
  const CastTarget(this.id, this.name, this.model);

  final String id;
  final String name;
  final String? model;
}

/// A kind of TV or speaker the phone can send sound to. Chromecast now;
/// DLNA would be a second one.
abstract interface class CastBackend {
  Stream<List<CastTarget>> get targets;
  Future<void> startDiscovery();
  Future<void> stopDiscovery();
  Future<bool> connect(CastTarget target);

  /// False when the session ends, from either side.
  Stream<bool> get connected;
  Future<void> load({
    required String url,
    required String mime,
    required String title,
    required String artist,
    String? album,
    String? artUrl,
    required Duration position,
    required bool playing,
  });
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> disconnect();
}

class ChromecastBackend implements CastBackend {
  static Future<void> init() async {
    const id = GoogleCastDiscoveryCriteria.kDefaultApplicationId;
    await GoogleCastContext.instance.setSharedInstanceWithOptions(
      Platform.isIOS
          ? IOSGoogleCastOptions(
              GoogleCastDiscoveryCriteriaInitialize.initWithApplicationID(id),
              stopCastingOnAppTerminated: true,
            )
          : GoogleCastOptionsAndroid(
              appId: id,
              stopCastingOnAppTerminated: true,
            ),
    );
  }

  final _sessions = GoogleCastSessionManager.instance;
  final _client = GoogleCastRemoteMediaClient.instance;
  var _known = <String, GoogleCastDevice>{};

  @override
  Stream<List<CastTarget>> get targets =>
      GoogleCastDiscoveryManager.instance.devicesStream.map((devices) {
        _known = {for (final d in devices) d.uniqueID: d};
        return [
          for (final d in devices)
            CastTarget('cast:${d.uniqueID}', d.friendlyName, d.modelName),
        ];
      });

  @override
  Future<void> startDiscovery() =>
      GoogleCastDiscoveryManager.instance.startDiscovery();

  @override
  Future<void> stopDiscovery() =>
      GoogleCastDiscoveryManager.instance.stopDiscovery();

  @override
  Future<bool> connect(CastTarget target) async {
    final device = _known[target.id.substring(5)];
    return device != null && await _sessions.startSessionWithDevice(device);
  }

  @override
  Stream<bool> get connected => _sessions.currentSessionStream.map(
    (session) =>
        session != null &&
        _sessions.connectionState == GoogleCastConnectState.connected,
  );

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
  }) {
    final metadata = GoogleCastMusicMediaMetadata(
      title: title,
      artist: artist,
      albumName: album,
      images: [if (artUrl != null) GoogleCastImage(url: Uri.parse(artUrl))],
    );
    final info = Platform.isIOS
        ? GoogleCastMediaInformationIOS(
            contentId: url,
            streamType: CastMediaStreamType.buffered,
            contentUrl: Uri.parse(url),
            contentType: mime,
            metadata: metadata,
          )
        : GoogleCastMediaInformationAndroid(
            contentId: url,
            streamType: CastMediaStreamType.buffered,
            contentUrl: Uri.parse(url),
            contentType: mime,
            metadata: metadata,
          );
    return _client.loadMedia(info, autoPlay: playing, playPosition: position);
  }

  @override
  Future<void> play() => _client.play();
  @override
  Future<void> pause() => _client.pause();
  @override
  Future<void> seek(Duration position) =>
      _client.seek(GoogleCastMediaSeekOption(position: position));
  @override
  Future<void> disconnect() async {
    await _sessions.endSessionAndStopCasting();
  }
}
