import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/motion.dart';
import '../../../core/utils/format.dart';
import '../bloc/player_bloc.dart';
import '../bloc/player_event.dart';
import '../bloc/player_state.dart';
import '../../practice/cubit/practice_cubit.dart';
import '../cubit/seek_drag_cubit.dart';

/// A straight line through the song, with the time under each end.
class SeekBar extends StatefulWidget {
  const SeekBar({super.key});

  static const trackKey = Key('seek track');

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> with TickerProviderStateMixin {
  static const _step = Duration(seconds: 10);
  static const _growTime = Duration(milliseconds: 180);
  static const _shrinkTime = Duration(milliseconds: 220);

  /// 0 is the thin line, 1 the thick one with its thumb.
  late final AnimationController _grow;

  /// How fast the finger is going, -1 to 1. The bar leans into the move and
  /// swings back to level when the finger lifts.
  late final AnimationController _tilt = AnimationController(
    vsync: this,
    lowerBound: -1,
    upperBound: 1,
    value: 0,
  );
  Duration? _lastStamp;

  /// A finger is on the bar.
  bool _held = false;

  /// A tap is showing the thick bar by itself.
  bool _pulsing = false;
  double _width = 1;

  /// A practice flag being dragged: true for A, false for B, null for none.
  bool? _flag;

  @override
  void initState() {
    super.initState();
    _grow = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _grow.dispose();
    _tilt.dispose();
    super.dispose();
  }

  PlayerBloc get _player => context.read<PlayerBloc>();

  Duration _at(double dx) =>
      _player.state.duration * (dx / _width).clamp(0.0, 1.0);

  void _seek(Duration target) {
    final duration = _player.state.duration;
    if (duration == Duration.zero) return;
    if (target < Duration.zero) target = Duration.zero;
    if (target > duration) target = duration;
    _player.add(SeekRequested(target));
  }

  TickerFuture _animate(double to) => _grow.animateTo(
    to,
    duration: Motion.of(context).reduced
        ? Duration.zero
        : (to == 1 ? _growTime : _shrinkTime),
    curve: Curves.easeOutCubic,
  );

  void _touch() {
    _pulsing = false;
    HapticFeedback.selectionClick();
    setState(() => _held = true);
    _animate(1);
  }

  void _release() {
    setState(() => _held = false);
    // A tap also ends the drag that never was; it shrinks by itself.
    if (!_pulsing) _animate(0);
  }

  void _tap(double dx) {
    _seek(_at(dx));
    _pulsing = true;
    setState(() => _held = false);
    _animate(1).then((_) {
      if (!mounted) return;
      _pulsing = false;
      _animate(0);
    });
  }

  /// The practice flag under [dx], if any.
  bool? _flagAt(double dx) {
    final practice = context.read<PracticeCubit>().state;
    final total = _player.state.duration.inMilliseconds;
    if (!practice.active || total == 0) return null;
    double x(Duration? d) =>
        d == null ? -999 : d.inMilliseconds / total * _width;
    final (da, db) = ((x(practice.a) - dx).abs(), (x(practice.b) - dx).abs());
    if (min(da, db) > 22) return null;
    return da <= db;
  }

  void _start(DragStartDetails details) {
    _lastStamp = details.sourceTimeStamp;
    _flag = _flagAt(details.localPosition.dx);
    if (_flag != null) return;
    if (_player.state.duration == Duration.zero) return;
    context.read<SeekDragCubit>().start(_at(details.localPosition.dx));
  }

  void _lean(DragUpdateDetails details) {
    final now = details.sourceTimeStamp;
    final before = _lastStamp;
    _lastStamp = now;
    if (before == null || now == null || now <= before) return;
    final speed = details.delta.dx / ((now - before).inMicroseconds / 1e6);
    // 2500 px/s is a quick scrub, which leans it all the way.
    final target = (speed / 2500).clamp(-1.0, 1.0);
    _tilt.value += (target - _tilt.value) * 0.3;
  }

  void _update(DragUpdateDetails details) {
    _lean(details);
    final flag = _flag;
    if (flag != null) {
      context.read<PracticeCubit>().moveFlag(
        a: flag,
        to: _at(details.localPosition.dx),
      );
      return;
    }
    final drag = context.read<SeekDragCubit>();
    final before = drag.state.dragPosition.inSeconds ~/ _step.inSeconds;
    drag.update(_at(details.localPosition.dx));
    // A tick for every 10 s the finger passes.
    if (drag.state.dragPosition.inSeconds ~/ _step.inSeconds != before) {
      HapticFeedback.selectionClick();
    }
  }

  void _end() {
    _release();
    _tilt.animateTo(
      0,
      duration: Motion.of(context).reduced
          ? Duration.zero
          : const Duration(milliseconds: 500),
      curve: Curves.elasticOut,
    );
    if (_flag != null) {
      _flag = null;
      return;
    }
    final target = context.read<SeekDragCubit>().end();
    if (target != null) _seek(target);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = TextStyle(
      fontSize: 12,
      color: colors.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final (flagA, flagB) = context.select(
      (PracticeCubit c) => (c.state.a, c.state.b),
    );
    return BlocSelector<
      PlayerBloc,
      PlayerState,
      ({Duration position, Duration duration})
    >(
      selector: (state) => (position: state.position, duration: state.duration),
      builder: (context, times) => BlocBuilder<SeekDragCubit, SeekDragState>(
        builder: (context, drag) {
          final at = drag.isDragging ? drag.dragPosition : times.position;
          final total = times.duration.inMilliseconds;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: .min,
              children: [
                Semantics(
                  slider: true,
                  label: 'Position in the song',
                  value: formatTime(at),
                  increasedValue: formatTime(at + _step),
                  decreasedValue: formatTime(at - _step),
                  onIncrease: () => _seek(at + _step),
                  onDecrease: () => _seek(at - _step),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      _width = box.maxWidth;
                      return GestureDetector(
                        key: SeekBar.trackKey,
                        behavior: HitTestBehavior.opaque,
                        excludeFromSemantics: true,
                        onTapUp: (d) => _tap(d.localPosition.dx),
                        onHorizontalDragDown: (_) => _touch(),
                        onHorizontalDragStart: _start,
                        onHorizontalDragUpdate: _update,
                        onHorizontalDragEnd: (_) => _end(),
                        onHorizontalDragCancel: _end,
                        // A fixed height, so the line never moves as it grows.
                        child: CustomPaint(
                          size: Size(box.maxWidth, 40),
                          painter: SeekTrackPainter(
                            progress: total == 0
                                ? 0
                                : (at.inMilliseconds / total).clamp(0, 1),
                            grow: _grow,
                            tilt: _tilt,
                            track: colors.outline,
                            active: colors.primary,
                            border: colors.surface,
                            flagA: total == 0 || flagA == null
                                ? null
                                : flagA.inMilliseconds / total,
                            flagB: total == 0 || flagB == null
                                ? null
                                : flagB.inMilliseconds / total,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: .spaceBetween,
                  children: [
                    Text(
                      formatTime(at),
                      semanticsLabel: 'Elapsed ${formatTime(at)}',
                      style: _held
                          ? style.copyWith(
                              color: colors.onSurface,
                              fontWeight: FontWeight.w600,
                            )
                          : style,
                    ),
                    Text(
                      formatTime(times.duration),
                      semanticsLabel: 'Length ${formatTime(times.duration)}',
                      style: style,
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class SeekTrackPainter extends CustomPainter {
  SeekTrackPainter({
    required this.progress,
    required this.grow,
    required this.track,
    required this.active,
    required this.border,
    this.tilt,
    this.flagA,
    this.flagB,
  }) : super(repaint: tilt == null ? grow : Listenable.merge([grow, tilt]));

  final double progress;
  final Animation<double> grow;

  /// How far the bar leans, -1 to 1; null for level.
  final Animation<double>? tilt;
  final Color track;
  final Color active;

  /// Around the thumb, so it stands out on the thick track.
  final Color border;

  /// Practice loop ends, as a share of the song.
  final double? flagA;
  final double? flagB;

  static const _flag = Color(0xFFDD5A2B);

  /// 4 px at rest, 10 while touched.
  double get thickness => 4 + 6 * grow.value;

  @override
  void paint(Canvas canvas, Size size) {
    // At most 3 degrees, so the ends move less than 9 px.
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate((tilt?.value ?? 0) * 0.05)
      ..translate(-size.width / 2, -size.height / 2);
    _draw(canvas, size);
    canvas.restore();
  }

  void _draw(Canvas canvas, Size size) {
    final y = size.height / 2;
    final half = thickness / 2;
    void bar(double width, Color color) => canvas.drawRRect(
      RRect.fromLTRBR(0, y - half, width, y + half, Radius.circular(half)),
      Paint()..color = color,
    );
    bar(size.width, track);
    final (fa, fb) = (flagA, flagB);
    if (fa != null && fb != null) {
      canvas.drawRect(
        Rect.fromLTRB(size.width * fa, y - half, size.width * fb, y + half),
        Paint()..color = _flag.withValues(alpha: 0.35),
      );
    }
    bar(size.width * progress, active);
    void flag(double at, {required bool left}) {
      final x = size.width * at;
      final paint = Paint()..color = _flag;
      canvas.drawLine(
        Offset(x, 2),
        Offset(x, size.height - 2),
        paint..strokeWidth = 2,
      );
      // A small pennant, pointing into the loop.
      canvas.drawPath(
        Path()
          ..moveTo(x, 2)
          ..lineTo(x + (left ? 9 : -9), 7)
          ..lineTo(x, 12)
          ..close(),
        paint,
      );
    }

    if (fa != null) flag(fa, left: true);
    if (fb != null) flag(fb, left: false);
    if (grow.value == 0) return;
    final thumb = Offset(size.width * progress, y);
    // The thumb stretches the way the bar leans, longer when it is quicker.
    final stretch = 1 + 0.6 * (tilt?.value.abs() ?? 0);
    Rect around(double r) => Rect.fromCenter(
      center: thumb,
      width: 2 * r * stretch * grow.value,
      height: 2 * r * grow.value,
    );
    canvas
      ..drawOval(around(9), Paint()..color = border)
      ..drawOval(around(7), Paint()..color = active);
  }

  @override
  bool shouldRepaint(SeekTrackPainter old) =>
      old.progress != progress ||
      old.track != track ||
      old.active != active ||
      old.border != border ||
      old.flagA != flagA ||
      old.flagB != flagB;
}
