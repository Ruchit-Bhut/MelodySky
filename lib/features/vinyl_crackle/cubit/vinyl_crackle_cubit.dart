import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

import '../../../core/repositories/music_repository.dart';
import '../data/crackle_engine.dart';

class VinylCrackleState extends Equatable {
  const VinylCrackleState({
    this.enabled = false,
    this.intensity = 40,
    this.available = false,
  });

  final bool enabled;

  /// 0 to 100.
  final int intensity;

  /// The sound file is in the app. Not kept: it is found at every start.
  final bool available;

  VinylCrackleState copyWith({
    bool? enabled,
    int? intensity,
    bool? available,
  }) => VinylCrackleState(
    enabled: enabled ?? this.enabled,
    intensity: intensity ?? this.intensity,
    available: available ?? this.available,
  );

  @override
  List<Object?> get props => [enabled, intensity, available];
}

/// Vinyl crackle: on while the music plays, and only then.
class VinylCrackleCubit extends HydratedCubit<VinylCrackleState> {
  VinylCrackleCubit(this._repository, this._engine)
    : super(const VinylCrackleState()) {
    _start();
  }

  final MusicRepository _repository;
  final CrackleEngine _engine;
  StreamSubscription<bool>? _playing;
  Timer? _preview;
  bool _isPlaying = false;

  /// The intensity as a volume: 0 to 0.35.
  static double volumeFor(int intensity) => intensity.clamp(0, 100) * 0.0035;

  Future<void> _start() async {
    final available = await _engine.load();
    if (isClosed) return;
    emit(state.copyWith(available: available));
    if (!available) return;
    _playing = _repository.isPlaying.distinct().listen((playing) {
      _isPlaying = playing;
      _apply();
    });
    _apply();
  }

  void _apply() {
    final on = state.enabled && state.available && _isPlaying;
    unawaited(_engine.fadeTo(on ? volumeFor(state.intensity) : 0));
  }

  void setEnabled(bool value) {
    emit(state.copyWith(enabled: value));
    _apply();
  }

  void setIntensity(int value) {
    emit(state.copyWith(intensity: value.clamp(0, 100)));
    _apply();
  }

  /// Three seconds of it, music or not.
  void preview() {
    if (!state.available) return;
    unawaited(_engine.fadeTo(volumeFor(state.intensity)));
    _preview?.cancel();
    _preview = Timer(const Duration(seconds: 3), _apply);
  }

  @override
  VinylCrackleState? fromJson(Map<String, dynamic> json) => VinylCrackleState(
    enabled: json['enabled'] == true,
    intensity: json['intensity'] is int
        ? (json['intensity'] as int).clamp(0, 100)
        : 40,
  );

  @override
  Map<String, dynamic>? toJson(VinylCrackleState state) => {
    'enabled': state.enabled,
    'intensity': state.intensity,
  };

  @override
  Future<void> close() async {
    _preview?.cancel();
    await _playing?.cancel();
    await _engine.dispose();
    return super.close();
  }
}
