import 'package:material_ui/material_ui.dart';

import '../models/song.dart';
import 'generated_cover.dart';
import 'song_artwork.dart';

/// A folder's cover: up to four of its songs' art, filled with generated ones.
class CollageCover extends StatelessWidget {
  const CollageCover({
    super.key,
    required this.songs,
    required this.name,
    this.radius = 12,
  });

  final List<Song> songs;
  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    Widget tile(int i) => Expanded(
      child: i < songs.length
          ? SongArtwork(song: songs[i], radius: 0)
          // Shifted, so the fillers are not all one color.
          : GeneratedCover('$name${' ' * i}'),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          for (final row in const [0, 2])
            Expanded(
              child: Row(
                crossAxisAlignment: .stretch,
                children: [tile(row), tile(row + 1)],
              ),
            ),
        ],
      ),
    );
  }
}
