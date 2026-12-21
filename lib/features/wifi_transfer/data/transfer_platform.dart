import 'dart:io';

import 'package:flutter/services.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/repositories/device_library.dart';
import 'transfer_server.dart';

/// What the transfer needs from the phone.
class TransferPlatform {
  const TransferPlatform();

  /// Saving into the phone's music is possible on Android only.
  bool get supported => Platform.isAndroid;

  /// The phone's address on the Wi-Fi, or null when not on Wi-Fi.
  Future<String?> wifiAddress() async =>
      await const DeviceLibrary().isOnWifi() ? NetworkInfo().getWifiIP() : null;

  Future<bool> requestAccess() => DeviceLibrary.channel
      .invokeMethod<bool>('requestSaveAccess')
      .then((granted) => granted ?? false);

  Future<Directory> tempDirectory() => getTemporaryDirectory();

  Future<SavedSong> save(
    File file, {
    required String name,
    required String folder,
    required String mimeType,
  }) async {
    final saved = await DeviceLibrary.channel.invokeMapMethod<String, String>(
      'saveAudio',
      {'path': file.path, 'name': name, 'folder': folder, 'mimeType': mimeType},
    );
    if (saved == null) throw PlatformException(code: 'save');
    return (name: saved['name']!, folderPath: saved['folderPath']!);
  }

  Future<void> keepAwake(bool on) => WakelockPlus.toggle(enable: on);
}
