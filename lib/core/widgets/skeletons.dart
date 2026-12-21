import 'package:material_ui/material_ui.dart';

/// A slow light sweep over placeholder shapes. Still when animations are off.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Loading',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            final at = _controller.value * 3 - 1.5;
            return LinearGradient(
              begin: Alignment(at - 1, 0),
              end: Alignment(at + 1, 0),
              colors: [
                colors.secondaryContainer,
                Color.lerp(
                  colors.secondaryContainer,
                  Theme.of(context).cardColor,
                  0.6,
                )!,
                colors.secondaryContainer,
              ],
            ).createShader(bounds);
          },
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// One placeholder shape.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height, this.radius = 8});

  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Stands in for a list of songs.
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 8,
        itemBuilder: (_, _) => const ListTile(
          leading: SkeletonBox(width: 40, height: 40),
          title: Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBox(width: 180, height: 14, radius: 4),
          ),
          subtitle: Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBox(width: 110, height: 10, radius: 4),
          ),
        ),
      ),
    );
  }
}
