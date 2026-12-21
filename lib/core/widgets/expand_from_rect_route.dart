import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../theme/motion.dart';

/// Where [context]'s widget is on the screen, or null if it is not laid out.
Rect? globalRectOf(BuildContext? context) {
  final box = context?.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  // Measured within the navigator, which is inset from a camera cutout.
  final pages = Navigator.maybeOf(context!)?.context.findRenderObject();
  return box.localToGlobal(Offset.zero, ancestor: pages) & box.size;
}

/// A page that grows out of a rectangle on screen and shrinks back into one.
class ExpandFromRectRoute<T> extends PageRoute<T> {
  ExpandFromRectRoute({
    required this.builder,
    required this.from,
    required this.duration,
    required this.fromColor,
    this.fromRadius = BorderRadius.zero,
    this.closeRect,
    this.closeColor,
  });

  final WidgetBuilder builder;

  /// The source on screen, its corners and its background.
  final Rect from;
  final BorderRadius fromRadius;
  final Color fromColor;

  /// A round target to close into instead of [from]. Read on every frame, so
  /// a target that is still moving is followed.
  final Rect? Function()? closeRect;
  final Color? closeColor;
  final Duration duration;

  /// How far the finger has pulled the open page down, in pixels.
  final pull = ValueNotifier<double>(0);

  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  // At rest the pages below are not painted. They show while the route
  // animates, and while it is being pulled down.
  @override
  bool get opaque => true;
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => duration;

  // The page below holds still, so the rectangles stay true.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  void install() {
    super.install();
    pull.addListener(() {
      if (overlayEntries.isNotEmpty && animation!.isCompleted) {
        overlayEntries.first.opaque = pull.value == 0;
      }
    });
  }

  @override
  void dispose() {
    pull.dispose();
    super.dispose();
  }

  @override
  Widget buildPage(BuildContext context, _, _) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => LayoutBuilder(
    builder: (context, constraints) => AnimatedBuilder(
      animation: Listenable.merge([animation, pull]),
      child: child,
      builder: (context, child) {
        final size = constraints.biggest;
        final closing = animation.status == AnimationStatus.reverse;
        final value = animation.value;
        final t = closing
            ? 1 - Motion.emphasizedCurve.transform(1 - value)
            : Motion.emphasizedCurve.transform(value);

        // The open page, as far as the finger has pulled it.
        final pulled = (pull.value / (size.height * 0.25)).clamp(0.0, 1.0);
        final scale = 1 - 0.1 * pulled;
        final open = Rect.fromLTWH(
          size.width * (1 - scale) / 2,
          pull.value + size.height * (1 - scale) / 2,
          size.width * scale,
          size.height * scale,
        );
        final openRadius = BorderRadius.circular(
          28 * (pull.value / 60).clamp(0.0, 1.0),
        );

        final target = closing ? closeRect?.call() : null;
        final rect = Rect.lerp(target ?? from, open, t)!;
        final radius = BorderRadius.lerp(
          target == null
              ? fromRadius
              : BorderRadius.circular(target.shortestSide / 2),
          openRadius,
          t,
        )!;
        final color = Color.lerp(
          target == null ? fromColor : closeColor ?? fromColor,
          Theme.of(context).scaffoldBackgroundColor,
          t,
        )!;

        return Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(color: Colors.black.withValues(alpha: 0.3 * t)),
            ),
            Positioned.fromRect(
              rect: rect,
              // The last moments melt into the target underneath.
              child: Opacity(
                opacity: closing ? (t / 0.2).clamp(0.0, 1.0) : 1,
                child: ClipRRect(
                  borderRadius: radius,
                  child: ColoredBox(
                    color: color,
                    // The page is always laid out full size; only clipped.
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      minWidth: size.width,
                      maxWidth: size.width,
                      minHeight: size.height,
                      maxHeight: size.height,
                      child: Transform.scale(
                        scale: lerpDouble(1, scale, t),
                        alignment: Alignment.topCenter,
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
