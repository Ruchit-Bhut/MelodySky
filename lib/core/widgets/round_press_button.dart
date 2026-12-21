import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/motion.dart';

/// A solid round button that presses down.
class RoundPressButton extends StatefulWidget {
  const RoundPressButton({
    super.key,
    required this.size,
    required this.label,
    required this.onPressed,
    required this.child,
  });

  final double size;

  /// Tooltip and screen reader name.
  final String label;
  final VoidCallback onPressed;
  final Widget child;

  @override
  State<RoundPressButton> createState() => _RoundPressButtonState();
}

class _RoundPressButtonState extends State<RoundPressButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.label,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1,
        duration: Motion.of(context).fast,
        curve: Motion.standard,
        child: Material(
          color: Theme.of(context).colorScheme.onSurface,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              HapticFeedback.mediumImpact();
              widget.onPressed();
            },
            onHighlightChanged: (value) => setState(() => _pressed = value),
            child: SizedBox.square(
              dimension: widget.size,
              child: Center(child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}
