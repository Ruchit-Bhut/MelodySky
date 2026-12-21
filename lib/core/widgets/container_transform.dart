import 'package:animations/animations.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/motion.dart';
import 'motion_widgets.dart';

/// A row or card that grows into its page and shrinks back into place.
class ContainerTransform extends StatelessWidget {
  const ContainerTransform({
    super.key,
    required this.closed,
    required this.page,
    this.color,
    this.radius = 0,
  });

  /// Draws the row or card; call [open] from its tap.
  final Widget Function(BuildContext context, VoidCallback open) closed;
  final WidgetBuilder page;

  /// The closed background; the page colour when null.
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final background = Theme.of(context).scaffoldBackgroundColor;
    return OpenContainer<void>(
      closedElevation: 0,
      openElevation: 0,
      closedColor: color ?? background,
      openColor: background,
      middleColor: background,
      closedShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
      transitionDuration: Motion.of(context).emphasized,
      tappable: false,
      closedBuilder: (context, open) =>
          PressScale(child: closed(context, open)),
      openBuilder: (context, _) => page(context),
    );
  }
}
