import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/generated_cover.dart';

/// The label of the widget's record, alone on a clear square the size of the
/// whole turntable, so the widget can turn it about its middle.
class WidgetLabel extends StatelessWidget {
  const WidgetLabel({super.key, this.title = '', this.artwork});

  static const size = 300.0;

  /// The vinyl in widget_disc.png, and the label's share of it.
  static const diameter = 232.0;
  static const _share = 0.44;

  final String title;

  /// Decoded beforehand: the picture is drawn in one frame.
  final ui.Image? artwork;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Center(
      child: SizedBox.square(
        dimension: diameter * _share,
        child: ClipOval(
          child: artwork == null
              ? GeneratedCover(title)
              : RawImage(image: artwork, fit: BoxFit.cover),
        ),
      ),
    ),
  );
}
