import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/albums_cubit.dart';
import 'album_rows.dart';

/// A column of letters on the right edge; touching one jumps to its albums.
class LetterIndex extends StatelessWidget {
  const LetterIndex({
    super.key,
    required this.controller,
    required this.geometry,
  });

  final ScrollController controller;
  final AlbumRowGeometry geometry;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AlbumsCubit>().state;
    if (!state.showAlbums || !state.sort.indexed || state.albums.length < 12) {
      return const SizedBox.shrink();
    }
    final first = <String, int>{};
    for (final (i, album) in state.albums.indexed) {
      first.putIfAbsent(album.letter(state.sort), () => i);
    }
    final letters = first.keys.toList();
    final style = Theme.of(context).textTheme.labelSmall;

    void jump(double dy, double height) {
      final i = (dy / height * letters.length).floor().clamp(
        0,
        letters.length - 1,
      );
      if (!controller.hasClients) return;
      controller.jumpTo(
        geometry
            .offsetOf(first[letters[i]]!)
            .clamp(0, controller.position.maxScrollExtent),
      );
    }

    return Align(
      alignment: Alignment.centerRight,
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            final height = (letters.length * 16.0).clamp(0.0, box.maxHeight);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => jump(d.localPosition.dy, height),
              onVerticalDragUpdate: (d) => jump(d.localPosition.dy, height),
              child: SizedBox(
                width: 24,
                height: height,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final l in letters)
                      Text(l, style: style, textAlign: TextAlign.center),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
