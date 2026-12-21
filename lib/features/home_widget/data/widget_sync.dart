import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../../core/models/play_queue.dart';
import '../../../core/models/song.dart';
import '../../../core/repositories/music_repository.dart';
import '../widgets/widget_label.dart';
import 'widget_platform.dart';

/// Keeps the home screen widgets in step with the audio service. It follows the
/// service itself, so it works while no screen is open.
class WidgetSync {
  WidgetSync(this._music, this._platform);

  final MusicRepository _music;
  final WidgetPlatform _platform;

  /// A skip changes several things at once; they are sent together.
  static const _wait = Duration(milliseconds: 200);

  final _subscriptions = <StreamSubscription<Object?>>[];
  Timer? _timer;
  Future<void> _sending = Future.value();

  Song? _song;
  bool _playing = false;
  List<String> _next = const [];
  (Song?, bool, String?, String?)? _sent;
  Song? _labelled;
  String? _label;

  void start() {
    _subscriptions.addAll([
      _music.currentSong.listen((song) {
        _song = song;
        _changed();
      }),
      _music.isPlaying.listen((playing) {
        _playing = playing;
        _changed();
      }),
      _music.playQueue.listen((PlayQueue queue) {
        _next = [
          for (final song in queue.songs.skip(queue.index + 1).take(2))
            song.title,
        ];
        _changed();
      }),
    ]);
    // Parks a widget left playing by a process that is gone.
    _changed();
  }

  void _changed() {
    _timer?.cancel();
    _timer = Timer(_wait, () => _sending = _sending.then((_) => _send()));
  }

  Future<void> _send() async {
    final song = _song;
    final next = _next;
    final wanted = (
      song,
      _playing,
      next.elementAtOrNull(0),
      next.elementAtOrNull(1),
    );
    if (wanted == _sent) return;
    try {
      if (song != null && song != _labelled) {
        _label = await _platform.renderLabel(
          WidgetLabel(
            title: song.title,
            artwork: await _decode(await _artwork(song)),
          ),
        );
        _labelled = song;
      }
      await _platform.show(
        playing: wanted.$2,
        title: song?.title,
        artist: song?.artist,
        label: _label,
        next: next,
      );
      _sent = wanted;
    } catch (_) {
      // A widget that cannot be drawn keeps its last picture.
    }
  }

  Future<Uint8List?> _artwork(Song song) async {
    try {
      return await _music.artwork(song);
    } catch (_) {
      // Started by a media button: the artwork channel needs the app's screen.
      return null;
    }
  }

  static Future<ui.Image?> _decode(Uint8List? bytes) async {
    if (bytes == null) return null;
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 200);
      return (await codec.getNextFrame()).image;
    } catch (_) {
      return null;
    }
  }

  Future<void> close() async {
    _timer?.cancel();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }
}
