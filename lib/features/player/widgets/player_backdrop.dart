import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_gradients.dart';
import '../../../core/widgets/gradient_background.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../cubit/artwork_color_cubit.dart';
import 'album_tone.dart';

/// The player's background: the cover's main colour as light from the top and
/// a little warmth from the bottom left. Without a cover, Home's light.
class PlayerBackdrop extends StatelessWidget {
  const PlayerBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final dark = theme.brightness == Brightness.dark;
    final (glow, amoled) = context.select(
      (SettingsCubit c) => (c.state.backgroundGlow, c.state.amoledBlack),
    );
    final color = context.watch<ArtworkColorCubit>().state;
    final Glow lights;
    if (!glow) {
      lights = Glow.none;
    } else if (color == null) {
      lights = AppGradients.of(
        GlowScreen.home,
        brightness: theme.brightness,
        amoled: amoled,
      );
    } else {
      lights = Glow(
        GlowLayer(
          albumTone(
            color,
            theme.brightness,
          ).withValues(alpha: dark ? 0.55 : 0.45),
          const Alignment(0, -1),
          // Gone by 55% of the height.
          0.55 * size.height / size.width,
        ),
        // Nothing at the bottom, so the queue sits on the same colour.
        GlowLayer.none,
      );
    }
    return GradientBackground(
      base: theme.scaffoldBackgroundColor,
      glow: lights,
      duration: const Duration(milliseconds: 600),
    );
  }
}
