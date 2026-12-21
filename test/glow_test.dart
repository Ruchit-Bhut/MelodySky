import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/theme/app_colors.dart';
import 'package:melodysky/core/theme/app_gradients.dart';
import 'package:melodysky/core/theme/time_phase.dart';
import 'package:melodysky/core/widgets/gradient_background.dart';
import 'package:melodysky/features/player/widgets/album_tone.dart';
import 'package:melodysky/features/shell/cubit/nav_cubit.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  test('album tone is calm, in range, and never purple', () {
    for (final hue in [0.0, 120.0, 215.0, 280.0, 300.0]) {
      for (final brightness in Brightness.values) {
        final tone = HSLColor.fromColor(
          albumTone(HSLColor.fromAHSL(1, hue, 1, 0.5).toColor(), brightness),
        );
        final dark = brightness == Brightness.dark;
        expect(tone.saturation, lessThanOrEqualTo(0.55 + 0.01));
        expect(
          tone.lightness,
          inInclusiveRange(dark ? 0.24 : 0.69, dark ? 0.41 : 0.83),
        );
        expect(tone.hue < 255 || tone.hue > 335, isTrue);
      }
    }
  });

  test('swiping steps one tab and stops at the ends', () {
    final nav = NavCubit();
    nav.step(-1);
    expect(nav.state.currentIndex, 0);
    nav.step(1);
    nav.step(1);
    expect(nav.state.currentIndex, 2);
    for (var i = 0; i < 9; i++) {
      nav.step(1);
    }
    expect(nav.state.currentIndex, 4);
  });

  // Draws each screen's background and reads the pixels under the text.
  for (final (name, brightness, base, amoled) in [
    ('light', Brightness.light, AppColors.lightBackground, false),
    ('dark', Brightness.dark, AppColors.darkBackground, false),
    ('amoled', Brightness.dark, AppColors.amoledBackground, true),
  ]) {
    testWidgets('text stays readable on the $name glow', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final text = brightness == Brightness.dark
          ? AppColors.darkTextSecondary
          : AppColors.lightTextSecondary;
      for (final (screen, phase) in [
        for (final s in GlowScreen.values)
          for (final p in TimePhase.values) (s, p),
      ]) {
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: GradientBackground(
                base: base,
                glow: AppGradients.of(
                  screen,
                  brightness: brightness,
                  amoled: amoled,
                  phase: phase,
                ),
              ),
            ),
          ),
        );
        final image = await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final picture = await boundary.toImage();
          final data = await picture.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          return (picture.width, data!);
        });
        final (width, data) = image!;
        // Everywhere a title or a line under it can be: the top 300 dp.
        var worst = 99.0;
        for (var y = 40; y < 300; y += 10) {
          for (var x = 16; x < 400; x += 16) {
            final i = (y * width + x) * 4;
            final pixel = Color.fromARGB(
              255,
              data.getUint8(i),
              data.getUint8(i + 1),
              data.getUint8(i + 2),
            );
            worst = min(worst, _contrast(text, pixel));
          }
        }
        expect(
          worst,
          greaterThanOrEqualTo(4.5),
          reason: '$name ${screen.name} ${phase.name}',
        );
      }
    });
  }
}
