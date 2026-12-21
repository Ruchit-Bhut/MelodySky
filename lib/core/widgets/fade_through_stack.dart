import 'package:material_ui/material_ui.dart';

import '../theme/motion.dart';

/// An [IndexedStack] that fades the old page out, then the new one in. Every
/// page keeps its state.
class FadeThroughStack extends StatefulWidget {
  const FadeThroughStack({
    super.key,
    required this.index,
    required this.children,
  });

  final int index;
  final List<Widget> children;

  @override
  State<FadeThroughStack> createState() => _FadeThroughStackState();
}

class _FadeThroughStackState extends State<FadeThroughStack>
    with SingleTickerProviderStateMixin {
  /// The part of the transition spent fading the old page out.
  static const _out = 0.3;

  late final _controller = AnimationController(vsync: this, value: 1);
  late int _previous = widget.index;

  @override
  void didUpdateWidget(FadeThroughStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    _previous = oldWidget.index;
    _controller.duration = Motion.of(context).normal;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final value = _controller.value;
      final leaving = value < _out;
      final entering = Motion.standard.transform(
        leaving ? 0 : (value - _out) / (1 - _out),
      );
      return Opacity(
        opacity: leaving ? 1 - value / _out : entering,
        child: Transform.scale(
          scale: leaving ? 1 : 0.92 + 0.08 * entering,
          child: IndexedStack(
            index: leaving ? _previous : widget.index,
            children: widget.children,
          ),
        ),
      );
    },
  );
}
