import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/motion.dart';
import 'generated_cover.dart';

/// A round cover that turns while music plays and holds its angle when paused.
///
/// All instances share one angle, so the Hero flight between the nav button and
/// the player does not jump. A covered page's tickers are muted by Flutter.
class RotatingArtwork extends StatefulWidget {
  const RotatingArtwork({
    super.key,
    required this.artwork,
    required this.title,
    required this.spinning,
    required this.period,
  });

  final Uint8List? artwork;

  /// Names the generated cover when there is no artwork.
  final String title;
  final bool spinning;

  /// Time for one full turn.
  final Duration period;

  /// The shared angle, in turns.
  static final turns = ValueNotifier<double>(0);

  /// The frame that last moved the angle, so two instances never add up.
  static Duration? _frame;

  @override
  State<RotatingArtwork> createState() => _RotatingArtworkState();
}

class _RotatingArtworkState extends State<RotatingArtwork>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;

  /// From standing (0) to full speed (1).
  double _speed = 0;
  bool _spin = false;
  static const _ramp = Duration(milliseconds: 300);

  void _onTick(Duration elapsed) {
    final step = elapsed - _last;
    _last = elapsed;
    final change = step.inMicroseconds / _ramp.inMicroseconds;
    _speed = (_speed + (_spin ? change : -change)).clamp(0.0, 1.0);
    if (!_spin && _speed == 0) _ticker.stop();
    final frame = SchedulerBinding.instance.currentFrameTimeStamp;
    if (RotatingArtwork._frame == frame) return;
    RotatingArtwork._frame = frame;
    RotatingArtwork.turns.value =
        (RotatingArtwork.turns.value +
            _speed * step.inMicroseconds / widget.period.inMicroseconds) %
        1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(RotatingArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final still = Motion.of(context).reduced;
    final spin = widget.spinning && !still;
    // A cover that appears while music plays is already turning.
    if (!_mounted && spin) _speed = 1;
    _mounted = true;
    _spin = spin;
    if (still) {
      _ticker.stop();
    } else if (spin && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  bool _mounted = false;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder<double>(
        valueListenable: RotatingArtwork.turns,
        builder: (context, turns, child) => Transform.rotate(
          // A turning letter looks odd, so only real covers turn.
          angle: widget.artwork == null ? 0 : turns * 6.283185307179586,
          child: child,
        ),
        child: ClipOval(
          child: CoverImage(artwork: widget.artwork, title: widget.title),
        ),
      ),
    );
  }
}

/// The cover, or a generated one when there is none or it cannot be decoded.
class CoverImage extends StatelessWidget {
  const CoverImage({
    super.key,
    required this.artwork,
    required this.title,
    this.cacheWidth,
  });

  /// Decodes smaller than the picture, for small covers.
  final int? cacheWidth;
  final Uint8List? artwork;
  final String title;

  @override
  Widget build(BuildContext context) {
    final placeholder = GeneratedCover(title);
    final bytes = artwork;
    return SizedBox.expand(
      child: bytes == null
          ? placeholder
          : Image.memory(
              bytes,
              cacheWidth: cacheWidth,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}
