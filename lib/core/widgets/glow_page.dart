import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/christmas/widgets/snow_fall.dart';
import '../../features/festival/cubit/festival_cubit.dart';
import '../../features/settings/cubit/settings_cubit.dart';
import '../theme/app_gradients.dart';
import 'gradient_background.dart';

/// The app's background for a page opened over the tabs: the same glow, and the
/// festival's snow. Its Scaffold must be transparent.
class GlowPage extends StatelessWidget {
  const GlowPage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Null without the app's cubits, such as a lone page in a test.
    final (glow, amoled) = context.select(
      (SettingsCubit? c) =>
          (c?.state.backgroundGlow ?? false, c?.state.amoledBlack ?? false),
    );
    final festival = context.select(
      (FestivalCubit? c) => c?.state.festival?.id,
    );
    final lights = glow
        ? AppGradients.of(
            GlowScreen.home,
            brightness: theme.brightness,
            amoled: amoled,
          )
        : Glow.none;
    return Stack(
      children: [
        Positioned.fill(
          child: GradientBackground(
            base: theme.scaffoldBackgroundColor,
            glow: switch (festival) {
              'diwali' => AppGradients.golden(lights),
              'christmas' => AppGradients.christmas(lights),
              _ => lights,
            },
          ),
        ),
        const Positioned.fill(child: SnowFall()),
        child,
      ],
    );
  }
}
