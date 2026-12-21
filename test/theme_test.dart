import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodysky/core/theme/app_theme.dart';

void main() {
  test('buttons are neutral and cards stand off the background', () {
    for (final theme in [
      AppTheme.light,
      AppTheme.dark(),
      AppTheme.dark(amoled: true),
    ]) {
      final colors = theme.colorScheme;
      expect(
        theme.filledButtonTheme.style!.backgroundColor!.resolve({}),
        colors.inverseSurface,
      );
      expect(theme.scaffoldBackgroundColor, colors.surface);
      expect(theme.cardColor, isNot(theme.scaffoldBackgroundColor));
      expect(colors.surfaceTint, Colors.transparent);
    }
  });
}
