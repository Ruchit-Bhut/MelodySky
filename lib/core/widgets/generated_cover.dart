import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// A flat cover for something with no art: a letter on a Dusk color. The same
/// name always gets the same color.
class GeneratedCover extends StatelessWidget {
  const GeneratedCover(this.name, {super.key});

  final String name;

  static const _colors = [
    AppColors.lightPrimary,
    AppColors.lightSecondary,
    AppColors.lightTextButton,
    AppColors.lightNavActive,
    AppColors.lightTextSecondary,
  ];

  static Color colorFor(String name) =>
      _colors[name.codeUnits.fold(0, (sum, c) => sum + c) % _colors.length];

  static String letterFor(String name) {
    final found = RegExp(r'[\p{L}\p{N}]', unicode: true).firstMatch(name);
    // M for MelodySky, when there is nothing to take a letter from.
    return found?[0]?.toUpperCase() ?? 'M';
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: colorFor(name),
    child: LayoutBuilder(
      builder: (context, constraints) => Center(
        child: ExcludeSemantics(
          child: Text(
            letterFor(name),
            // Sized to the cover, not to the reader's text size.
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: constraints.biggest.shortestSide * 0.45,
              height: 1,
              fontWeight: FontWeight.w700,
              fontVariations: const [FontVariation('wght', 700)],
              color: AppColors.lightBackground,
            ),
          ),
        ),
      ),
    ),
  );
}
