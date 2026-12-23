import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/motion.dart';

/// A switch whose thumb squashes under the finger, then stretches as it
/// slides across and settles.
class SquashSwitch extends StatefulWidget {
  const SquashSwitch({super.key, required this.value, required this.onChanged});

  final bool value;

  /// Null turns it off.
  final ValueChanged<bool>? onChanged;

  @override
  State<SquashSwitch> createState() => _SquashSwitchState();
}

class _SquashSwitchState extends State<SquashSwitch>
    with SingleTickerProviderStateMixin {
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
    value: widget.value ? 1 : 0,
  );
  var _pressed = false;

  @override
  void didUpdateWidget(SquashSwitch old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    if (Motion.of(context).reduced) {
      _move.value = widget.value ? 1 : 0;
    } else {
      widget.value ? _move.forward() : _move.reverse();
    }
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  void _tap() {
    HapticFeedback.selectionClick();
    widget.onChanged!(!widget.value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final enabled = widget.onChanged != null;
    return Semantics(
      toggled: widget.value,
      enabled: enabled,
      onTap: enabled ? _tap : null,
      child: ExcludeSemantics(
        child: Opacity(
          opacity: enabled ? 1 : 0.38,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? _tap : null,
            onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: AnimatedBuilder(
                animation: _move,
                builder: (context, _) {
                  final t = _move.value;
                  final pos = Curves.easeInOutCubic.transform(t);
                  // 0 at either end, 1 halfway: the thumb is longest in flight.
                  final stretch = sin(pi * t);
                  final height = lerpDouble(16, 24, pos) - 5 * stretch;
                  final width = height + 16 * stretch + (_pressed ? 6 : 0);
                  return Container(
                    width: 52,
                    height: 32,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: Color.lerp(
                        colors.surfaceContainerHighest,
                        colors.primary,
                        pos,
                      ),
                      border: Border.all(
                        color: Color.lerp(colors.outline, colors.primary, pos)!,
                        width: 2,
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          left: lerpDouble(4, 52 - 4 - 4 - width, pos),
                          top: (28 - height) / 2,
                          width: width,
                          height: height,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(height / 2),
                              color: Color.lerp(
                                colors.onSurfaceVariant,
                                colors.onPrimary,
                                pos,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  static double lerpDouble(double a, double b, double t) => a + (b - a) * t;
}

/// A row with a title and a [SquashSwitch], tappable anywhere.
class SquashSwitchTile extends StatelessWidget {
  const SquashSwitchTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.dense,
    this.contentPadding,
  });

  final Widget title;
  final Widget? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool? dense;
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context) => ListTile(
    title: title,
    subtitle: subtitle,
    dense: dense,
    contentPadding: contentPadding,
    enabled: onChanged != null,
    onTap: onChanged == null ? null : () => onChanged!(!value),
    trailing: SquashSwitch(value: value, onChanged: onChanged),
  );
}
