import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The header of a tab: a large title with a line about the music, which
/// shrinks to just the title while scrolling.
class TabAppBar extends StatelessWidget {
  const TabAppBar({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon,
    this.greeting,
    this.bottom,
    this.leading,
    this.actions,
    this.extraHeight = 0,
    this.collapsedEnd = 20,
    this.overlay,
  });

  final String title;
  final String subtitle;

  /// Drawn large and faint behind the title.
  final IconData? icon;

  /// A small line above the title, gone once collapsed.
  final String? greeting;

  /// Stays under the toolbar, such as a row of chips.
  final PreferredSizeWidget? bottom;
  final Widget? leading;
  final List<Widget>? actions;

  /// Room under the title for [overlay], given back while collapsing.
  final double extraHeight;

  /// Space the collapsed title leaves on the right.
  final double collapsedEnd;

  /// A positioned widget over the header. [t] goes from 0 (open) to 1
  /// (collapsed); [size] is the header's current size.
  final Widget Function(BuildContext context, double t, Size size)? overlay;

  /// How far to scroll to collapse a header without [extraHeight].
  static double collapseRange(BuildContext context, {bool greeting = false}) =>
      (isShort(context)
          ? 44
          : greeting
          ? 96
          : 76) *
      MediaQuery.textScalerOf(context)
          .clamp(maxScaleFactor: 1.34)
          .scale(1)
          .clamp(1.0, 1.34);

  /// A phone held sideways: the header takes less of it.
  static bool isShort(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 500;

  @override
  Widget build(BuildContext context) {
    final greeting = isShort(context) ? null : this.greeting;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final background = theme.scaffoldBackgroundColor;
    // Capped like Material's own app bar title, so both lines still fit.
    final textScaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: 1.34);
    final range =
        collapseRange(context, greeting: greeting != null) + extraHeight;
    final below = bottom?.preferredSize.height ?? 0;
    final expanded = kToolbarHeight + range + below;
    final top = MediaQuery.paddingOf(context).top;

    return SliverAppBar(
      pinned: true,
      expandedHeight: expanded,
      bottom: bottom,
      backgroundColor: Colors.transparent,
      // Not left to Material, which guesses from the colour and takes
      // transparent for dark.
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: theme.brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: theme.brightness,
      ),
      leading: leading,
      actions: actions,
      automaticallyImplyLeading: false,
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          // 1 when fully open, 0 when collapsed.
          final open =
              ((constraints.maxHeight - top - kToolbarHeight - below) / range)
                  .clamp(0.0, 1.0);
          // Frosted once collapsed: the glow behind shows through as one
          // colour, and what scrolls under it is blurred, not hidden.
          return ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: 24 * (1 - open),
                sigmaY: 24 * (1 - open),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: background.withValues(alpha: 0.45 * (1 - open)),
                  // A hairline once content passes underneath.
                  border: Border(
                    bottom: BorderSide(
                      color: colors.outline.withValues(alpha: 1 - open),
                      width: 0.5,
                    ),
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.hardEdge,
                  children: [
                    if (icon != null)
                      Positioned(
                        // Off the side edge only: a cut lower edge looks broken.
                        right: -24,
                        bottom: 4 + extraHeight * open,
                        child: ExcludeSemantics(
                          child: Icon(
                            icon,
                            size: 124,
                            // The accent, so it reads on any glow or on black.
                            color: colors.primary.withValues(
                              // Gone early where something passes over it.
                              alpha:
                                  0.16 *
                                  (overlay == null
                                      ? open
                                      : (open * 2 - 1).clamp(0.0, 1.0)),
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        // On a low screen the title stays beside the back button.
                        leading == null
                            ? 20
                            : lerpDouble(56, 20, isShort(context) ? 0 : open)!,
                        0,
                        lerpDouble(collapsedEnd, 20, open)!,
                        lerpDouble(14, 12 + extraHeight, open)! + below,
                      ),
                      child: Column(
                        mainAxisAlignment: .end,
                        crossAxisAlignment: .start,
                        children: [
                          if (greeting case final greeting?)
                            ClipRect(
                              child: Align(
                                alignment: Alignment.bottomLeft,
                                heightFactor: open,
                                child: Opacity(
                                  opacity: open,
                                  child: Text(
                                    greeting,
                                    textScaler: textScaler,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              textScaler: textScaler,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: lerpDouble(20, 32, open),
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                                // Manrope is a variable font.
                                fontVariations: const [
                                  FontVariation('wght', 700),
                                ],
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                          ClipRect(
                            child: Align(
                              alignment: Alignment.topLeft,
                              heightFactor: open,
                              child: Opacity(
                                opacity: open,
                                child: Text(
                                  subtitle,
                                  textScaler: textScaler,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ?overlay?.call(context, 1 - open, constraints.biggest),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
