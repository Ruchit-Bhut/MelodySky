import 'package:hydrated_bloc/hydrated_bloc.dart';

import '../../../core/repositories/music_repository.dart';
import '../models/presets.dart';
import 'equalizer_state.dart';

/// The equalizer and loudness boost, applied live and restored on start.
class EqualizerCubit extends HydratedCubit<EqualizerState> {
  EqualizerCubit(this._repository) : super(const EqualizerState()) {
    if (supported) _restore();
  }

  final MusicRepository _repository;

  bool get supported => _repository.hasEqualizer;

  Future<void> _restore() async {
    try {
      await _repository.setLoudness(state.loudnessGain);
      // Answers only once a song has been loaded.
      final bands = await _repository.equalizerBands();
      if (bands == null || isClosed) return;
      emit(state.copyWith(bands: bands));
      await _apply();
    } catch (error, stackTrace) {
      if (!isClosed) addError(error, stackTrace);
    }
  }

  Future<void> _apply() =>
      _repository.setEqualizer(enabled: state.enabled, gains: state.gains);

  Future<void> setEnabled(bool enabled) {
    emit(state.copyWith(enabled: enabled));
    return _apply();
  }

  Future<void> selectPreset(String name) {
    final keep =
        name != customPreset ||
        state.customGains.length == state.bands?.frequencies.length;
    // Without gains of its own, Custom starts from what is heard now.
    emit(
      state.copyWith(presetName: name, customGains: keep ? null : state.gains),
    );
    return _apply();
  }

  /// Moving any band makes the result the user's own.
  Future<void> setBandGain(int band, double gain) {
    final device = state.bands;
    if (device == null) return Future.value();
    final gains = [...state.gains]..[band] = gain.clamp(device.min, device.max);
    emit(state.copyWith(presetName: customPreset, customGains: gains));
    return _apply();
  }

  Future<void> setLoudness(double gain) {
    emit(
      state.copyWith(loudnessGain: gain.clamp(0, EqualizerState.maxLoudness)),
    );
    return _repository.setLoudness(state.loudnessGain);
  }

  @override
  EqualizerState fromJson(Map<String, dynamic> json) =>
      EqualizerState.fromJson(json);

  @override
  Map<String, dynamic> toJson(EqualizerState state) => state.toJson();
}
