import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../player/widgets/turntable/record_disc.dart';

/// The MelodySky mark: black vinyl with its light, an orange label and a cream
/// spindle dot. The native launch screen shows the same picture, made from
/// this widget, so nothing jumps when Flutter takes over.
class RecordMark extends StatelessWidget {
  const RecordMark({
    super.key,
    required this.diameter,
    this.turns = const AlwaysStoppedAnimation(0),
    this.letter = const AlwaysStoppedAnimation(0),
  });

  final double diameter;

  /// How far the label has turned, in turns.
  final Animation<double> turns;

  /// How visible the M on the label is.
  final Animation<double> letter;

  static const label = AppColors.lightPrimary;
  static const cream = Color(0xFFF2EBDD);

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: diameter,
    child: Stack(
      alignment: Alignment.center,
      children: [
        const Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: _VinylLayer())),
        ),
        // Only the label turns; the light on the grooves stays where it is.
        Positioned.fill(
          child: RepaintBoundary(
            child: RotationTransition(
              turns: turns,
              child: CustomPaint(painter: _LabelPainter(letter)),
            ),
          ),
        ),
        const Positioned.fill(child: CustomPaint(painter: _DotPainter())),
      ],
    ),
  );
}

class _VinylLayer extends CustomPainter {
  const _VinylLayer();

  @override
  void paint(Canvas canvas, Size size) {
    // The record's painters draw the vinyl a little inside the box they get.
    final side = size.width * RecordDisc.platterScale;
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    const VinylPainter().paint(canvas, Size.square(side));
    const SheenPainter(light: 0.10).paint(canvas, Size.square(side));
  }

  @override
  bool shouldRepaint(_VinylLayer old) => false;
}

class _LabelPainter extends CustomPainter {
  _LabelPainter(this.letter) : super(repaint: letter);

  final Animation<double> letter;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width * RecordDisc.labelScale / 2;
    canvas.drawCircle(center, radius, Paint()..color = RecordMark.label);
    if (letter.value == 0) return;
    final m = TextPainter(
      text: TextSpan(
        text: 'M',
        style: TextStyle(
          fontFamily: 'Manrope',
          fontSize: radius * 1.1,
          fontWeight: FontWeight.w700,
          fontVariations: const [FontVariation('wght', 700)],
          color: Colors.white.withValues(alpha: letter.value),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    m.paint(canvas, center - Offset(m.width / 2, m.height / 2));
  }

  @override
  bool shouldRepaint(_LabelPainter old) => old.letter != letter;
}

class _DotPainter extends CustomPainter {
  const _DotPainter();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawCircle(
    size.center(Offset.zero),
    size.width * 0.016,
    Paint()..color = RecordMark.cream,
  );

  @override
  bool shouldRepaint(_DotPainter old) => false;
}
