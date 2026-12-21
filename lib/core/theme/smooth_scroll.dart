import 'package:material_ui/material_ui.dart';

/// Soft momentum and a bounce at the ends, in place of Android's stretch.
class SmoothScroll extends MaterialScrollBehavior {
  const SmoothScroll();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}
