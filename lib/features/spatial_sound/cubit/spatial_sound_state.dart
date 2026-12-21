import 'package:equatable/equatable.dart';

import '../data/spatial_sound_platform.dart';

class SpatialSoundState extends Equatable {
  const SpatialSoundState({
    this.enabled = false,
    this.strength = 60,
    this.reverbPreset = ReverbPreset.none,
    this.isSupported = false,
    this.hasEarphones = true,
  });

  /// What the user chose; kept on a phone that cannot do it.
  final bool enabled;

  /// From 0 to 100.
  final int strength;
  final ReverbPreset reverbPreset;
  final bool isSupported;

  /// True until the phone says otherwise, so no hint flashes.
  final bool hasEarphones;

  /// Whether it is changing the sound.
  bool get isOn => enabled && isSupported;

  SpatialSoundState copyWith({
    bool? enabled,
    int? strength,
    ReverbPreset? reverbPreset,
    bool? isSupported,
    bool? hasEarphones,
  }) => SpatialSoundState(
    enabled: enabled ?? this.enabled,
    strength: strength ?? this.strength,
    reverbPreset: reverbPreset ?? this.reverbPreset,
    isSupported: isSupported ?? this.isSupported,
    hasEarphones: hasEarphones ?? this.hasEarphones,
  );

  @override
  List<Object?> get props => [
    enabled,
    strength,
    reverbPreset,
    isSupported,
    hasEarphones,
  ];
}
