import 'package:equatable/equatable.dart';

import '../../../core/repositories/music_repository.dart';
import '../models/presets.dart';

class EqualizerState extends Equatable {
  const EqualizerState({
    this.enabled = false,
    this.presetName = 'Flat',
    this.customGains = const [],
    this.loudnessGain = 0,
    this.bands,
  });

  static const maxLoudness = 8.0;

  /// Keeps only values that make sense; anything else becomes the default.
  factory EqualizerState.fromJson(Map<String, dynamic> json) {
    final preset = json['presetName'];
    final gains = json['customGains'];
    final loudness = json['loudnessGain'];
    return EqualizerState(
      enabled: json['enabled'] == true,
      presetName: preset == customPreset || presetCurves.containsKey(preset)
          ? preset as String
          : 'Flat',
      customGains: gains is List && gains.every((g) => g is num)
          ? [for (final g in gains) (g as num).toDouble()]
          : const [],
      loudnessGain: loudness is num
          ? loudness.toDouble().clamp(0, maxLoudness)
          : 0,
    );
  }

  final bool enabled;
  final String presetName;

  /// One per device band, in decibels.
  final List<double> customGains;
  final double loudnessGain;

  /// What this device offers. Null until a song has loaded. Not saved.
  final EqualizerBands? bands;

  /// The gain of each device band, within what the device allows.
  List<double> get gains {
    final device = bands;
    if (device == null) return const [];
    final curve = presetCurves[presetName];
    return [
      for (final (i, frequency) in device.frequencies.indexed)
        (curve != null
                ? gainAt(curve, frequency)
                // Saved on a device with other bands: start flat.
                : customGains.length == device.frequencies.length
                ? customGains[i]
                : 0.0)
            .clamp(device.min, device.max),
    ];
  }

  EqualizerState copyWith({
    bool? enabled,
    String? presetName,
    List<double>? customGains,
    double? loudnessGain,
    EqualizerBands? bands,
  }) => EqualizerState(
    enabled: enabled ?? this.enabled,
    presetName: presetName ?? this.presetName,
    customGains: customGains ?? this.customGains,
    loudnessGain: loudnessGain ?? this.loudnessGain,
    bands: bands ?? this.bands,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'presetName': presetName,
    'customGains': customGains,
    'loudnessGain': loudnessGain,
  };

  @override
  List<Object?> get props => [
    enabled,
    presetName,
    customGains,
    loudnessGain,
    bands,
  ];
}
