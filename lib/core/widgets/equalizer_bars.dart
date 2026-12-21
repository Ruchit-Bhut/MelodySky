import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/motion.dart';

/// Three bars that move while music plays and hold still when paused.
class EqualizerBars extends StatefulWidget {
  const EqualizerBars({super.key, required this.playing, this.size = 24});

  final bool playing;
  final double size;

  @override
  State<EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<EqualizerBars>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(EqualizerBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.playing && !Motion.of(context).reduced) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Semantics(
      label: widget.playing ? 'Playing' : 'Paused',
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _Bars(_controller, Theme.of(context).colorScheme.primary),
      ),
    ),
  );
}

class _Bars extends CustomPainter {
  _Bars(this.time, this.color) : super(repaint: time);

  final Animation<double> time;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 24 by 24 grid.
    canvas.scale(size.width / 24);
    final paint = Paint()..color = color;
    for (var i = 0; i < 3; i++) {
      final wave = sin((time.value + i * 0.37) * 2 * pi);
      final height = 24 * (0.45 + 0.25 * wave);
      canvas.drawRRect(
        RRect.fromLTRBR(
          4.0 + i * 6,
          20 - height,
          8.0 + i * 6,
          20,
          const Radius.circular(1.5),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Bars oldDelegate) => oldDelegate.color != color;
}
