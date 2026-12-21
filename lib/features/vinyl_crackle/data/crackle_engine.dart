import 'package:just_audio/just_audio.dart';

/// The crackle loop, played beside the music.
abstract interface class CrackleEngine {
  /// False when the sound file is not in the app.
  Future<bool> load();

  /// Moves the volume to [volume] over 300 ms; zero ends in a pause.
  Future<void> fadeTo(double volume);

  Future<void> dispose();
}

class JustAudioCrackle implements CrackleEngine {
  static const asset = 'assets/audio/vinyl_crackle.mp3';

  // No session activation and no interruption handling: the crackle must not
  // take audio focus from the music, nor pause or duck it.
  final _player = AudioPlayer(
    handleInterruptions: false,
    handleAudioSessionActivation: false,
  );

  /// Each fade is a run; a newer one cancels the older.
  int _run = 0;

  @override
  Future<bool> load() async {
    try {
      await _player.setAsset(asset);
      await _player.setLoopMode(LoopMode.one);
      await _player.setVolume(0);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> fadeTo(double volume) async {
    final run = ++_run;
    final from = _player.volume;
    // Not awaited: play() completes only when playback stops.
    if (volume > 0 && !_player.playing) _player.play();
    const steps = 10;
    for (var i = 1; i <= steps; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 30));
      if (run != _run) return;
      await _player.setVolume(from + (volume - from) * i / steps);
    }
    if (volume == 0) await _player.pause();
  }

  @override
  Future<void> dispose() => _player.dispose();
}
