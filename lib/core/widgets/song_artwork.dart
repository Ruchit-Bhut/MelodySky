import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/player/bloc/player_bloc.dart';
import '../models/song.dart';
import 'rotating_artwork.dart' show CoverImage;

/// A song's cover, or a generated one. Fills the space it is given.
class SongArtwork extends StatefulWidget {
  const SongArtwork({
    super.key,
    required this.song,
    this.radius = 8,
    this.cacheWidth,
  });

  final int? cacheWidth;

  final Song? song;
  final double radius;

  @override
  State<SongArtwork> createState() => _SongArtworkState();
}

class _SongArtworkState extends State<SongArtwork> {
  late Future<Uint8List?>? _artwork = _load();

  Future<Uint8List?>? _load() {
    final song = widget.song;
    return song == null ? null : context.read<PlayerBloc>().loadArtwork(song);
  }

  bool _changed(Song? old) =>
      old?.id != widget.song?.id || old?.modified != widget.song?.modified;

  @override
  void didUpdateWidget(SongArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_changed(oldWidget.song)) _artwork = _load();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: FutureBuilder<Uint8List?>(
        // A new key drops the previous song's cover at once.
        key: ValueKey((widget.song?.id, widget.song?.modified)),
        future: _artwork,
        initialData: widget.song == null
            ? null
            : context.read<PlayerBloc>().loadedArtwork(widget.song!),
        builder: (context, snapshot) => CoverImage(
          artwork: snapshot.data,
          title: widget.song?.title ?? '',
          cacheWidth: widget.cacheWidth,
        ),
      ),
    );
  }
}
