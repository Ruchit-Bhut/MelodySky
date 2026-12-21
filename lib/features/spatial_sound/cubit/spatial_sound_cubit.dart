import 'dart:async';

import 'package:hydrated_bloc/hydrated_bloc.dart';

import '../../../core/repositories/music_repository.dart';
import '../data/spatial_sound_platform.dart';
import 'spatial_sound_state.dart';

/// Spatial sound, restored on start and moved to every new audio session.
class SpatialSoundCubit extends HydratedCubit<SpatialSoundState> {
  SpatialSoundCubit(this._repository, this._platform)
    : super(const SpatialSoundState()) {
    _start();
  }

  final MusicRepository _repository;
  final SpatialSoundPlatform _platform;
  StreamSubscription<int?>? _sessions;
  StreamSubscription<bool>? _earphones;

  Future<void> _start() => _guard(() async {
    final supported = await _platform.isSupported();
    if (isClosed) return;
    emit(state.copyWith(isSupported: supported));
    if (!supported) return;
    await _platform.setSpatialStrength(state.strength * 10);
    await _platform.setReverbPreset(state.reverbPreset);
    await _platform.setSpatialEnabled(state.enabled);
    if (isClosed) return;
    _sessions = _repository.audioSessionId.distinct().listen(_move);
    _earphones = _platform.earphones.listen(
      (has) => emit(state.copyWith(hasEarphones: has)),
      onError: addError,
    );
  });

  // The native side keeps the settings and applies them to the new session.
  Future<void> _move(int? session) => _guard(() async {
    final attached = await _platform.setSession(session);
    if (!isClosed) emit(state.copyWith(isSupported: attached));
  });

  Future<void> setEnabled(bool enabled) {
    emit(state.copyWith(enabled: enabled));
    return _guard(() => _platform.setSpatialEnabled(enabled));
  }

  Future<void> setStrength(int percent) {
    emit(state.copyWith(strength: percent.clamp(0, 100)));
    return _guard(() => _platform.setSpatialStrength(state.strength * 10));
  }

  Future<void> setReverbPreset(ReverbPreset preset) {
    emit(state.copyWith(reverbPreset: preset));
    return _guard(() => _platform.setReverbPreset(preset));
  }

  Future<void> openSoundSettings() => _guard(_platform.openSoundSettings);

  bool get hasSoundSettings => _platform.hasSoundSettings;

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stackTrace) {
      if (!isClosed) addError(error, stackTrace);
    }
  }

  @override
  Future<void> close() async {
    await _sessions?.cancel();
    await _earphones?.cancel();
    return super.close();
  }

  @override
  SpatialSoundState fromJson(Map<String, dynamic> json) => SpatialSoundState(
    enabled: json['enabled'] == true,
    strength: switch (json['strength']) {
      final int value => value.clamp(0, 100),
      _ => 60,
    },
    reverbPreset:
        ReverbPreset.values.asNameMap()[json['reverbPreset']] ??
        ReverbPreset.none,
  );

  @override
  Map<String, dynamic> toJson(SpatialSoundState state) => {
    'enabled': state.enabled,
    'strength': state.strength,
    'reverbPreset': state.reverbPreset.name,
  };
}
