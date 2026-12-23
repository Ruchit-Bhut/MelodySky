import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../theme/app_colors.dart';
import '../theme/motion.dart';

/// Bottom padding scrollable pages need so the bar never hides the last item.
const double kFloatingNavBarSpace = 110;

class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.nowPlaying,
    this.blur = false,
    this.amoled = false,
    this.dress,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final Widget nowPlaying;

  /// A frosted, slightly see-through pill instead of a solid one.
  final bool blur;

  /// Pure black behind it, where light looks stronger.
  final bool amoled;

  /// Lets a season trim the pill, such as snow on top of it.
  final Widget Function(Widget pill)? dress;

  static const _tabs = [
    (
      label: 'Home',
      icon: PhosphorIconsRegular.house,
      active: PhosphorIconsFill.house,
    ),
    (
      label: 'Folders',
      icon: PhosphorIconsRegular.folder,
      active: PhosphorIconsFill.folder,
    ),
    (
      label: 'Library',
      icon: PhosphorIconsRegular.musicNotes,
      active: PhosphorIconsFill.musicNotes,
    ),
    (
      label: 'Insights',
      icon: PhosphorIconsRegular.chartLineUp,
      active: PhosphorIconsFill.chartLineUp,
    ),
    (
      label: 'Settings',
      icon: PhosphorIconsRegular.gear,
      active: PhosphorIconsFill.gear,
    ),
  ];

  static const _halos = [
    AppColors.navHaloHome,
    AppColors.navHaloFolders,
    AppColors.navHaloLibrary,
    AppColors.navHaloInsights,
    AppColors.navHaloSettings,
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Reduced effects keep the light, dimmer: it costs no blur.
    final haloStrength = !blur
        ? 0.20
        : amoled && isDark
        ? 0.24
        : isDark
        ? 0.30
        : 0.32;
    final ringStrength = isDark ? 0.45 : 0.50;
    final pill = isDark
        ? AppColors.darkSurfaceContainer
        : AppColors.lightTextPrimary;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        // Shrinks as a whole on the narrowest phones.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: .min,
            children: [
              (dress ?? (pill) => pill)(
                _Frosted(
                  enabled: blur,
                  child: Material(
                    color: pill.withValues(alpha: blur ? 0.85 : 1),
                    shape: StadiumBorder(
                      side: isDark
                          ? const BorderSide(
                              color: AppColors.darkOutline,
                              width: 0.5,
                            )
                          : BorderSide.none,
                    ),
                    // The light goes first, so it sits behind the circle and the
                    // icons, and is cut to the pill.
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(100),
                            child: Stack(
                              children: [
                                // Centred on the active tab, 96 across.
                                AnimatedPositioned(
                                  duration: Motion.of(context).normal,
                                  curve: Motion.emphasizedCurve,
                                  left: 5 + currentIndex * 50.0 + 25 - 48,
                                  top: 29 - 48,
                                  width: 96,
                                  height: 96,
                                  child: _tint(
                                    context,
                                    _halos[currentIndex],
                                    (color) => DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: RadialGradient(
                                          colors: [
                                            color.withValues(
                                              alpha: haloStrength,
                                            ),
                                            color.withValues(alpha: 0),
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
                        Padding(
                          padding: const EdgeInsets.all(5),
                          child: Stack(
                            // The ring is a pixel outside the circle.
                            clipBehavior: Clip.none,
                            children: [
                              // One pill that glides to the chosen tab. Each
                              // tab is 48 wide with 1 on either side.
                              _GlidePill(
                                index: currentIndex,
                                child: _tint(
                                  context,
                                  _halos[currentIndex],
                                  (color) => DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(24),
                                      color: isDark
                                          ? AppColors.darkTextPrimary
                                          : AppColors.lightNavActive,
                                      boxShadow: [
                                        BoxShadow(
                                          color: color.withValues(
                                            alpha: ringStrength,
                                          ),
                                          spreadRadius: 1,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                mainAxisSize: .min,
                                children: [
                                  for (final (index, tab) in _tabs.indexed)
                                    _NavTab(
                                      label: tab.label,
                                      icon: tab.icon,
                                      active: tab.active,
                                      selected: index == currentIndex,
                                      isDark: isDark,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        onTap(index);
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              nowPlaying,
            ],
          ),
        ),
      ),
    );
  }
}

/// The pill behind the chosen tab. Its front edge runs ahead and its back edge
/// follows, so it stretches while it travels and is round again on arrival.
class _GlidePill extends StatefulWidget {
  const _GlidePill({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_GlidePill> createState() => _GlidePillState();
}

class _GlidePillState extends State<_GlidePill>
    with SingleTickerProviderStateMixin {
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );
  late double _from = _left(widget.index);
  late double _to = _from;
  late double _fromEnd = _from + 48;
  late double _toEnd = _from + 48;

  static double _left(int index) => index * 50.0 + 1;

  // Where the two edges are right now.
  (double, double) get _edges {
    final t = _move.value;
    final forward = _to > _from;
    final front = Curves.easeOutCubic.transform(t);
    final back = Curves.easeInOutCubic.transform(t);
    return (
      _from + (_to - _from) * (forward ? back : front),
      _fromEnd + (_toEnd - _fromEnd) * (forward ? front : back),
    );
  }

  @override
  void didUpdateWidget(_GlidePill old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    // From wherever it is now, so a quick second tap does not jump.
    final (from, fromEnd) = _edges;
    _from = from;
    _fromEnd = fromEnd;
    _to = _left(widget.index);
    _toEnd = _to + 48;
    if (Motion.of(context).reduced) {
      _move.value = 1;
    } else {
      _move.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _move,
    child: widget.child,
    builder: (context, child) {
      final (left, end) = _edges;
      return Positioned(
        left: left,
        top: 0,
        width: end - left,
        height: 48,
        child: child!,
      );
    },
  );
}

/// [builder] with a colour that cross-fades when the tab changes.
Widget _tint(
  BuildContext context,
  Color target,
  Widget Function(Color color) builder,
) => TweenAnimationBuilder<Color?>(
  tween: ColorTween(end: target),
  duration: Motion.of(context).reduced
      ? Duration.zero
      : const Duration(milliseconds: 300),
  builder: (context, color, _) => builder(color ?? target),
);

class _Frosted extends StatelessWidget {
  const _Frosted({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return ClipRRect(
      borderRadius: BorderRadius.circular(100),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: child,
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.label,
    required this.icon,
    required this.active,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final IconData icon;

  /// The filled version, shown while the tab is selected.
  final IconData active;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeIcon = isDark
        ? AppColors.darkBackground
        : AppColors.lightBackground;
    final inactiveIcon = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightNavInactiveIcon;

    return Semantics(
      label: label,
      selected: selected,
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: selected ? activeIcon : inactiveIcon),
            duration: Motion.of(context).normal,
            curve: Motion.standard,
            builder: (context, color, _) =>
                Icon(selected ? active : icon, size: 22, color: color),
          ),
        ),
      ),
    );
  }
}
