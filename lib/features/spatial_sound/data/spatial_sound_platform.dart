// audio_session marks its device types experimental; there is no other list.
// ignore_for_file: experimental_member_use
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';

/// The room the reverb imitates.
enum ReverbPreset {
  none('None'),
  smallRoom('Small room'),
  mediumRoom('Medium room'),
  largeHall('Large hall'),
  plate('Plate');

  const ReverbPreset(this.label);

  final String label;
}

/// Android's audio effects. Elsewhere there are none.
class SpatialSoundPlatform {
  const SpatialSoundPlatform();

  static const _channel = MethodChannel('melodysky/spatial');

  // shortcut: a Bluetooth speaker counts as earphones; Android does not say
  // which an A2DP device is.
  static const _earphones = {
    AudioDeviceType.wiredHeadset,
    AudioDeviceType.wiredHeadphones,
    AudioDeviceType.usbAudio,
    AudioDeviceType.bluetoothA2dp,
    AudioDeviceType.bluetoothLe,
    AudioDeviceType.hearingAid,
  };

  bool get hasSoundSettings => Platform.isAndroid;

  Future<bool> isSupported() async =>
      Platform.isAndroid &&
      (await _channel.invokeMethod<bool>('isSupported') ?? false);

  /// Moves the effects to [session]; null lets them go. False if they will not
  /// attach.
  Future<bool> setSession(int? session) async =>
      await _channel.invokeMethod<bool>('setSession', session) ?? false;

  Future<void> setSpatialEnabled(bool enabled) =>
      _channel.invokeMethod('setSpatialEnabled', enabled);

  /// From 0 to 1000.
  Future<void> setSpatialStrength(int strength) =>
      _channel.invokeMethod('setSpatialStrength', strength);

  Future<void> setReverbPreset(ReverbPreset preset) =>
      _channel.invokeMethod('setReverbPreset', preset.name);

  Future<void> openSoundSettings() =>
      _channel.invokeMethod('openSoundSettings');

  /// Whether earphones are connected, now and after every change.
  Stream<bool> get earphones async* {
    final session = await AudioSession.instance;
    yield* session.devicesStream.map(
      (devices) =>
          devices.any((d) => d.isOutput && _earphones.contains(d.type)),
    );
  }
}
