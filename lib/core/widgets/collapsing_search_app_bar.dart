import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../features/christmas/widgets/bar_trim.dart';
import '../../features/search/data/search_scope.dart';
import '../../features/search/view/search_page.dart';
import 'gradient_background.dart';
import 'tab_app_bar.dart';

/// A tab's header with a search bar under the title. While scrolling, the bar
/// narrows towards the right and ends as a round button in the toolbar, moving
/// together with the title.
class CollapsingSearchAppBar extends StatelessWidget {
  const CollapsingSearchAppBar({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon,
    this.greeting,
    required this.hint,
    required this.scope,
    this.actions,
  });

  final String title;
  final String subtitle;
  final IconData? icon;
  final String? greeting;
  final String hint;
  final SearchScope scope;
  final List<Widget>? actions;

  /// The bar and the gap under it.
  static const extraHeight = 56.0;

  /// How far to scroll from fully open to fully collapsed.
  static double collapseRange(BuildContext context, {bool greeting = false}) =>
      TabAppBar.collapseRange(context, greeting: greeting) + extraHeight;

  @override
  Widget build(BuildContext context) {
    // Each action is an icon button.
    final actionsWidth = 48.0 * (actions?.length ?? 0);
    return TabAppBar(
      title: title,
      subtitle: subtitle,
      icon: icon,
      greeting: greeting,
      actions: actions,
      extraHeight: extraHeight,
      // Room for the round button next to the actions.
      collapsedEnd: actionsWidth + 56,
      overlay: (context, t, size) {
        // One curve from the first pixel to the last, like the title's.
        final p = Curves.easeOut.transform(t);
        final height = lerpDouble(48, 40, t)!;
        return Positioned(
          bottom: 8,
          right: lerpDouble(16, actionsWidth + 8, p),
          width: lerpDouble(size.width - 32, 40, p),
          height: height,
          child: ChristmasTopper(
            visible: (1 - t / 0.35).clamp(0.0, 1.0),
            child: _SearchPill(
              hint: hint,
              scope: scope,
              height: height,
              // The words fade out early.
              hintOpacity: (1 - t / 0.4).clamp(0.0, 1.0),
              // The icon moves from the left edge to the middle of the circle.
              inset: lerpDouble(14, (40 - 24) / 2, p)!,
            ),
          ),
        );
      },
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({
    required this.hint,
    required this.scope,
    required this.height,
    required this.hintOpacity,
    required this.inset,
  });

  final String hint;
  final SearchScope scope;
  final double height;
  final double hintOpacity;
  final double inset;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Search',
      button: true,
      excludeSemantics: true,
      onTap: () => openSearch(context, scope),
      child: Hero(
        tag: searchHeroTag(scope),
        flightShuttleBuilder: searchFlight,
        child: Material(
          color: glassFillOf(context),
          shape: StadiumBorder(side: glassEdge(context)),
          clipBehavior: Clip.antiAlias,
          child: Builder(
            builder: (pill) => InkWell(
              onTap: () => openSearch(pill, scope),
              child: Row(
                children: [
                  SizedBox(width: inset),
                  Icon(
                    PhosphorIconsRegular.magnifyingGlass,
                    color: colors.onSurfaceVariant,
                  ),
                  Expanded(
                    child: hintOpacity == 0
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(left: 10, right: 12),
                            child: Opacity(
                              opacity: hintOpacity,
                              child: Text(
                                hint,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.fade,
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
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
    );
  }
}
