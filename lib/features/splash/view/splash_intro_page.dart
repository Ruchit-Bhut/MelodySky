import 'dart:math';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';
import '../../../core/theme/motion.dart';
import '../../../core/widgets/expand_from_rect_route.dart';
import '../../../core/widgets/gradient_background.dart';
import '../../library/cubit/library_cubit.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/widgets/player_launch.dart';
import '../../player/widgets/turntable/record_disc.dart';
import '../../player/widgets/turntable/tonearm.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../cubit/splash_cubit.dart';
import '../cubit/splash_state.dart';
import '../widgets/film_grain.dart';
import '../widgets/record_mark.dart';

/// The animated intro over the app while it starts. Its first frame is the
/// native launch screen: the same colour, the same record, the same size.
///
/// [child] is built underneath, so it is ready when the intro hands over.
class SplashIntroPage extends StatelessWidget {
  const SplashIntroPage({super.key, required this.child, required this.intro});

  final Widget child;

  /// See [SplashCubit.playsIntro].
  final bool intro;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) =>
        SplashCubit(context.read<LibraryCubit>(), intro: intro),
    child: _Intro(child: child),
  );
}

/// The whole timeline, in milliseconds. Every piece below is an [Interval] of
/// it, driven by one controller.
abstract final class _At {
  static const total = 1850.0;
  static const glow = (0.0, 400.0);
  static const grow = (100.0, 800.0);
  static const spin = 500.0;
  static const armIn = (750.0, 950.0);
  static const swing = (750.0, 1400.0);
  static const drop = (1280.0, 1400.0);
  static const word = (1350.0, 1850.0);
  static const tagline = (1600.0, 1850.0);
  static const loadingLabel = (2500.0, 2900.0);

  /// The mark on the native screen, and the record it grows into.
  static const mark = 160.0;
  static const record = mark / 0.6;
}

/// A piece of the timeline, between two moments in milliseconds.
class _Part extends Animation<double> with AnimationWithParentMixin<double> {
  _Part(this.parent, (double, double) span, [this._curve = Curves.linear])
    : _from = span.$1,
      _to = span.$2;

  @override
  final Animation<double> parent;
  final double _from;
  final double _to;
  final Curve _curve;

  // The timeline runs on past its end while the music loads, and some pieces
  // start there.
  @override
  double get value => _curve.transform(
    ((parent.value * _At.total - _from) / (_to - _from)).clamp(0.0, 1.0),
  );
}

/// The record's turns: spinning up to 33⅓ rpm over 700 ms, then steady.
class _Spin extends Animation<double> with AnimationWithParentMixin<double> {
  _Spin(this.parent);

  @override
  final Animation<double> parent;

  static const _rps = 100 / 3 / 60;
  static const _rampSeconds = 0.7;

  @override
  double get value {
    final s = max(0.0, parent.value * _At.total - _At.spin) / 1000;
    return s < _rampSeconds
        ? _rps * s * s / (2 * _rampSeconds)
        : _rps * (s - _rampSeconds / 2);
  }
}

/// Time passing, in timeline units, with no end.
class _Clock extends Simulation {
  @override
  double x(double time) => time * 1000 / _At.total;

  @override
  double dx(double time) => 1000 / _At.total;

  @override
  bool isDone(double time) => false;
}

class _Intro extends StatefulWidget {
  const _Intro({required this.child});

  final Widget child;

  @override
  State<_Intro> createState() => _IntroState();
}

class _IntroState extends State<_Intro> with TickerProviderStateMixin {
  late final _timeline = AnimationController.unbounded(vsync: this);
  late final _leave = AnimationController(vsync: this);
  bool _started = false;
  bool _landed = false;
  bool _finished = false;
  bool _done = false;
  Rect? _target;

  late final _glow = _Part(_timeline, _At.glow);
  late final _grow = _Part(_timeline, _At.grow, Motion.emphasizedCurve);
  late final _armFade = _Part(_timeline, _At.armIn);
  late final _swing = _Part(_timeline, _At.swing, Curves.easeInOutCubic);
  late final _drop = _Part(_timeline, _At.drop);
  late final _word = _Part(_timeline, _At.word, Motion.standard);
  late final _tagline = _Part(_timeline, _At.tagline, Motion.standard);
  late final _loading = _Part(_timeline, _At.loadingLabel);
  late final _turns = _Spin(_timeline);

  @override
  void initState() {
    super.initState();
    // The native screen stays until this first frame is ready under it.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => FlutterNativeSplash.remove(),
    );
    _timeline.addListener(_watch);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || context.read<SplashCubit>().state is Ready) return;
    _started = true;
    if (Motion.of(context).reduced) {
      // Still: the record and the name, for a moment.
      _timeline.value = 1;
      Future<void>.delayed(const Duration(milliseconds: 400), _over);
    } else {
      _timeline.animateWith(_Clock());
    }
  }

  void _watch() {
    // The needle touching down.
    if (!_landed && _timeline.value * _At.total >= _At.swing.$2) {
      _landed = true;
      HapticFeedback.lightImpact();
    }
    if (_timeline.value >= 1) _over();
  }

  void _over() {
    if (_finished || !mounted) return;
    _finished = true;
    context.read<SplashCubit>().introOver();
  }

  void _handOff(SplashState state) {
    if (state is! Ready || _leave.isAnimating || _done) return;
    final playing = context.read<PlayerBloc>().state.currentSong != null;
    _target = playing ? globalRectOf(nowPlayingKey.currentContext) : null;
    final reduced = Motion.of(context).reduced;
    _leave
        .animateTo(
          1,
          duration: Duration(milliseconds: reduced ? 200 : 450),
          curve: Motion.emphasizedCurve,
        )
        .then((_) {
          if (!mounted) return;
          // The clock has no end of its own.
          _timeline.stop();
          setState(() => _done = true);
        });
  }

  @override
  void dispose() {
    _timeline.dispose();
    _leave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<SplashCubit>();
    // No intro: the app itself, at once.
    final state = cubit.state;
    final direct = state is Ready && state.target == SplashTarget.direct;
    return BlocListener<SplashCubit, SplashState>(
      listener: (context, state) => _handOff(state),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(excluding: !_done && !direct, child: widget.child),
          if (!_done && !direct)
            // A tap anywhere skips to the hand-off.
            Material(
              type: MaterialType.transparency,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _over,
                child: _overlay(context),
              ),
            ),
        ],
      ),
    );
  }

  Widget _overlay(BuildContext context) {
    final theme = Theme.of(context);
    final settings = context.read<SettingsCubit>().state;
    final nativeBase =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark
        ? AppColors.darkBackground
        : AppColors.lightBackground;
    final lights = settings.backgroundGlow
        ? AppGradients.of(
            GlowScreen.home,
            brightness: theme.brightness,
            amoled: settings.amoledBlack,
          )
        : Glow.none;
    final fades = ReverseAnimation(
      _leave.drive(CurveTween(curve: const Interval(0, 1))),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final middle = box.biggest.center(Offset.zero);
        final record = _At.record;
        final dark = theme.brightness == Brightness.dark;
        return Stack(
          fit: StackFit.expand,
          children: [
            // The ground: the native colour first, then the app's own, under
            // the glow and the grain. It leaves to show Home underneath.
            FadeTransition(
              opacity: fades,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedBuilder(
                    animation: _glow,
                    builder: (context, _) => ColoredBox(
                      color: Color.lerp(
                        nativeBase,
                        theme.scaffoldBackgroundColor,
                        _glow.value,
                      )!,
                    ),
                  ),
                  FadeTransition(
                    opacity: _glow,
                    child: GradientBackground(
                      base: const Color(0x00000000),
                      glow: lights,
                      duration: Duration.zero,
                    ),
                  ),
                  FadeTransition(opacity: _glow, child: const FilmGrain()),
                ],
              ),
            ),
            // The name, under the record.
            Positioned(
              left: 0,
              right: 0,
              top: middle.dy + record / 2 + 36,
              child: FadeTransition(opacity: fades, child: _words(theme)),
            ),
            // The record and its arm, which fly to the button when done.
            AnimatedBuilder(
              animation: _leave,
              builder: (context, group) => _flight(context, middle, group!),
              child: SizedBox(
                width: width,
                height: record,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    // A soft shadow that appears under the record.
                    FadeTransition(
                      opacity: _grow,
                      child: CustomPaint(
                        size: Size.square(record),
                        painter: _ShadowPainter(dark ? 0.5 : 0.25),
                      ),
                    ),
                    ScaleTransition(
                      scale: _grow.drive(Tween(begin: 0.6, end: 1.0)),
                      child: RecordMark(
                        diameter: record,
                        turns: _turns,
                        letter: _grow,
                      ),
                    ),
                    FadeTransition(
                      opacity: ReverseAnimation(
                        _leave.drive(CurveTween(curve: const Interval(0, 0.4))),
                      ),
                      child: FadeTransition(
                        opacity: _armFade,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: TonearmPainter(
                              geometry: ArmGeometry(
                                width: width,
                                top: 0,
                                diameter: record,
                              ),
                              down: _swing,
                              // Raised until it lands, then the small drop.
                              lift: ReverseAnimation(_drop),
                              groove: const AlwaysStoppedAnimation(0),
                              accent: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Only if the music is slow to load.
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.paddingOf(context).bottom + 48,
              child: FadeTransition(
                opacity: _loading,
                child: Text(
                  'Loading your music…',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.colorScheme.onSurfaceVariant,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Centres the record on the screen, and carries it to the Now Playing
  /// button, or lets it shrink away where nothing is playing.
  Widget _flight(BuildContext context, Offset middle, Widget group) {
    final e = _leave.value;
    final target = _target;
    final offset = target == null ? Offset.zero : target.center - middle;
    final scale = target == null
        ? lerpDouble(1, 0.6, e)!
        : lerpDouble(1, target.width / _At.record, e)!;
    return Positioned(
      left: 0,
      right: 0,
      top: middle.dy - _At.record / 2,
      child: Opacity(
        // Gone in the last moments, as the button takes over.
        opacity: target == null ? 1 - e : (1 - (e - 0.8) / 0.2).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: offset * e,
          child: Transform.scale(scale: scale, child: group),
        ),
      ),
    );
  }

  Widget _words(ThemeData theme) => Column(
    mainAxisSize: .min,
    children: [
      AnimatedBuilder(
        animation: _word,
        builder: (context, _) => Opacity(
          opacity: _word.value,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - _word.value)),
            child: Text(
              'MelodySky',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 32,
                fontWeight: FontWeight.w500,
                // Manrope is a variable font.
                fontVariations: const [FontVariation('wght', 500)],
                letterSpacing: lerpDouble(4, 0.5, _word.value),
                color: theme.colorScheme.onSurface,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      FadeTransition(
        opacity: _tagline,
        child: Text(
          'Your music, above the clouds',
          style: TextStyle(
            fontSize: 14,
            color: theme.colorScheme.onSurfaceVariant,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    ],
  );
}

/// The record's shadow on the page, as the turntable paints it.
class _ShadowPainter extends CustomPainter {
  const _ShadowPainter(this.strength);

  final double strength;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawCircle(
    size.center(const Offset(0, 10)),
    size.shortestSide / 2 * RecordDisc.platterScale,
    Paint()
      ..color = Color.fromRGBO(0, 0, 0, strength)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
  );

  @override
  bool shouldRepaint(_ShadowPainter old) => old.strength != strength;
}
