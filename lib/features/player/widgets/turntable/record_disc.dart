import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../memories/widgets/memory_mark.dart';
import '../../../practice/cubit/practice_cubit.dart';
import '../../../festival/widgets/festival_label.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/motion.dart';
import '../../../../core/widgets/motion_widgets.dart';
import '../../../../core/widgets/rotating_artwork.dart';
import '../../bloc/player_bloc.dart';
import '../../bloc/player_state.dart';
import '../../cubit/player_launch_cubit.dart';
import '../player_launch.dart';

/// The platter, the vinyl and its turning label.
///
/// Only the label turns: grooves are perfect circles and the light on them
/// stays put, so turning them would draw the same picture.
class RecordDisc extends StatelessWidget {
  const RecordDisc({
    super.key,
    required this.diameter,
    required this.held,
    required this.flip,
  });

  /// Runs once for each new song.
  final Animation<double> flip;

  /// How far over the record is; it waits first for the arm to get out.
  static double turned(double flip) =>
      const Interval(0.3, 1, curve: Curves.easeInOut).transform(flip);

  /// The vinyl's; the platter under it is a little wider.
  final double diameter;

  /// A finger is on the record.
  final bool held;

  static const platterScale = 1.03;
  static const labelScale = 0.34;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // 0 at full size, 1 as the mini record in the lyrics header, whose cover
    // is larger so it can still be made out.
    final small = ((200 - diameter) / 144).clamp(0.0, 1.0);
    // Its own layer, so it is not painted again while the label turns.
    Widget still(CustomPainter painter) => Positioned.fill(
      child: IgnorePointer(
        child: RouteReveal(
          order: 1,
          child: RepaintBoundary(child: CustomPaint(painter: painter)),
        ),
      ),
    );
    return SizedBox.square(
      dimension: diameter * platterScale,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          still(PlatterPainter(shadow: dark ? 0.5 : 0.25)),
          Positioned.fill(
            child: AnimatedBuilder(
              animation: flip,
              // Up off the platter, over, and down as the other side.
              builder: (context, record) {
                final over = turned(flip.value);
                final up = sin(pi * over);
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.001)
                    ..translateByDouble(0, -0.12 * diameter * up, 0, 1)
                    ..rotateY(pi * (over < 0.5 ? over : over - 1))
                    ..scaleByDouble(1 + 0.06 * up, 1 + 0.06 * up, 1, 1),
                  child: record,
                );
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  still(const VinylPainter()),
                  still(SheenPainter(light: dark ? 0.10 : 0.14)),
                  SizedBox.square(
                    dimension: diameter * (labelScale + 0.26 * small),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: _Label(held: held, flip: flip),
                        ),
                        // On the label's edge, top right.
                        const Positioned(
                          right: -12,
                          top: -12,
                          child: MemoryMark(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (small < 0.5) still(const SpindlePainter()),
        ],
      ),
    );
  }
}

/// What stays put when the record lifts: the platter and its shadow.
class PlatterPainter extends CustomPainter {
  const PlatterPainter({required this.shadow});

  /// How dark the shadow on the surface is.
  final double shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final platter = size.shortestSide / 2;
    // A small record sits closer to the page.
    final lift = min(size.shortestSide / 300, 1.0);
    canvas.drawCircle(
      center + Offset(0, 10 * lift),
      platter,
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, shadow)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * lift),
    );
    canvas.drawCircle(center, platter, Paint()..color = AppColors.platter);
    // The platter's edge catching light from the top left.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: platter - 0.5),
      pi,
      pi / 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0x1AFFFFFF),
    );
  }

  @override
  bool shouldRepaint(PlatterPainter old) => old.shadow != shadow;
}

/// Everything pressed into the vinyl.
class VinylPainter extends CustomPainter {
  const VinylPainter();

  /// Shares of the radius: the smooth rim, and where the grooves begin.
  static const rim = 0.96;
  static const leadIn = RecordDisc.labelScale + 0.04;

  static const _grooves = 80;

  /// The quiet bands between songs, as shares of the grooved part.
  static const _gaps = [0.92, 0.80, 0.66, 0.55];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 / RecordDisc.platterScale;
    void disc(double at, Color color) =>
        canvas.drawCircle(center, at, Paint()..color = color);
    Paint line(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;
    void ring(double at, Color color, double width) =>
        canvas.drawCircle(center, at, line(color, width));

    disc(radius, AppColors.vinylRim);
    ring(radius - 0.5, const Color(0x14FFFFFF), 1);
    disc(radius * rim, AppColors.vinyl);
    double grooved(double share) => radius * (leadIn + (rim - leadIn) * share);
    for (var i = 0; i < _grooves; i++) {
      ring(
        grooved((i + 0.5) / _grooves),
        i.isEven ? AppColors.vinylGroove : AppColors.vinylGrooveLit,
        0.5,
      );
    }
    for (final gap in _gaps) {
      ring(grooved(gap), AppColors.vinylGap, 1.5);
    }
    disc(radius * leadIn, AppColors.vinylLeadIn);
  }

  @override
  bool shouldRepaint(VinylPainter old) => false;
}

/// Two wedges of light across the grooves. They stay put while the record turns
/// under them, which is what makes it look like vinyl.
class SheenPainter extends CustomPainter {
  const SheenPainter({required this.light});

  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 / RecordDisc.platterScale;
    final inner = radius * VinylPainter.leadIn;
    final outer = radius * VinylPainter.rim;
    const clear = Color(0x00FFFFFF);
    final lit = Color.fromRGBO(255, 255, 255, light);
    canvas.drawCircle(
      center,
      (inner + outer) / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = outer - inner
        // Degrees clockwise from 3 o'clock: 45 is 4:30, 225 is 10:30.
        ..shader = SweepGradient(
          colors: [clear, clear, lit, clear, clear, lit, clear, clear],
          stops: [
            for (final degrees in const [0, 25, 45, 65, 205, 225, 245, 360])
              degrees / 360,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: outer)),
    );
  }

  @override
  bool shouldRepaint(SheenPainter old) => old.light != light;
}

class SpindlePainter extends CustomPainter {
  const SpindlePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    void dot(Offset at, double radius, Color color) =>
        canvas.drawCircle(at, radius, Paint()..color = color);
    dot(center, 5, AppColors.spindle);
    dot(center, 2, AppColors.spindleCore);
    dot(center + const Offset(-2.2, -2.2), 1, const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(SpindlePainter old) => false;
}

/// The label's edge: a dark ring and a soft shade, so it looks printed on.
class _LabelEdge extends CustomPainter {
  const _LabelEdge();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    void ring(double width, Color color) => canvas.drawCircle(
      center,
      radius - width / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
    ring(3, const Color(0x33000000));
    ring(1.5, const Color(0x99000000));
  }

  @override
  bool shouldRepaint(_LabelEdge old) => false;
}

/// The cover in the middle. It spins like a platter: up to speed in 700 ms,
/// coasting to a stop in 900 ms, never jumping back to upright.
class _Label extends StatefulWidget {
  const _Label({required this.held, required this.flip});

  final bool held;
  final Animation<double> flip;

  @override
  State<_Label> createState() => _LabelState();
}

class _LabelState extends State<_Label> with TickerProviderStateMixin {
  /// 33⅓ turns a minute.
  static const _turn = Duration(milliseconds: 1800);
  static const _spinUp = Duration(milliseconds: 700);
  static const _spinDown = Duration(milliseconds: 900);

  /// 0 stands still, 1 is full speed.
  late final AnimationController _speed;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  late bool _playing;

  // Made here, not on first use: with motion off, first use would be dispose.
  @override
  void initState() {
    super.initState();
    _playing = context.read<PlayerBloc>().state.isPlaying;
    // Opened on a playing song, it is already turning.
    _speed = AnimationController(vsync: this, value: _playing ? 1 : 0);
    _ticker = createTicker(_onTick);
  }

  void _onTick(Duration elapsed) {
    final step = elapsed - _last;
    _last = elapsed;
    if (!_playing && _speed.value == 0) return _ticker.stop();
    if (widget.held) return;
    // The record turns as fast as the music plays.
    final rate = context.read<PracticeCubit>().playing;
    RotatingArtwork.turns.value =
        (RotatingArtwork.turns.value +
            _speed.value * rate * step.inMicroseconds / _turn.inMicroseconds) %
        1;
  }

  void _run() {
    if (Motion.of(context).reduced) return _ticker.stop();
    if (!_ticker.isActive && (_playing || _speed.value > 0)) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _setPlaying(bool playing) {
    _playing = playing;
    _speed.animateTo(
      playing ? 1 : 0,
      duration: playing ? _spinUp : _spinDown,
      curve: playing ? Curves.easeIn : Curves.easeOut,
    );
    _run();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _speed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<PlayerBloc, PlayerState>(
      listenWhen: (previous, current) =>
          previous.isPlaying != current.isPlaying,
      listener: (context, state) => _setPlaying(state.isPlaying),
      // One Hero outside the switcher, so there is never a duplicate tag. Its
      // tag follows the tapped tile until that song is the current one.
      child: BlocSelector<PlayerBloc, PlayerState, String?>(
        selector: (state) => state.currentSong?.id,
        builder: (context, currentId) => Hero(
          tag: artTag(
            context.watch<PlayerLaunchCubit>().state?.songId ?? currentId,
          ),
          child: RepaintBoundary(
            child: ValueListenableBuilder<double>(
              valueListenable: RotatingArtwork.turns,
              builder: (context, turns, child) =>
                  Transform.rotate(angle: turns * 2 * pi, child: child),
              // Drawn once; turning only moves it.
              child: RepaintBoundary(
                child: CustomPaint(
                  foregroundPainter: const _LabelEdge(),
                  child: ClipOval(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _Cover(flip: widget.flip),
                        const FestivalLabel(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The current song's cover. It changes while the flipping record is edge-on,
/// and fades otherwise.
class _Cover extends StatefulWidget {
  const _Cover({required this.flip});

  final Animation<double> flip;

  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  ({String? id, String title, Uint8List? artwork})? _shown;

  @override
  Widget build(BuildContext context) =>
      BlocSelector<
        PlayerBloc,
        PlayerState,
        ({String? id, String title, Uint8List? artwork})
      >(
        selector: (state) => (
          id: state.currentSong?.id,
          title: state.currentSong?.title ?? '',
          artwork: state.artwork,
        ),
        builder: (context, data) => AnimatedBuilder(
          animation: widget.flip,
          builder: (context, _) {
            final flipping = widget.flip.isAnimating;
            if (!flipping || RecordDisc.turned(widget.flip.value) >= 0.5) {
              _shown = data;
            }
            final shown = _shown ??= data;
            final cover = CoverImage(
              key: ValueKey(shown.id),
              artwork: shown.artwork,
              title: shown.title,
            );
            // No fade mid-flip: the old side would still show through.
            if (flipping) return cover;
            return AnimatedSwitcher(
              duration: Motion.of(context).normal,
              child: cover,
            );
          },
        ),
      );
}
