import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/snow_cubit.dart';
import 'christmas_scope.dart';

/// Dresses the nav bar's pill: snow that piles on top, a snowman and an elf
/// standing on it, and a truck that comes to clear the snow when it is deep.
class ChristmasTrim extends StatelessWidget {
  const ChristmasTrim({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => christmasOn(context)
      ? BlocProvider(
          create: (_) => SnowCubit()..start(),
          child: _Trim(child: child),
        )
      : child;
}

class _Trim extends StatefulWidget {
  const _Trim({required this.child});

  final Widget child;

  @override
  State<_Trim> createState() => _TrimState();
}

class _TrimState extends State<_Trim> with TickerProviderStateMixin {
  late final _dance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();
  late final _drive = AnimationController(
    vsync: this,
    duration: context.read<SnowCubit>().plowTime,
  );

  @override
  void dispose() {
    _dance.dispose();
    _drive.dispose();
    return super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SnowCubit, SnowState>(
      listenWhen: (a, b) => a.plowing != b.plowing,
      listener: (_, state) => state.plowing ? _drive.forward(from: 0) : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: BlocBuilder<SnowCubit, SnowState>(
                builder: (_, snow) => AnimatedBuilder(
                  animation: Listenable.merge([_dance, _drive]),
                  builder: (_, _) => CustomPaint(
                    painter: _TrimPainter(
                      depth: snow.depth,
                      drive: snow.plowing ? _drive.value : null,
                      dance: _dance.value,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrimPainter extends CustomPainter {
  const _TrimPainter({
    required this.depth,
    required this.drive,
    required this.dance,
    this.snowmanAt,
    this.elfAt,
  });

  final double depth;

  /// Where along the snow each one stands, 0 to 1; null leaves it out.
  final double? snowmanAt;
  final double? elfAt;

  /// How far the truck has driven, 0 to 1; null when it is not out.
  final double? drive;

  /// Where the elf and snowman are in their loop, 0 to 1.
  final double dance;

  static const _truck = 60.0;
  static const _blade = 54.0;

  // How deep the snow lies at a place along the bar, 0 to 1 of its depth: it
  // drifts high on the flat top and thins out toward the rounded ends.
  static double _lie(double u) =>
      pow(sin(pi * u.clamp(0.0, 1.0)), 0.4) *
      (0.78 + 0.14 * sin(u * 6.1 + 0.8) + 0.08 * sin(u * 15.7 + 2.1));

  double _height(double u) => (2.5 + 13 * depth) * _lie(u);

  @override
  void paint(Canvas canvas, Size size) {
    final truckX = drive == null
        ? null
        : -_truck + (size.width + _truck) * drive!;
    final left = size.height * 0.35;
    final right = size.width - left;
    _snow(canvas, size, left, right, truckX == null ? null : truckX + _blade);
    // They stand in the snow, so they sink as it deepens.
    for (final (u, paint) in [
      if (snowmanAt != null) (snowmanAt!, _snowman),
      if (elfAt != null) (elfAt!, _elf),
    ]) {
      final foot = Offset(left + u * (right - left), 5 - _height(u) * 0.7);
      canvas.save();
      canvas.translate(foot.dx, foot.dy);
      canvas.scale(0.85);
      paint(canvas);
      canvas.restore();
    }
    if (truckX != null) _lorry(canvas, Offset(truckX, 3), drive!);
  }

  // Only what the blade has not passed is drawn while the truck is out.
  void _snow(
    Canvas canvas,
    Size size,
    double left,
    double right,
    double? bladeX,
  ) {
    final path = Path()..moveTo(left, 5);
    for (var x = left; x <= right; x += 2) {
      path.lineTo(x, 5 - _height((x - left) / (right - left)));
    }
    path
      ..lineTo(right, 5)
      ..close();
    canvas.save();
    if (bladeX != null) {
      canvas.clipRect(Rect.fromLTRB(bladeX, -60, size.width + 60, 10));
    }
    final top = 5 - _height(0.5);
    canvas
      ..drawShadow(path, const Color(0xFF7F95B2), 1.2, false)
      ..drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, top), const Offset(0, 5), [
            const Color(0xFFFFFFFF),
            const Color(0xFFD9E4F2),
          ]),
      );
    canvas.restore();
  }

  void _lorry(Canvas canvas, Offset at, double progress) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    final red = Paint()..color = const Color(0xFFC0392B);
    final dark = Paint()..color = const Color(0xFF263238);
    // Snow pushed along in front of the blade.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(_blade + 4, -5),
        width: 8 + 14 * progress,
        height: 8 + 12 * progress,
      ),
      Paint()..color = Colors.white,
    );
    canvas
      ..drawRRect(
        RRect.fromLTRBR(0, -20, 30, -8, const Radius.circular(2)),
        red,
      )
      ..drawRRect(
        RRect.fromLTRBR(30, -26, 46, -8, const Radius.circular(3)),
        red,
      )
      ..drawRect(
        const Rect.fromLTRB(34, -23, 43, -15),
        Paint()..color = const Color(0xFFBFE3F5),
      )
      ..drawRRect(
        RRect.fromLTRBR(48, -20, 54, -3, const Radius.circular(2)),
        Paint()..color = const Color(0xFFF2B01E),
      )
      ..drawRect(const Rect.fromLTRB(44, -12, 49, -9), dark);
    for (final x in const [10.0, 38.0]) {
      canvas
        ..drawCircle(Offset(x, -5), 5, dark)
        ..drawCircle(Offset(x, -5), 2, Paint()..color = Colors.grey);
    }
    // The beacon flashes.
    final lit = (progress * 24).floor().isEven;
    canvas.drawCircle(
      const Offset(38, -29),
      2.6,
      Paint()..color = lit ? const Color(0xFFFFB300) : const Color(0xFF6D4C00),
    );
    canvas.restore();
  }

  void _snowman(Canvas canvas) {
    canvas.save();
    canvas.rotate(sin(dance * 2 * pi) * 0.06);
    final white = Paint()..color = Colors.white;
    final dark = Paint()..color = const Color(0xFF263238);
    final wave = sin(dance * 2 * pi * 2) * 0.5;
    final arm = Paint()
      ..color = const Color(0xFF6D4C41)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(
        const Offset(5, -23),
        Offset(5 + 11 * cos(-0.6 + wave), -23 + 11 * sin(-0.6 + wave)),
        arm,
      )
      ..drawLine(const Offset(-5, -23), const Offset(-15, -19), arm)
      ..drawCircle(const Offset(0, -9), 9, white)
      ..drawCircle(const Offset(0, -23), 7, white)
      ..drawCircle(const Offset(0, -35), 5.5, white)
      ..drawRect(const Rect.fromLTRB(-4.5, -46, 4.5, -39), dark)
      ..drawRect(const Rect.fromLTRB(-7, -40, 7, -38.5), dark)
      ..drawLine(
        const Offset(-6, -30),
        const Offset(6, -30),
        Paint()
          ..color = const Color(0xFFC0392B)
          ..strokeWidth = 2.6,
      )
      ..drawPath(
        Path()
          ..moveTo(0, -35)
          ..lineTo(7, -34)
          ..lineTo(0, -33)
          ..close(),
        Paint()..color = const Color(0xFFF57C00),
      )
      ..drawCircle(const Offset(-2, -37), 0.9, dark)
      ..drawCircle(const Offset(2, -37), 0.9, dark)
      ..drawCircle(const Offset(0, -24), 1, dark)
      ..drawCircle(const Offset(0, -20), 1, dark);
    canvas.restore();
  }

  void _elf(Canvas canvas) {
    // A little hop, twice a loop.
    final hop = -sin(dance * 2 * pi * 2).abs() * 3;
    canvas.save();
    canvas.translate(0, hop);
    final green = Paint()..color = const Color(0xFF2E8B57);
    final red = Paint()..color = const Color(0xFFC0392B);
    final skin = Paint()..color = const Color(0xFFF5CBA7);
    canvas
      ..drawRect(const Rect.fromLTRB(-5, -9, -1, 0), red)
      ..drawRect(
        const Rect.fromLTRB(1, -9, 5, 0),
        Paint()..color = Colors.white,
      )
      ..drawRRect(
        RRect.fromLTRBR(-7, -22, 7, -8, const Radius.circular(3)),
        green,
      )
      ..drawRect(
        const Rect.fromLTRB(-7, -16, 7, -14),
        Paint()..color = const Color(0xFFF2B01E),
      )
      ..drawCircle(const Offset(0, -27), 5, skin)
      ..drawPath(
        Path()
          ..moveTo(-5.5, -28)
          ..lineTo(0, -44)
          ..lineTo(5.5, -28)
          ..close(),
        red,
      )
      ..drawCircle(const Offset(0, -44), 2, Paint()..color = Colors.white)
      ..drawPath(
        Path()
          ..moveTo(5, -27)
          ..lineTo(9.5, -30)
          ..lineTo(5, -24)
          ..close(),
        skin,
      )
      ..drawCircle(
        const Offset(-1.8, -27),
        0.8,
        Paint()..color = const Color(0xFF263238),
      )
      ..drawCircle(
        const Offset(1.8, -27),
        0.8,
        Paint()..color = const Color(0xFF263238),
      );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TrimPainter old) =>
      old.depth != depth ||
      old.drive != drive ||
      old.dance != dance ||
      old.snowmanAt != snowmanAt;
}

/// Snow on a search bar with the snowman and the elf standing in it. They
/// stand on the right, where the title leaves room. [visible] fades them out
/// as the bar shrinks to a button.
class ChristmasTopper extends StatelessWidget {
  const ChristmasTopper({
    super.key,
    required this.visible,
    required this.child,
  });

  final double visible;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      christmasOn(context) ? _Topper(visible: visible, child: child) : child;
}

class _Topper extends StatefulWidget {
  const _Topper({required this.visible, required this.child});

  final double visible;
  final Widget child;

  @override
  State<_Topper> createState() => _TopperState();
}

class _TopperState extends State<_Topper> with SingleTickerProviderStateMixin {
  late final _dance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _dance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    // Tight, so the bar keeps the size it was given.
    fit: StackFit.expand,
    clipBehavior: Clip.none,
    children: [
      widget.child,
      if (widget.visible > 0)
        Positioned.fill(
          child: IgnorePointer(
            child: Opacity(
              opacity: widget.visible,
              child: AnimatedBuilder(
                animation: _dance,
                builder: (_, _) => CustomPaint(
                  painter: _TrimPainter(
                    // A settled drift; the truck only works the nav bar.
                    depth: 0.55,
                    drive: null,
                    dance: _dance.value,
                    snowmanAt: 0.68,
                    elfAt: 0.86,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
