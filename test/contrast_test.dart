import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/theme/app_colors.dart';
import 'package:melodysky/core/theme/app_gradients.dart';

double _ratio(Color a, Color b) {
  final (hi, lo) = a.computeLuminance() > b.computeLuminance()
      ? (a, b)
      : (b, a);
  return (hi.computeLuminance() + 0.05) / (lo.computeLuminance() + 0.05);
}

Color _over(Color top, Color bottom) => Color.alphaBlend(top, bottom);

void main() {
  // Text needs 4.5. A card, a pill or a hairline only has to be told apart
  // from what it sits on, which a ratio of about 1.15 does on a phone.
  group('text is readable', () {
    test('dark', () {
      for (final on in [
        AppColors.darkBackground,
        AppColors.darkSurface,
        AppColors.darkSurfaceContainer,
      ]) {
        expect(_ratio(AppColors.darkTextSecondary, on), greaterThan(4.5));
        expect(_ratio(AppColors.darkTextPrimary, on), greaterThan(4.5));
      }
      expect(
        _ratio(AppColors.darkBackground, AppColors.darkPrimary),
        greaterThan(4.5),
      );
    });

    test('light', () {
      for (final on in [
        AppColors.lightBackground,
        AppColors.lightSurface,
        AppColors.lightSurfaceContainer,
      ]) {
        expect(_ratio(AppColors.lightTextSecondary, on), greaterThan(4.5));
      }
      expect(
        _ratio(const Color(0xFFFFFFFF), AppColors.lightPrimary),
        greaterThan(4.5),
      );
      expect(
        _ratio(AppColors.lightTextButton, AppColors.lightBackground),
        greaterThan(4.5),
      );
    });
  });

  group('surfaces stand out from what is behind them', () {
    test('dark cards, containers and lines', () {
      expect(
        _ratio(AppColors.darkSurface, AppColors.darkBackground),
        greaterThan(1.15),
      );
      expect(
        _ratio(AppColors.darkSurfaceContainer, AppColors.darkBackground),
        greaterThan(1.3),
      );
      expect(
        _ratio(AppColors.darkOutline, AppColors.darkSurface),
        greaterThan(1.5),
      );
    });

    test('amoled cards', () {
      expect(
        _ratio(AppColors.amoledSurface, AppColors.amoledBackground),
        greaterThan(1.15),
      );
    });

    test('light lines and containers', () {
      expect(
        _ratio(AppColors.lightOutline, AppColors.lightSurface),
        greaterThan(1.5),
      );
      expect(
        _ratio(AppColors.lightOutline, AppColors.lightBackground),
        greaterThan(1.4),
      );
    });

    test('the dark glass pill', () {
      final glass = _over(
        AppGradients.glassFill(Brightness.dark),
        AppColors.darkBackground,
      );
      expect(_ratio(glass, AppColors.darkBackground), greaterThan(1.4));
      expect(_ratio(AppColors.darkTextSecondary, glass), greaterThan(4.5));
    });
  });
}
