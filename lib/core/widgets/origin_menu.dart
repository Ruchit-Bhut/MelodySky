import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'expand_from_rect_route.dart';

class OriginMenuItem<T> {
  const OriginMenuItem(
    this.value,
    this.label, {
    this.icon,
    this.selected = false,
  });

  final T value;
  final String label;
  final IconData? icon;
  final bool selected;
}

/// Opens [items] next to [anchor]. The menu grows out of the corner nearest
/// the button and folds back into it, so it looks as if it came from there.
Future<T?> showOriginMenu<T>(
  BuildContext context, {
  required Rect anchor,
  required List<OriginMenuItem<T>> items,
}) => Navigator.of(context).push(_OriginMenuRoute<T>(anchor, items));

class _OriginMenuRoute<T> extends PopupRoute<T> {
  _OriginMenuRoute(this.anchor, this.items);

  final Rect anchor;
  final List<OriginMenuItem<T>> items;

  static const _rowHeight = 48.0;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 240);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 150);

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Close menu';

  @override
  Color? get barrierColor => null;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final screen = MediaQuery.sizeOf(context);
    final colors = Theme.of(context).colorScheme;
    final height = items.length * _rowHeight + 16;
    // Below the button when it fits, else above; on the side with more room.
    final below =
        anchor.bottom + 4 + height <
        screen.height - MediaQuery.paddingOf(context).bottom - 16;
    final right = anchor.center.dx > screen.width / 2;
    final scale = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );
    final fade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, 0.5),
      reverseCurve: const Interval(0.3, 1),
    );
    return CustomSingleChildLayout(
      delegate: _Place(anchor, below: below, right: right),
      child: FadeTransition(
        opacity: fade,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.4, end: 1).animate(scale),
          alignment: Alignment(right ? 1 : -1, below ? -1 : 1),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 176, maxWidth: 288),
            child: IntrinsicWidth(
              child: Material(
                color: colors.surfaceContainerHigh,
                elevation: 3,
                shadowColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in items)
                        Semantics(
                          selected: item.selected,
                          button: true,
                          child: InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.of(context).pop(item.value);
                            },
                            child: SizedBox(
                              height: _rowHeight,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: Row(
                                  children: [
                                    if (item.icon != null) ...[
                                      Icon(item.icon, size: 20),
                                      const SizedBox(width: 12),
                                    ],
                                    Expanded(child: Text(item.label)),
                                    const SizedBox(width: 12),
                                    Icon(
                                      PhosphorIconsRegular.check,
                                      size: 18,
                                      color: item.selected
                                          ? colors.primary
                                          : Colors.transparent,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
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

class _Place extends SingleChildLayoutDelegate {
  const _Place(this.anchor, {required this.below, required this.right});

  final Rect anchor;
  final bool below;
  final bool right;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size child) {
    final x = right ? anchor.right - child.width : anchor.left;
    final y = below ? anchor.bottom + 4 : anchor.top - 4 - child.height;
    return Offset(
      x.clamp(8, max(8, size.width - child.width - 8)),
      y.clamp(8, max(8, size.height - child.height - 8)),
    );
  }

  @override
  bool shouldRelayout(_Place old) =>
      old.anchor != anchor || old.below != below || old.right != right;
}

/// A button, or any [child], that opens an origin-aware menu.
class OriginMenuButton<T> extends StatelessWidget {
  const OriginMenuButton({
    super.key,
    required this.items,
    required this.onSelected,
    required this.tooltip,
    this.child,
  });

  final List<OriginMenuItem<T>> items;
  final ValueChanged<T> onSelected;
  final String tooltip;

  /// Shown instead of the three dots.
  final Widget? child;

  @override
  Widget build(BuildContext context) => Builder(
    builder: (button) {
      Future<void> open() async {
        final rect = globalRectOf(button);
        if (rect == null) return;
        final value = await showOriginMenu<T>(
          button,
          anchor: rect,
          items: items,
        );
        if (value != null) onSelected(value);
      }

      return child == null
          ? IconButton(
              tooltip: tooltip,
              onPressed: open,
              icon: const Icon(PhosphorIconsRegular.dotsThreeVertical),
            )
          : Semantics(
              button: true,
              label: tooltip,
              excludeSemantics: true,
              child: InkWell(onTap: open, child: child),
            );
    },
  );
}
