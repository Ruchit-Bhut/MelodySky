import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../features/player/widgets/turntable/record_disc.dart';
import 'rotating_artwork.dart' show CoverImage;

/// A record with [artwork] as its label, drawn without the player: for
/// previews, Wrapped and the home screen widget. Turn [turns] to spin it.
class StaticRecord extends StatelessWidget {
  const StaticRecord({
    super.key,
    required this.diameter,
    required this.title,
    this.artwork,
    this.label = 0.44,
    this.turns,
    this.cover,
  });

  /// Drawn as the label in place of [artwork].
  final Widget? cover;

  /// The vinyl's; the platter under it is a little wider.
  final double diameter;
  final String title;
  final Uint8List? artwork;

  /// The label's share of the vinyl.
  final double label;
  final Animation<double>? turns;

  @override
  Widget build(BuildContext context) {
    Widget paint(CustomPainter painter) =>
        Positioned.fill(child: CustomPaint(painter: painter));
    final picture = SizedBox.square(
      dimension: diameter * label,
      child: ClipOval(
        child: cover ?? CoverImage(artwork: artwork, title: title),
      ),
    );
    return SizedBox.square(
      dimension: diameter * RecordDisc.platterScale,
      child: Stack(
        alignment: Alignment.center,
        children: [
          paint(const PlatterPainter(shadow: 0.3)),
          paint(const VinylPainter()),
          paint(const SheenPainter(light: 0.14)),
          if (turns case final turns?)
            RotationTransition(turns: turns, child: picture)
          else
            picture,
          paint(const SpindlePainter()),
        ],
      ),
    );
  }
}
