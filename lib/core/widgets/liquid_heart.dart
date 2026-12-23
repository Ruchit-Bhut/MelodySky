import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/motion.dart';

/// A heart that fills with liquid, with a wave on top that settles flat when
/// it is full, and drains the same way.
class LiquidHeart extends StatefulWidget {
  const LiquidHeart({
    super.key,
    required this.filled,
    required this.fill,
    required this.outline,
    this.size = 24,
  });

  final bool filled;
  final Color fill;
  final Color outline;
  final double size;

  @override
  State<LiquidHeart> createState() => _LiquidHeartState();
}

class _LiquidHeartState extends State<LiquidHeart>
    with SingleTickerProviderStateMixin {
  late final _level = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
    reverseDuration: const Duration(milliseconds: 650),
    value: widget.filled ? 1 : 0,
  );

  @override
  void didUpdateWidget(LiquidHeart old) {
    super.didUpdateWidget(old);
    if (old.filled == widget.filled) return;
    if (Motion.of(context).reduced) {
      _level.value = widget.filled ? 1 : 0;
    } else {
      widget.filled ? _level.forward() : _level.reverse();
    }
  }

  @override
  void dispose() {
    _level.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _HeartPainter(_level, widget.fill, widget.outline),
    ),
  );
}

class _HeartPainter extends CustomPainter {
  _HeartPainter(this.level, this.fill, this.outline) : super(repaint: level);

  final Animation<double> level;
  final Color fill;
  final Color outline;

  static Path _heart(Size s) {
    final (w, h) = (s.width, s.height);
    return Path()
      ..moveTo(w * 0.5, h * 0.9)
      ..cubicTo(w * -0.12, h * 0.55, w * 0.04, h * 0.06, w * 0.5, h * 0.3)
      ..cubicTo(w * 0.96, h * 0.06, w * 1.12, h * 0.55, w * 0.5, h * 0.9)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = level.value;
    final heart = _heart(size);
    final rise = Curves.easeInOut.transform(t);
    if (t > 0) {
      canvas.save();
      canvas.clipPath(heart);
      // The surface climbs from below the tip to above the notch. The wave is
      // biggest halfway and flat when full or empty.
      final top = size.height * (1.0 - rise * 1.05) + 1;
      final amp = size.height * 0.09 * sin(pi * rise);
      void wave(double phase, Color color) {
        final path = Path()..moveTo(0, size.height + 2);
        for (var x = 0.0; x <= size.width; x += 1) {
          path.lineTo(
            x,
            top + amp * sin(x / size.width * 2 * pi * 1.3 + phase),
          );
        }
        path
          ..lineTo(size.width, size.height + 2)
          ..close();
        canvas.drawPath(path, Paint()..color = color);
      }

      wave(t * 14 + 2, fill.withValues(alpha: 0.5));
      wave(t * 9, fill);
      canvas.restore();
    }
    canvas.drawPath(
      heart,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.08
        ..strokeJoin = StrokeJoin.round
        ..color = Color.lerp(outline, fill, rise)!,
    );
  }

  @override
  bool shouldRepaint(_HeartPainter old) =>
      old.fill != fill || old.outline != outline;
}
