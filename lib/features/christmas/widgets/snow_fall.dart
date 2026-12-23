import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'christmas_scope.dart';

/// Snow drifting down the whole screen. It never takes a touch.
class SnowFall extends StatelessWidget {
  const SnowFall({super.key});

  @override
  Widget build(BuildContext context) {
    if (!christmasOn(context)) return const SizedBox.shrink();
    // The player and other pages are calm: the snow fades as they open.
    final covered = ModalRoute.of(context)?.secondaryAnimation;
    return covered == null
        ? const _Fall()
        : FadeTransition(
            opacity: ReverseAnimation(covered),
            child: const _Fall(),
          );
  }
}

class _Fall extends StatefulWidget {
  const _Fall();

  @override
  State<_Fall> createState() => _FallState();
}

class _FallState extends State<_Fall> with SingleTickerProviderStateMixin {
  // Time only ever grows, so nothing jumps back as a loop would.
  final _seconds = ValueNotifier<double>(0);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
      (elapsed) => _seconds.value = elapsed.inMicroseconds / 1e6,
    )..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    return super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _FlakePainter(_seconds),
        ),
      ),
    );
  }
}

/// Far flakes are small, faint and slow; near ones are big, soft and quick,
/// which gives the snow depth.
class _Layer {
  const _Layer(this.count, this.radius, this.speed, this.alpha, this.blur);

  final int count;
  final (double, double) radius;
  final double speed;
  final double alpha;
  final double blur;
}

class _FlakePainter extends CustomPainter {
  _FlakePainter(this.seconds) : super(repaint: seconds);

  final ValueNotifier<double> seconds;

  static const _layers = [
    _Layer(34, (0.7, 1.3), 22, 0.55, 0),
    _Layer(20, (1.5, 2.4), 38, 0.7, 0.7),
    _Layer(9, (3.2, 4.6), 62, 0.5, 2.2),
  ];

  // The same number always gives the same value between 0 and 1.
  static double _random(int n) => (sin(n * 12.9898) * 43758.5453) % 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    final t = seconds.value;
    // A slow breeze that pushes every flake the same way, now and then.
    final wind = sin(t * 0.17) * 22 + 10;
    var n = 0;
    for (final layer in _layers) {
      final paint = Paint()
        ..color = Color(0xFFF6F9FF).withValues(alpha: layer.alpha);
      if (layer.blur > 0) {
        paint.maskFilter = MaskFilter.blur(BlurStyle.normal, layer.blur);
      }
      final span = size.height + 40;
      for (var i = 0; i < layer.count; i++, n++) {
        final r =
            layer.radius.$1 +
            _random(n * 5 + 1) * (layer.radius.$2 - layer.radius.$1);
        final speed = layer.speed * (0.85 + _random(n * 5 + 2) * 0.3);
        final y = (t * speed + _random(n * 5 + 3) * span) % span - 20;
        final sway =
            sin(t * (0.4 + _random(n * 5 + 4) * 0.5) + n) * (6 + r * 3);
        final x =
            _random(n * 5) * (size.width + 60) -
            30 +
            sway +
            wind * (0.4 + r / 5);
        canvas.drawCircle(Offset(x, y), r, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_FlakePainter old) => false;
}
