import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/settings/cubit/settings_cubit.dart';
import '../theme/app_gradients.dart';
import '../theme/motion.dart';

/// A base colour with [glow] over it, fixed to the screen.
///
/// Each light falls off in several steps rather than two, which keeps the bands
/// out of a slow fade on a plain black screen.
class GradientBackground extends StatelessWidget {
  const GradientBackground({
    super.key,
    required this.base,
    required this.glow,
    this.duration = const Duration(milliseconds: 400),
  });

  final Color base;
  final Glow glow;

  /// How long a change of [glow] takes to cross-fade.
  final Duration duration;

  static const _stops = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0];

  /// Half a cosine: strong near the middle, gone smoothly at the edge.
  static final _falloff = [
    for (final stop in _stops) 0.5 * (1 + cos(pi * stop)),
  ];

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: TweenAnimationBuilder<Glow>(
      tween: GlowTween(end: glow),
      duration: Motion.of(context).reduced ? Duration.zero : duration,
      builder: (context, glow, _) => Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: base),
          _layer(glow.a),
          _layer(glow.b),
        ],
      ),
    ),
  );

  Widget _layer(GlowLayer layer) => layer.color.a == 0
      ? const SizedBox.shrink()
      : DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: layer.alignment,
              radius: layer.radius,
              colors: [
                for (final share in _falloff)
                  layer.color.withValues(alpha: layer.color.a * share),
              ],
              stops: _stops,
            ),
          ),
        );
}

/// The fill for a search bar or chip: frosted on the glow, the usual container
/// colour when the glow is off.
Color glassFillOf(BuildContext context) {
  final theme = Theme.of(context);
  // Null where there are no settings, such as a lone widget in a test.
  final glow = context.watch<SettingsCubit?>()?.state.backgroundGlow ?? false;
  return glow
      ? AppGradients.glassFill(theme.brightness)
      : theme.colorScheme.secondaryContainer;
}

/// A hairline round a glass pill, so it stands out from the light behind it.
BorderSide glassEdge(BuildContext context) => BorderSide(
  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.14),
);
