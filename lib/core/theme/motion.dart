import 'package:material_ui/material_ui.dart';

/// Every duration and curve in the app.
abstract final class Motion {
  static const standard = Curves.easeOutCubic;
  static const emphasizedCurve = Cubic(0.2, 0, 0, 1);
  static const exit = Curves.easeInCubic;

  /// The timings to use here: all zero when the phone asks for less motion.
  static MotionTimes of(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false
      ? MotionTimes.none
      : MotionTimes.full;
}

class MotionTimes {
  const MotionTimes._({
    required this.fast,
    required this.normal,
    required this.emphasized,
    required this.theme,
    required this.search,
    required this.stagger,
    required this.sheetStagger,
  });

  static const full = MotionTimes._(
    fast: Duration(milliseconds: 150),
    normal: Duration(milliseconds: 250),
    emphasized: Duration(milliseconds: 400),
    theme: Duration(milliseconds: 300),
    search: Duration(milliseconds: 300),
    stagger: Duration(milliseconds: 30),
    sheetStagger: Duration(milliseconds: 20),
  );

  static const none = MotionTimes._(
    fast: Duration.zero,
    normal: Duration.zero,
    emphasized: Duration.zero,
    theme: Duration.zero,
    search: Duration.zero,
    stagger: Duration.zero,
    sheetStagger: Duration.zero,
  );

  /// Taps and icon swaps.
  final Duration fast;

  /// Small transitions.
  final Duration normal;

  /// The player and container transforms.
  final Duration emphasized;
  final Duration theme;

  /// The search bar growing into the search page.
  final Duration search;
  final Duration stagger;
  final Duration sheetStagger;

  bool get reduced => normal == Duration.zero;
}
