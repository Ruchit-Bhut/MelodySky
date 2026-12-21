import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// One line. Longer text scrolls round and round, resting at its start.
class MarqueeText extends StatelessWidget {
  const MarqueeText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Measured exactly as Text draws it, letter spacing and all, or the
        // loop ends short of the start.
        final drawn = DefaultTextStyle.of(context).style.merge(style);
        final painter = TextPainter(
          text: TextSpan(text: text, style: drawn),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final size = painter.size;
        painter.dispose();
        final fits = size.width <= constraints.maxWidth;
        if (fits || MediaQuery.disableAnimationsOf(context)) {
          return Text(
            text,
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
        }
        return _Scrolling(
          key: ValueKey((text, size.width)),
          text: text,
          style: drawn,
          size: size,
        );
      },
    );
  }
}

class _Scrolling extends StatefulWidget {
  const _Scrolling({
    super.key,
    required this.text,
    required this.style,
    required this.size,
  });

  final String text;
  final TextStyle style;

  /// The text on one line.
  final Size size;

  @override
  State<_Scrolling> createState() => _ScrollingState();
}

class _ScrollingState extends State<_Scrolling>
    with SingleTickerProviderStateMixin {
  static const _rest = 1.5;
  static const _speed = 35.0;
  static const _gap = 48.0;
  static const _fade = 16.0;

  late final _seconds = _rest + (widget.size.width + _gap) / _speed;

  /// One rest and one trip. Muted by itself while another page covers this one.
  late final _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_seconds * 1000).round()),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final line = Text(widget.text, style: widget.style, maxLines: 1);
    final trip = widget.size.width + _gap;
    return RepaintBoundary(
      child: SizedBox(
        width: double.infinity,
        height: widget.size.height,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final moved =
                max(0.0, _controller.value * _seconds - _rest) * _speed;
            return ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) {
                final edge = min(_fade / bounds.width, 0.5);
                return LinearGradient(
                  colors: [
                    // Fades on the left only mid-trip: none at the start, and
                    // gone again as the next copy arrives there.
                    Color.fromRGBO(
                      0,
                      0,
                      0,
                      1 - (min(moved, trip - moved) / _fade).clamp(0, 1),
                    ),
                    const Color(0xFF000000),
                    const Color(0xFF000000),
                    const Color(0x00000000),
                  ],
                  stops: [0, edge, 1 - edge, 1],
                ).createShader(bounds);
              },
              child: ClipRect(
                child: Transform.translate(
                  offset: Offset(-moved, 0),
                  child: child,
                ),
              ),
            );
          },
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            maxWidth: double.infinity,
            child: Row(
              mainAxisSize: .min,
              spacing: _gap,
              // The second copy makes the loop seamless; read it only once.
              children: [
                line,
                ExcludeSemantics(child: line),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
