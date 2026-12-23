import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'time_phase.dart';

/// The main screens, in the order of the bottom tabs.
enum GlowScreen { home, folders, library, insights, settings }

/// One soft light; [color]'s alpha is its strength at the centre.
class GlowLayer {
  const GlowLayer(this.color, this.alignment, this.radius);

  final Color color;

  /// Where the light is, and how far it reaches as a share of the width.
  final Alignment alignment;
  final double radius;

  static const none = GlowLayer(Color(0x00000000), Alignment.topLeft, 1);

  static GlowLayer lerp(GlowLayer a, GlowLayer b, double t) => GlowLayer(
    Color.lerp(a.color, b.color, t)!,
    Alignment.lerp(a.alignment, b.alignment, t)!,
    lerpDouble(a.radius, b.radius, t)!,
  );
}

/// The two lights over a screen's base colour.
class Glow {
  const Glow(this.a, this.b);

  final GlowLayer a;
  final GlowLayer b;

  static const none = Glow(GlowLayer.none, GlowLayer.none);

  static Glow lerp(Glow a, Glow b, double t) =>
      Glow(GlowLayer.lerp(a.a, b.a, t), GlowLayer.lerp(a.b, b.b, t));
}

class GlowTween extends Tween<Glow> {
  GlowTween({super.begin, super.end});

  @override
  Glow lerp(double t) => Glow.lerp(begin!, end!, t);
}

/// The Dusk lights for each screen: warm from the top left, cool from the top
/// right. No purple, no pink.
abstract final class AppGradients {
  static const _clay = Color(0xFF9E4A26);
  static const _peach = Color(0xFFE8966E);
  static const _slate = Color(0xFF2F5583);
  static const _sky = Color(0xFF8FB3E0);
  static const _sage = Color(0xFF5E7052);
  static const _sageLight = Color(0xFFA9BC9A);
  static const _sand = Color(0xFF8A6A45);
  static const _sandLight = Color(0xFFE3C9A3);

  // Strengths are for dark and for light; AMOLED takes 70% of dark.
  static const _screens = {
    GlowScreen.home: (_clay, .55, _peach, .45, _slate, .45, _sky, .40),
    GlowScreen.folders: (_slate, .50, _sky, .45, _sage, .35, _sageLight, .35),
    GlowScreen.library: (_sand, .45, _sandLight, .50, _clay, .30, _peach, .30),
    GlowScreen.insights: (_clay, .50, _peach, .40, _sand, .35, _sandLight, .40),
    GlowScreen.settings: (_slate, .25, _sky, .25, null, 0.0, null, 0.0),
  };

  // The lights of the other phases: warm slot, cool slot, for dark and light.
  // Night keeps its ember faint, at 20%, whichever the screen.
  static const _phaseTones = {
    TimePhase.dawn: (
      Color(0xFF7A4A3A),
      Color(0xFF34506F),
      Color(0xFFF2B49A),
      Color(0xFFBFD4EE),
    ),
    TimePhase.day: (
      Color(0xFF5E5140),
      Color(0xFF2F5583),
      Color(0xFFE8D5B5),
      Color(0xFF9FC0E6),
    ),
    TimePhase.night: (
      Color(0xFF1E2A3A),
      Color(0xFF5A2E1E),
      Color(0xFFC9D3E0),
      Color(0xFFE6C8B8),
    ),
  };
  static const _nightEmber = 0.20;

  /// The two colours a phase lights the screens with, for the preview.
  static (Color, Color) tones(TimePhase phase, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final t = _phaseTones[phase];
    if (t == null) {
      return dark ? (_clay, _slate) : (_peach, _sky);
    }
    return dark ? (t.$1, t.$2) : (t.$3, t.$4);
  }

  // Grey subtitles need 4.5:1; at the listed strength peach was 3.8. Found by
  // test/glow_test.dart, which checks it again.
  static const _lightFade = 0.45;

  static const warm = Alignment(-0.6, -1.1);
  static const cool = Alignment(0.9, -1.0);

  static Glow of(
    GlowScreen screen, {
    required Brightness brightness,
    bool amoled = false,
    TimePhase phase = TimePhase.dusk,
  }) {
    final (darkA, darkAt, lightA, lightAt, darkB, darkBt, lightB, lightBt) =
        _screens[screen]!;
    final dark = brightness == Brightness.dark;
    final fade = dark ? (amoled ? 0.7 : 1.0) : _lightFade;
    GlowLayer layer(Color? color, double strength, Alignment at, double r) =>
        color == null
        ? GlowLayer.none
        : GlowLayer(color.withValues(alpha: strength * fade), at, r);
    final (toneA, toneB) = tones(phase, brightness);
    final dusk = phase == TimePhase.dusk;
    final night = phase == TimePhase.night && dark;
    return Glow(
      layer(
        dusk ? (dark ? darkA : lightA) : toneA,
        dark ? darkAt : lightAt,
        warm,
        1.2,
      ),
      layer(
        dusk
            ? (dark ? darkB : lightB)
            : ((dark ? darkB : lightB) == null ? null : toneB),
        night ? _nightEmber : (dark ? darkBt : lightBt),
        cool,
        0.9,
      ),
    );
  }

  /// Diwali: the warm light leans toward gold. Nothing is added when the glow
  /// is off.
  static Glow golden(Glow glow) => glow.a.color.a == 0
      ? glow
      : Glow(
          GlowLayer(
            Color.lerp(glow.a.color, const Color(0xFFE3B04B), 0.5)!,
            glow.a.alignment,
            glow.a.radius,
          ),
          glow.b,
        );

  /// Christmas: red from the left, green from the right. Nothing is added when
  /// the glow is off.
  static Glow christmas(Glow glow) => glow.a.color.a == 0
      ? glow
      : Glow(
          GlowLayer(
            Color.lerp(glow.a.color, const Color(0xFFC0392B), 0.55)!,
            glow.a.alignment,
            glow.a.radius,
          ),
          GlowLayer(
            Color.lerp(glow.b.color, const Color(0xFF1F7A4D), 0.55)!,
            glow.b.alignment,
            glow.b.radius,
          ),
        );

  /// A search bar or chip standing on the light.
  static Color glassFill(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0x24FFFFFF)
      : const Color(0xCCFFFFFF);
}
