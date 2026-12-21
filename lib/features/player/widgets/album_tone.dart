import 'package:material_ui/material_ui.dart';

/// Tames a cover's main colour into something calm for a background: soft
/// colour, a safe lightness, and never purple or magenta.
Color albumTone(Color color, Brightness brightness) {
  final hsl = HSLColor.fromColor(color);
  final dark = brightness == Brightness.dark;
  // Purples and magentas turn to the slate blue the rest of the app uses.
  final hue = hsl.hue >= 260 && hsl.hue <= 330 ? 215.0 : hsl.hue;
  return HSLColor.fromAHSL(
    1,
    hue,
    hsl.saturation.clamp(0.0, 0.55),
    hsl.lightness.clamp(dark ? 0.25 : 0.70, dark ? 0.40 : 0.82),
  ).toColor();
}
