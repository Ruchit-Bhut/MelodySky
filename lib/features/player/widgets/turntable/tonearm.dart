import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/motion.dart';
import '../../bloc/player_bloc.dart';
import '../../bloc/player_state.dart';
import '../../cubit/seek_drag_cubit.dart';
import '../../cubit/turntable_cubit.dart';

/// Where the arm can be, for a record of [diameter] in the middle of [width].
class ArmGeometry {
  factory ArmGeometry({
    required double width,
    required double top,
    required double diameter,
  }) {
    // Just outside the record's corner, but with the whole base on screen.
    final pivot = Offset(min(width / 2 + diameter * 0.54, width - 30), top);
    final record = Offset(width / 2, top + diameter / 2);
    final toRecord = record - pivot;
    final distance = toRecord.distance;
    final length = diameter * 0.84;
    // The angle at the pivot that puts the needle on the outer groove.
    final outer = diameter / 2 * 0.9;
    final spread = acos(
      ((distance * distance + length * length - outer * outer) /
              (2 * distance * length))
          .clamp(-1.0, 1.0),
    );
    return ArmGeometry._(pivot, length, toRecord.direction - spread);
  }

  const ArmGeometry._(this.pivot, this.length, this.outerAngle);

  final Offset pivot;

  /// From the pivot to the needle.
  final double length;

  /// The direction to the outer groove, clockwise from pointing right.
  final double outerAngle;

  static const _travel = 12 * pi / 180;
  static const _hop = 2 * pi / 180;

  /// Parked on the rest, nearly straight down, clear of the record.
  static const restAngle = 88 * pi / 180;

  /// [down] is 0 at rest and 1 on the record; [progress] is through the song.
  double angle(double down, double progress) {
    final playing = outerAngle + _travel * progress;
    // Swings a little wide on the way, as a lifted arm does.
    return restAngle + (playing - restAngle) * down - _hop * sin(pi * down);
  }

  Offset needle(double down, double progress) =>
      pivot + Offset.fromDirection(angle(down, progress), length);
}

/// The arm, moving as [TurntableCubit] says.
class Tonearm extends StatefulWidget {
  const Tonearm({super.key, required this.geometry, required this.flipping});

  /// The record's flip while it is under way; the arm stays clear until then.
  final Future<void>? Function() flipping;

  final ArmGeometry geometry;

  @override
  State<Tonearm> createState() => _TonearmState();
}

class _TonearmState extends State<Tonearm> with TickerProviderStateMixin {
  static const _raise = Duration(milliseconds: 100);
  static const _drop = Duration(milliseconds: 120);
  static const _swingIn = Duration(milliseconds: 650);
  static const _swingOut = Duration(milliseconds: 600);
  static const _toStart = Duration(milliseconds: 350);
  static const _glide = Duration(milliseconds: 250);
  static const _clear = Duration(milliseconds: 250);

  /// 0 at rest, 1 over the record.
  late final AnimationController _down;

  /// The needle raised off the record.
  late final AnimationController _lift;

  /// How far into the grooves, 0 to 1.
  late final AnimationController _groove;

  @override
  void initState() {
    super.initState();
    _down = AnimationController(
      vsync: this,
      value: switch (context.read<TurntableCubit>().state.arm) {
        ArmState.onRecord || ArmState.movingIn => 1,
        ArmState.rest || ArmState.movingOut => 0,
      },
    );
    _lift = AnimationController(vsync: this);
    _groove = AnimationController(vsync: this, value: _progress);
  }

  /// The newest move; an older one stops where it is.
  int _move = 0;

  double get _progress {
    final player = context.read<PlayerBloc>().state;
    final drag = context.read<SeekDragCubit>().state;
    final total = player.duration.inMilliseconds;
    final at = drag.isDragging ? drag.dragPosition : player.position;
    return total == 0 ? 0 : (at.inMilliseconds / total).clamp(0, 1).toDouble();
  }

  Duration _time(Duration duration) =>
      Motion.of(context).reduced ? Duration.zero : duration;

  Future<void> _follow(ArmState arm) async {
    if (arm == ArmState.rest || arm == ArmState.onRecord) return;
    final move = ++_move;
    final turntable = context.read<TurntableCubit>();
    final reduced = Motion.of(context).reduced;
    Future<void> to(
      AnimationController controller,
      double value,
      Duration duration, [
      Curve curve = Motion.standard,
    ]) => controller.animateTo(
      value,
      duration: reduced ? Duration.zero : duration,
      curve: curve,
    );
    final inward = arm == ArmState.movingIn;
    // From rest the arm is in the air already.
    if (inward && _down.value == 0) {
      _lift.value = 1;
    } else {
      await to(_lift, 1, _raise);
      if (move != _move) return;
    }
    final flipping = widget.flipping();
    if (inward && flipping != null) {
      // Out of the way while the record turns over.
      await to(_down, 0, _clear, Curves.easeInOutCubic);
      if (move != _move) return;
      await flipping;
      if (!mounted || move != _move) return;
    }
    if (inward) {
      await Future.wait([
        to(_down, 1, _swingIn, Curves.easeInOutCubic),
        to(_groove, _progress, _toStart),
      ]);
      if (move != _move) return;
      await to(_lift, 0, _drop);
      if (move != _move) return;
      HapticFeedback.lightImpact();
    } else {
      await to(_down, 0, _swingOut, Curves.easeInOutCubic);
      if (move != _move) return;
      _lift.value = 0;
    }
    turntable.settled();
  }

  /// Follows the song, or the finger while it seeks.
  void _track() {
    // A move under way ends at the right place by itself.
    if (context.read<TurntableCubit>().state.arm == ArmState.movingIn) return;
    final target = _progress;
    if (context.read<SeekDragCubit>().state.isDragging) {
      _groove.value = target;
    } else if ((target - _groove.value).abs() * 12 > 0.1) {
      // More than a tenth of a degree, to spare repaints.
      _groove.animateTo(target, duration: _time(_glide));
    }
  }

  @override
  void dispose() {
    _down.dispose();
    _lift.dispose();
    _groove.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return MultiBlocListener(
      listeners: [
        BlocListener<TurntableCubit, TurntableState>(
          listener: (context, state) => _follow(state.arm),
        ),
        BlocListener<PlayerBloc, PlayerState>(
          listenWhen: (previous, current) =>
              previous.position != current.position ||
              previous.duration != current.duration,
          listener: (context, state) => _track(),
        ),
        BlocListener<SeekDragCubit, SeekDragState>(
          listener: (context, state) => _track(),
        ),
      ],
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: TonearmPainter(
              geometry: widget.geometry,
              down: _down,
              lift: _lift,
              groove: _groove,
              accent: accent,
            ),
          ),
        ),
      ),
    );
  }
}

/// A brushed metal arm, its base, rest post and shadow.
class TonearmPainter extends CustomPainter {
  TonearmPainter({
    required this.geometry,
    required this.down,
    required this.lift,
    required this.groove,
    required this.accent,
  }) : super(repaint: Listenable.merge([down, lift, groove]));

  final ArmGeometry geometry;
  final Animation<double> down;
  final Animation<double> lift;
  final Animation<double> groove;

  /// The cartridge, the only orange on the arm.
  final Color accent;

  static Paint _fill(Color color) => Paint()..color = color;

  static Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..color = color;

  static Paint _blurred(double opacity, double sigma) => Paint()
    ..color = Color.fromRGBO(0, 0, 0, opacity)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, sigma);

  /// The tube, drawn pointing down, with its S bend near the end. It bends
  /// towards the record, so a parked arm stays on the screen.
  static Path _tube(double length) => Path()
    ..moveTo(0, -18)
    ..lineTo(0, length * 0.62)
    ..cubicTo(
      length * -0.075,
      length * 0.72,
      length * -0.05,
      length * 0.82,
      0,
      length - 26,
    );

  /// Narrower where it meets the tube.
  static Path _shell(double length) => Path()
    ..moveTo(-5, length - 30)
    ..lineTo(5, length - 30)
    ..quadraticBezierTo(7, length - 30, 7.3, length - 27)
    ..lineTo(8, length - 5)
    ..quadraticBezierTo(8, length - 2, 5, length - 2)
    ..lineTo(-5, length - 2)
    ..quadraticBezierTo(-8, length - 2, -8, length - 5)
    ..lineTo(-7.3, length - 27)
    ..quadraticBezierTo(-7, length - 30, -5, length - 30)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final pivot = geometry.pivot;
    final length = geometry.length;
    final angle = geometry.angle(down.value, groove.value);
    final tube = _tube(length);
    final shell = _shell(length);

    // The rest post stays where the headshell parks.
    final post =
        pivot + Offset.fromDirection(ArmGeometry.restAngle, length - 16);
    canvas.drawCircle(post + const Offset(1, 3), 5, _blurred(0.25, 2));
    canvas.drawCircle(post, 5, _fill(AppColors.armBase));
    canvas.drawCircle(
      post - const Offset(1.5, 1.5),
      1.5,
      _fill(const Color(0x40FFFFFF)),
    );

    canvas.drawCircle(pivot + const Offset(0, 3), 28, _blurred(0.25, 5));
    canvas.drawCircle(pivot, 28, _fill(AppColors.armBase));
    canvas.drawArc(
      Rect.fromCircle(center: pivot, radius: 27.5),
      pi,
      pi / 2,
      false,
      _stroke(const Color(0x26FFFFFF), 1),
    );
    canvas.drawCircle(pivot, 18, _fill(AppColors.armRing));

    // Turns the canvas so that down is along the arm.
    void place(Offset at) {
      canvas.translate(at.dx, at.dy);
      canvas.rotate(angle - pi / 2);
      canvas.scale(1 + 0.02 * lift.value);
    }

    // The higher the arm, the further and fainter its shadow.
    final up = lift.value;
    final shadow = 0.18 - 0.06 * up;
    canvas.save();
    place(pivot + Offset(6 + 4 * up, 10 + 6 * up));
    canvas.drawPath(
      tube,
      _blurred(shadow, 3.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8,
    );
    canvas.drawPath(shell, _blurred(shadow, 3.5));
    canvas.restore();

    canvas.save();
    place(pivot);
    // Counterweight, behind the pivot.
    canvas.drawRRect(
      RRect.fromLTRBR(-11, -38, 11, -20, const Radius.circular(4)),
      _fill(AppColors.armRing),
    );
    canvas.drawLine(
      const Offset(-8, -36.5),
      const Offset(8, -36.5),
      _stroke(const Color(0x59FFFFFF), 1.5),
    );
    // Rounded metal: dark edges to a bright line, following the bend.
    canvas.drawPath(tube, _stroke(AppColors.armOutline, 9));
    canvas.drawPath(tube, _stroke(AppColors.armShade, 7));
    canvas.drawPath(tube, _stroke(AppColors.armBody, 4.5));
    canvas.drawPath(
      tube.shift(const Offset(-0.7, 0)),
      _stroke(AppColors.armShine, 2),
    );
    // Finger lift, headshell, cartridge and needle.
    canvas.drawLine(
      Offset(7, length - 20),
      Offset(13, length - 23),
      _stroke(AppColors.armBody, 2),
    );
    canvas.drawPath(shell, _fill(AppColors.headshell));
    canvas.drawPath(shell, _stroke(const Color(0x40FFFFFF), 1));
    canvas.drawRRect(
      RRect.fromLTRBR(
        -4,
        length - 13,
        4,
        length - 7,
        const Radius.circular(1.5),
      ),
      _fill(accent),
    );
    canvas.drawLine(
      Offset(0, length - 7),
      Offset(0, length),
      _stroke(AppColors.armShine, 2),
    );
    canvas.restore();

    canvas.drawCircle(pivot, 7, _fill(AppColors.armCap));
    canvas.drawCircle(
      pivot - const Offset(2.5, 2.5),
      1.8,
      _fill(const Color(0xFFFFFFFF)),
    );
  }

  @override
  bool shouldRepaint(TonearmPainter old) =>
      old.geometry.pivot != geometry.pivot ||
      old.geometry.length != geometry.length ||
      old.geometry.outerAngle != geometry.outerAngle ||
      old.accent != accent;
}
