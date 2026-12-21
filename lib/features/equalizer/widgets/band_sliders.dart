import 'package:material_ui/material_ui.dart';

import '../models/presets.dart';

/// One vertical slider per band, with a line through the thumbs.
class BandSliders extends StatelessWidget {
  const BandSliders({
    super.key,
    required this.frequencies,
    required this.gains,
    required this.min,
    required this.max,
    this.onChanged,
  });

  final List<double> frequencies;
  final List<double> gains;
  final double min;
  final double max;

  /// Null greys the sliders out.
  final void Function(int band, double gain)? onChanged;

  /// Room a slider keeps at both ends of its track.
  static const _inset = 20.0;

  static String _decibels(double gain) {
    final rounded = gain.round();
    return rounded > 0 ? '+$rounded' : '$rounded';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = TextStyle(fontSize: 12, color: colors.onSurfaceVariant);
    final change = onChanged;

    // Text is clamped so many bands still fit side by side.
    Widget label(String value) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(value, style: text, maxLines: 1),
    );

    return Column(
      children: [
        Row(
          children: [
            for (final gain in gains)
              Expanded(child: label('${_decibels(gain)} dB')),
          ],
        ),
        Expanded(
          child: CustomPaint(
            painter: _CurvePainter(
              values: [for (final gain in gains) (gain - min) / (max - min)],
              color: change == null ? colors.outline : colors.primary,
              inset: _inset,
            ),
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                activeTrackColor: colors.outline,
                inactiveTrackColor: colors.outline,
                thumbColor: colors.onSurface,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
                overlayShape: const RoundSliderOverlayShape(
                  overlayRadius: _inset,
                ),
              ),
              child: Row(
                children: [
                  for (final (i, gain) in gains.indexed)
                    Expanded(
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: Slider(
                          value: gain.clamp(min, max),
                          min: min,
                          max: max,
                          semanticFormatterCallback: (value) =>
                              '${frequencyLabel(frequencies[i])}, '
                              '${_decibels(value)} decibels',
                          onChanged: change == null
                              ? null
                              : (value) => change(i, value),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Row(
          children: [
            for (final frequency in frequencies)
              Expanded(child: label(frequencyLabel(frequency))),
          ],
        ),
      ],
    );
  }
}

class _CurvePainter extends CustomPainter {
  const _CurvePainter({
    required this.values,
    required this.color,
    required this.inset,
  });

  /// 0 at the bottom of a track, 1 at the top.
  final List<double> values;
  final Color color;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final width = size.width / values.length;
    final points = [
      for (final (i, value) in values.indexed)
        Offset(
          width * (i + 0.5),
          size.height - inset - value.clamp(0, 1) * (size.height - 2 * inset),
        ),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final from = points[i - 1];
      final to = points[i];
      final middle = (from.dx + to.dx) / 2;
      path.cubicTo(middle, from.dy, middle, to.dy, to.dx, to.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_CurvePainter old) =>
      old.color != color || old.values.join() != values.join();
}
