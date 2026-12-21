import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// A very faint, still noise over the whole screen, like film. Made once.
class FilmGrain extends StatefulWidget {
  const FilmGrain({super.key});

  static const _size = 128;

  /// 3% opaque.
  static const _alpha = 8;

  static Future<ui.Image>? _image;

  static Future<ui.Image> _make() {
    final random = Random(7);
    final pixels = Uint8List(_size * _size * 4);
    for (var i = 0; i < pixels.length; i += 4) {
      // Premultiplied: a colour channel may not exceed the alpha.
      final grey = random.nextInt(_alpha + 1);
      pixels[i] = pixels[i + 1] = pixels[i + 2] = grey;
      pixels[i + 3] = _alpha;
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      _size,
      _size,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    return done.future;
  }

  @override
  State<FilmGrain> createState() => _FilmGrainState();
}

class _FilmGrainState extends State<FilmGrain> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    (FilmGrain._image ??= FilmGrain._make()).then((image) {
      if (mounted) setState(() => _image = image);
    });
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return IgnorePointer(
      child: RepaintBoundary(
        child: image == null
            ? const SizedBox.expand()
            : CustomPaint(painter: _GrainPainter(image), size: Size.infinite),
      ),
    );
  }
}

class _GrainPainter extends CustomPainter {
  const _GrainPainter(this.image);

  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = ImageShader(
        image,
        TileMode.repeated,
        TileMode.repeated,
        Matrix4.identity().storage,
      ),
  );

  @override
  bool shouldRepaint(_GrainPainter old) => old.image != image;
}
