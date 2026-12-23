import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Every role is spelled out: a role left out is filled in by Material, and
/// those defaults bring pink and purple.
const _lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: AppColors.lightPrimary,
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFF6E3D9),
  onPrimaryContainer: Color(0xFF7A2E12),
  primaryFixed: Color(0xFFF6E3D9),
  primaryFixedDim: AppColors.lightPrimary,
  onPrimaryFixed: Color(0xFF7A2E12),
  onPrimaryFixedVariant: Color(0xFF7A2E12),
  secondary: AppColors.lightSecondary,
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: AppColors.lightSurfaceContainer,
  onSecondaryContainer: AppColors.lightTextPrimary,
  secondaryFixed: Color(0xFFE3EAF3),
  secondaryFixedDim: AppColors.darkSecondary,
  onSecondaryFixed: Color(0xFF1B2F4A),
  onSecondaryFixedVariant: Color(0xFF1B2F4A),
  tertiary: AppColors.lightSecondary,
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFE3EAF3),
  onTertiaryContainer: Color(0xFF1B2F4A),
  tertiaryFixed: Color(0xFFE3EAF3),
  tertiaryFixedDim: AppColors.darkSecondary,
  onTertiaryFixed: Color(0xFF1B2F4A),
  onTertiaryFixedVariant: Color(0xFF1B2F4A),
  error: AppColors.lightError,
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFF6E3D9),
  onErrorContainer: Color(0xFF7A2E12),
  surface: AppColors.lightBackground,
  onSurface: AppColors.lightTextPrimary,
  onSurfaceVariant: AppColors.lightTextSecondary,
  surfaceDim: AppColors.lightOutline,
  surfaceBright: AppColors.lightSurface,
  surfaceContainerLowest: AppColors.lightSurface,
  surfaceContainerLow: Color(0xFFFBFAF7),
  surfaceContainer: AppColors.lightSurfaceContainer,
  surfaceContainerHigh: Color(0xFFE9E4DA),
  surfaceContainerHighest: AppColors.lightOutline,
  outline: AppColors.lightOutline,
  outlineVariant: Color(0xFFECE8E0),
  inverseSurface: AppColors.lightTextPrimary,
  onInverseSurface: AppColors.lightBackground,
  inversePrimary: AppColors.darkPrimary,
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
  surfaceTint: Colors.transparent,
);

const _darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: AppColors.darkPrimary,
  onPrimary: AppColors.darkBackground,
  primaryContainer: Color(0xFF3A2318),
  onPrimaryContainer: Color(0xFFFFD3BF),
  primaryFixed: Color(0xFFF6E3D9),
  primaryFixedDim: AppColors.lightPrimary,
  onPrimaryFixed: Color(0xFF7A2E12),
  onPrimaryFixedVariant: Color(0xFF7A2E12),
  secondary: AppColors.darkSecondary,
  onSecondary: AppColors.darkBackground,
  secondaryContainer: AppColors.darkSurfaceContainer,
  onSecondaryContainer: AppColors.darkTextPrimary,
  secondaryFixed: Color(0xFFE3EAF3),
  secondaryFixedDim: AppColors.darkSecondary,
  onSecondaryFixed: Color(0xFF1B2F4A),
  onSecondaryFixedVariant: Color(0xFF1B2F4A),
  tertiary: AppColors.darkSecondary,
  onTertiary: AppColors.darkBackground,
  tertiaryContainer: Color(0xFF1C2633),
  onTertiaryContainer: Color(0xFFD3E2F5),
  tertiaryFixed: Color(0xFFE3EAF3),
  tertiaryFixedDim: AppColors.darkSecondary,
  onTertiaryFixed: Color(0xFF1B2F4A),
  onTertiaryFixedVariant: Color(0xFF1B2F4A),
  error: AppColors.darkError,
  onError: AppColors.darkBackground,
  errorContainer: Color(0xFF3A2318),
  onErrorContainer: Color(0xFFFFD3BF),
  surface: AppColors.darkBackground,
  onSurface: AppColors.darkTextPrimary,
  onSurfaceVariant: AppColors.darkTextSecondary,
  surfaceDim: AppColors.darkBackground,
  surfaceBright: Color(0xFF262A31),
  surfaceContainerLowest: Color(0xFF0A0B0E),
  surfaceContainerLow: Color(0xFF121418),
  surfaceContainer: AppColors.darkSurface,
  surfaceContainerHigh: AppColors.darkSurfaceContainer,
  surfaceContainerHighest: Color(0xFF262A31),
  outline: AppColors.darkOutline,
  outlineVariant: Color(0xFF22262C),
  inverseSurface: AppColors.darkTextPrimary,
  onInverseSurface: AppColors.darkBackground,
  inversePrimary: AppColors.lightPrimary,
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
  surfaceTint: Colors.transparent,
);

/// Cards and sheets sit on [ThemeData.cardColor], one step off the background.
class AppTheme {
  static final light = _build(
    _lightScheme,
    card: AppColors.lightSurface,
    textButton: AppColors.lightTextButton,
  );

  /// [amoled] swaps the backgrounds for pure black.
  static ThemeData dark({bool amoled = false}) => _build(
    amoled
        ? _darkScheme.copyWith(
            surface: AppColors.amoledBackground,
            surfaceContainer: AppColors.amoledSurface,
          )
        : _darkScheme,
    card: amoled ? AppColors.amoledSurface : AppColors.darkSurface,
    textButton: AppColors.darkPrimary,
  );

  static ThemeData _build(
    ColorScheme colors, {
    required Color card,
    required Color textButton,
  }) {
    // Null leaves Material's own look for disabled controls.
    WidgetStateProperty<Color?> selectable(Color on, Color off) =>
        WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? null
              : states.contains(WidgetState.selected)
              ? on
              : off,
        );
    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surface,
      cardColor: card,
      // Flat: no tint when content scrolls under the app bar.
      appBarTheme: AppBarTheme(
        // Clear, so a page's glow runs up behind its title.
        backgroundColor: Colors.transparent,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      // Also used by FilledButton.tonal.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.inverseSurface,
          foregroundColor: colors.onInverseSurface,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.onSurface,
          side: BorderSide(color: colors.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: textButton),
      ),
      cardTheme: CardThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        modalBackgroundColor: card,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(colors.surfaceContainerHigh),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      switchTheme: SwitchThemeData(
        trackColor: selectable(colors.primary, colors.outline),
        // The thumb must stand out on an outline coloured track.
        thumbColor: selectable(colors.onPrimary, colors.onSurfaceVariant),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 6,
        activeTrackColor: colors.primary,
        inactiveTrackColor: colors.outline,
        thumbColor: colors.primary,
        overlayColor: colors.primary.withValues(alpha: 0.16),
        // A ring round the thumb that grows when held.
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 10,
          pressedElevation: 6,
        ),
        // The value floats above the thumb while it is dragged.
        showValueIndicator: ShowValueIndicator.onDrag,
        valueIndicatorColor: colors.inverseSurface,
        valueIndicatorTextStyle: TextStyle(color: colors.onInverseSurface),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary,
        linearTrackColor: colors.outline,
        refreshBackgroundColor: card,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.inverseSurface,
        actionTextColor: colors.inversePrimary,
        contentTextStyle: TextStyle(color: colors.onInverseSurface),
      ),
    );
  }
}
