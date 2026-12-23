import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/festival_cubit.dart';

/// The festival's mark on the record label. Still, so it costs nothing while
/// the label turns, and it never takes a touch.
class FestivalLabel extends StatelessWidget {
  const FestivalLabel({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocSelector<FestivalCubit, FestivalState, String?>(
        selector: (state) => state.festival?.id,
        // Christmas is the snow and the bar; the record stays plain.
        builder: (context, id) => id == null || id == 'christmas'
            ? const SizedBox.shrink()
            : IgnorePointer(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _LabelPainter(id),
                ),
              ),
      );
}

class _LabelPainter extends CustomPainter {
  const _LabelPainter(this.id);

  final String id;

  static const _orange = Color(0xFFDD5A2B);
  static const _red = Color(0xFFB3322A);
  static const _gold = Color(0xFFE3B04B);
  static const _sky = Color(0xFF8FB3E0);
  static const _sage = Color(0xFFA9BC9A);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final disc = Rect.fromCircle(center: c, radius: r);
    final paint = Paint();
    switch (id) {
      case 'navratri':
        // Garba: a ring of dots and eight petals, in three colours.
        const colors = [_orange, _red, _gold];
        for (var i = 0; i < 16; i++) {
          final a = i * pi / 8;
          paint.color = colors[i % 3].withValues(alpha: 0.7);
          canvas.drawCircle(
            c + Offset(cos(a), sin(a)) * r * 0.84,
            r * 0.05,
            paint,
          );
        }
        paint
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * 0.07;
        for (var i = 0; i < 8; i++) {
          final a = i * pi / 4;
          paint.color = colors[i % 3].withValues(alpha: 0.55);
          canvas.drawLine(
            c + Offset(cos(a), sin(a)) * r * 0.4,
            c + Offset(cos(a), sin(a)) * r * 0.7,
            paint,
          );
        }
      case 'diwali':
        // The glow of a diya, from the middle.
        paint.shader = RadialGradient(
          colors: [
            _gold.withValues(alpha: 0.5),
            _orange.withValues(alpha: 0.18),
            _orange.withValues(alpha: 0),
          ],
        ).createShader(disc);
        canvas.drawCircle(c, r, paint);
      case 'holi':
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.12
          ..shader = const SweepGradient(
            colors: [_orange, _gold, _sage, _sky, _orange],
          ).createShader(disc);
        paint.color = paint.color.withValues(alpha: 0.5);
        canvas.drawCircle(c, r * 0.92, paint);
      case 'christmas' || 'newyear':
        paint.shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFFFFFF).withValues(alpha: 0.28),
            const Color(0x00FFFFFF),
            const Color(0xFFFFFFFF).withValues(alpha: 0.12),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(disc);
        canvas.drawCircle(c, r, paint);
    }
  }

  @override
  bool shouldRepaint(_LabelPainter old) => old.id != id;
}
