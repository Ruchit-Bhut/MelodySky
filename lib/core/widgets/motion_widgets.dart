import 'package:animations/animations.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:material_ui/material_ui.dart';

import '../theme/motion.dart';

/// Shrinks a little while a finger rests on it. The child keeps its own tap
/// and ripple.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child});

  final Widget child;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  Offset? _down;

  void _release() {
    if (_down != null) setState(() => _down = null);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) => setState(() => _down = event.position),
    onPointerMove: (event) {
      // A scroll is not a press.
      final down = _down;
      if (down != null && (event.position - down).distance > kTouchSlop) {
        _release();
      }
    },
    onPointerUp: (_) => _release(),
    onPointerCancel: (_) => _release(),
    child: AnimatedScale(
      scale: _down == null ? 1 : 0.97,
      duration: Motion.of(context).fast,
      curve: Motion.standard,
      child: widget.child,
    ),
  );
}

/// Marks a list or sheet: its [StaggerIn] children that are there on the first
/// frame come in one after another. Later ones appear at once.
class StaggerScope extends StatefulWidget {
  const StaggerScope({super.key, required this.child, this.step});

  final Widget child;

  /// Time between two items.
  final Duration? step;

  @override
  State<StaggerScope> createState() => _StaggerScopeState();
}

class _StaggerScopeState extends State<StaggerScope> {
  bool _first = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _first = false);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Fades in while moving up 8 px. Only the first ten are animated.
class StaggerIn extends StatefulWidget {
  const StaggerIn({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _in;
  bool _decided = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decided) return;
    _decided = true;
    final scope = context.findAncestorStateOfType<_StaggerScopeState>();
    final motion = Motion.of(context);
    if (scope == null || !scope._first || motion.reduced) return;
    if (widget.index >= 10) return;
    final delay = (scope.widget.step ?? motion.stagger) * widget.index;
    final total = delay + motion.normal;
    final controller = _controller = AnimationController(
      vsync: this,
      duration: total,
    )..forward();
    _in = controller.drive(
      CurveTween(
        curve: Interval(
          delay.inMicroseconds / total.inMicroseconds,
          1,
          curve: Motion.standard,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animation = _in;
    if (animation == null) return widget.child;
    return _FadeUp(animation: animation, offset: 8, child: widget.child);
  }
}

/// Part of a page that arrives late in the page's own opening transition.
class RouteReveal extends StatelessWidget {
  const RouteReveal({super.key, required this.order, required this.child});

  /// Each step is 30 ms of a 400 ms transition.
  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    final start = 0.6 + 0.075 * order;
    return _FadeUp(
      animation: route.drive(
        CurveTween(
          curve: Interval(
            start,
            (start + 0.3).clamp(0.0, 1.0),
            curve: Motion.standard,
          ),
        ),
      ),
      offset: 16,
      child: child,
    );
  }
}

class _FadeUp extends StatelessWidget {
  const _FadeUp({
    required this.animation,
    required this.offset,
    required this.child,
  });

  final Animation<double> animation;
  final double offset;
  final Widget child;

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: animation,
    child: AnimatedBuilder(
      animation: animation,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, offset * (1 - animation.value)),
        child: child,
      ),
      child: child,
    ),
  );
}

/// A number that counts up to [value].
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, required this.builder});

  final int value;
  final Widget Function(BuildContext context, int shown) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value.toDouble()),
    duration: Motion.of(context).emphasized,
    curve: Motion.standard,
    builder: (context, shown, _) => builder(context, shown.round()),
  );
}

/// [showDialog] that also grows from 95%.
Future<T?> showMotionDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final duration = Motion.of(context).normal;
  return showDialog<T>(
    context: context,
    animationStyle: AnimationStyle(
      duration: duration,
      reverseDuration: duration,
    ),
    builder: (context) => ScaleTransition(
      scale: ModalRoute.of(context)!.animation!.drive(
        Tween(begin: 0.95, end: 1.0).chain(CurveTween(curve: Motion.standard)),
      ),
      child: builder(context),
    ),
  );
}

/// A page that slides in sideways, for steps down from a settings row.
Route<T> sharedAxisRoute<T>(BuildContext context, WidgetBuilder builder) {
  final duration = Motion.of(context).normal;
  return PageRouteBuilder<T>(
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    pageBuilder: (context, _, _) => builder(context),
    transitionsBuilder: (context, animation, secondary, child) =>
        SharedAxisTransition(
          animation: animation,
          secondaryAnimation: secondary,
          transitionType: SharedAxisTransitionType.horizontal,
          fillColor: Theme.of(context).scaffoldBackgroundColor,
          child: child,
        ),
  );
}
