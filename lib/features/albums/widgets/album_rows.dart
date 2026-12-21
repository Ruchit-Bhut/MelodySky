import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/motion.dart';
import '../../../core/widgets/song_artwork.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_event.dart';
import '../../player/widgets/player_launch.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../cubit/albums_cubit.dart';
import '../models/album.dart';
import 'album_sheets.dart';

/// Where the rows start and how tall they are, for the letter index.
class AlbumRowGeometry {
  double start = 0;
  double extent = 1;
  int perRow = 3;

  /// The scroll offset of the row holding album number [index].
  double offsetOf(int index) => start + index ~/ perRow * extent;
}

/// Albums in rows: on a shelf each row stands on a plank, in the grid each
/// sleeve has its name under it. Built lazily, one fixed-height row at a time.
class AlbumRows extends StatelessWidget {
  const AlbumRows({super.key, required this.geometry});

  final AlbumRowGeometry geometry;

  static const _pad = 16.0;
  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    final shelf = context.select((SettingsCubit c) => c.state.albumShelf);
    final albums = context.select((AlbumsCubit c) => c.state.albums);
    if (albums.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'No albums yet. Songs need an album name in their tags.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final wide = width >= 600;
        final perRow = shelf ? (wide ? 5 : 3) : (wide ? 4 : 2);
        final size = (width - 2 * _pad - _gap * (perRow - 1)) / perRow;
        final extent = shelf ? size + 40 : size + 64;
        geometry
          ..start = constraints.precedingScrollExtent
          ..extent = extent
          ..perRow = perRow;
        return SliverFixedExtentList(
          itemExtent: extent,
          delegate: SliverChildBuilderDelegate(
            childCount: (albums.length / perRow).ceil(),
            (context, row) => _AlbumRow(
              key: ValueKey((shelf, perRow, albums[row * perRow].name)),
              albums: albums.sublist(
                row * perRow,
                min(albums.length, (row + 1) * perRow),
              ),
              size: size,
              shelf: shelf,
            ),
          ),
        );
      },
    );
  }
}

class _AlbumRow extends StatefulWidget {
  const _AlbumRow({
    super.key,
    required this.albums,
    required this.size,
    required this.shelf,
  });

  final List<Album> albums;
  final double size;
  final bool shelf;

  @override
  State<_AlbumRow> createState() => _AlbumRowState();
}

class _AlbumRowState extends State<_AlbumRow> {
  /// The sleeve that is out, and how far its record is: 0 in, 1 half, 2 out.
  int? _open;
  int _stage = 0;

  Future<void> _tap(BuildContext sleeve, int i) async {
    if (_open != null) return;
    final album = widget.albums[i];
    final player = context.read<PlayerBloc>();
    final reduced = Motion.of(context).reduced;
    setState(() {
      _open = i;
      _stage = widget.shelf ? 1 : 0;
    });
    final play = await showAlbumSheet(context, album);
    if (!mounted) return;
    if (play ?? false) {
      if (widget.shelf) {
        setState(() => _stage = 2);
        if (!reduced) {
          await Future<void>.delayed(const Duration(milliseconds: 400));
        }
      }
      player.add(SongsPlayRequested(album.songs, 0));
      if (mounted && sleeve.mounted) {
        openPlayerFrom(
          sleeve,
          songId: album.songs.first.id,
          radius: BorderRadius.circular(4),
        );
      }
    }
    if (mounted) {
      setState(() {
        _open = null;
        _stage = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final plank = dark ? const Color(0xFF2A2520) : const Color(0xFFC9B79C);
    final size = widget.size;
    // The open sleeve is painted last, so its record is not hidden.
    final order = [
      for (var i = 0; i < widget.albums.length; i++)
        if (i != _open) i,
      ?_open,
    ];
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (widget.shelf)
          Positioned(
            left: 0,
            right: 0,
            bottom: 10,
            height: 16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: plank,
                // The front edge, 2 px darker, and the shadow under it.
                border: Border(
                  bottom: BorderSide(
                    color: Color.lerp(plank, Colors.black, 0.3)!,
                    width: 2,
                  ),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x40000000),
                    offset: Offset(0, 4),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
          ),
        for (final i in order)
          Positioned(
            left: AlbumRows._pad + i * (size + AlbumRows._gap),
            bottom: widget.shelf ? 24 : null,
            top: widget.shelf ? null : 8,
            width: size,
            child: Builder(
              builder: (sleeve) => _Sleeve(
                album: widget.albums[i],
                size: size,
                stage: i == _open ? _stage : 0,
                showName: !widget.shelf,
                onTap: () => _tap(sleeve, i),
                onLongPress: () => showAlbumMenu(context, widget.albums[i]),
              ),
            ),
          ),
      ],
    );
  }
}

class _Sleeve extends StatelessWidget {
  const _Sleeve({
    required this.album,
    required this.size,
    required this.stage,
    required this.showName,
    required this.onTap,
    required this.onLongPress,
  });

  final Album album;
  final double size;
  final int stage;
  final bool showName;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.of(context).reduced;
    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 400);
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: 'Album ${album.name} by ${album.artist}',
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      onLongPress: onLongPress,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: .stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Its own layer: a sleeve moving does not repaint the others.
            RepaintBoundary(
              child: SizedBox(
                height: size,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: AnimatedSlide(
                        offset: Offset(switch (stage) {
                          1 => 0.45,
                          2 => 0.92,
                          _ => 0.0,
                        }, 0),
                        duration: duration,
                        curve: Motion.standard,
                        child: _Record(size: size),
                      ),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: stage > 0 && !reduced ? 1 : 0),
                      duration: duration,
                      curve: Motion.standard,
                      builder: (context, t, child) => Transform(
                        alignment: Alignment.bottomCenter,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.002)
                          ..rotateX(-t * 8 * pi / 180),
                        child: child,
                      ),
                      child: _Cover(album: album, size: size),
                    ),
                  ],
                ),
              ),
            ),
            if (showName) ...[
              const SizedBox(height: 6),
              Text(
                album.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium,
              ),
              Text(
                album.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The sleeve: the cover with a darker spine on the left and a light edge on
/// top.
class _Cover extends StatelessWidget {
  const _Cover({required this.album, required this.size});

  final Album album;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        SongArtwork(song: album.songs.first, radius: 2, cacheWidth: 300),
        const Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 3,
          child: ColoredBox(color: Color(0x59000000)),
        ),
        const Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 1,
          child: ColoredBox(color: Color(0x4DFFFFFF)),
        ),
      ],
    ),
  );
}

class _Record extends StatelessWidget {
  const _Record({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Align(
    child: Container(
      width: size * 0.94,
      height: size * 0.94,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF0B0B0C),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      alignment: Alignment.center,
      child: Container(
        width: size * 0.3,
        height: size * 0.3,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFFDD5A2B),
        ),
      ),
    ),
  );
}
