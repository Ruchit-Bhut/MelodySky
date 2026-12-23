import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/theme/motion.dart';
import '../../../core/utils/format.dart';
import '../../favorites/cubit/favorites_cubit.dart';
import '../bloc/player_bloc.dart';
import '../bloc/player_state.dart';
import 'marquee_text.dart';
import '../../../core/widgets/liquid_heart.dart';

class PlayerTitleRow extends StatelessWidget {
  const PlayerTitleRow({super.key, required this.onOpenFolder});

  final ValueChanged<String> onOpenFolder;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return BlocSelector<PlayerBloc, PlayerState, Song?>(
      selector: (state) => state.currentSong,
      builder: (context, song) {
        final folder = song?.folder;
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 12, 0),
          child: Row(
            crossAxisAlignment: .start,
            children: [
              Expanded(
                // The next song's words fade in, 8 px on their way up.
                child: AnimatedSwitcher(
                  duration: Motion.of(context).normal,
                  switchInCurve: Motion.standard,
                  switchOutCurve: Motion.exit,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topLeft,
                    children: [...previous, ?current],
                  ),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: AnimatedBuilder(
                      animation: animation,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(0, 8 * (1 - animation.value)),
                        child: child,
                      ),
                      child: child,
                    ),
                  ),
                  child: Column(
                    key: ValueKey(song?.id),
                    crossAxisAlignment: .start,
                    children: [
                      MarqueeText(
                        song?.title ?? '',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 28,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                          fontVariations: const [FontVariation('wght', 500)],
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              song?.artist ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (folder != null)
                        ActionChip(
                          avatar: Icon(
                            PhosphorIconsRegular.folder,
                            size: 18,
                            color: colors.onSurfaceVariant,
                          ),
                          label: Text(
                            folderName(folder),
                            overflow: TextOverflow.ellipsis,
                          ),
                          tooltip: 'Open this folder',
                          side: BorderSide(color: colors.outline),
                          onPressed: () => onOpenFolder(folder),
                        ),
                    ],
                  ),
                ),
              ),
              if (song != null) _FavoriteButton(song: song),
            ],
          ),
        );
      },
    );
  }
}

/// The song in one line, beside the mini record in lyrics mode.
class PlayerCompactHeader extends StatelessWidget {
  const PlayerCompactHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return BlocSelector<PlayerBloc, PlayerState, Song?>(
      selector: (state) => state.currentSong,
      builder: (context, song) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 12, 8),
        child: Row(
          children: [
            // The turntable shrinks into this space.
            const SizedBox.square(dimension: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .start,
                children: [
                  Text(
                    song?.title ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    song?.artist ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (song != null) _FavoriteButton(song: song),
          ],
        ),
      ),
    );
  }
}

class _FavoriteButton extends StatefulWidget {
  const _FavoriteButton({required this.song});

  final Song song;

  @override
  State<_FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<_FavoriteButton>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: MotionTimes.full.normal,
  );
  late final _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1, end: 1.25), weight: 1),
    TweenSequenceItem(tween: Tween(begin: 1.25, end: 1), weight: 1),
  ]).animate(_controller);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    final favorites = context.read<FavoritesCubit>();
    favorites.toggle(widget.song);
    if (favorites.isFavorite(widget.song.id)) {
      HapticFeedback.lightImpact();
      _controller.duration = Motion.of(context).normal;
      _controller.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return BlocSelector<FavoritesCubit, FavoritesState, bool>(
      selector: (state) => state.favoriteIds.contains(widget.song.id),
      builder: (context, favorite) => IconButton(
        tooltip: favorite ? 'Remove from favorites' : 'Add to favorites',
        onPressed: _toggle,
        icon: ScaleTransition(
          scale: _scale,
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(
              end: favorite ? colors.primary : colors.onSurfaceVariant,
            ),
            duration: Motion.of(context).fast,
            builder: (context, color, _) => LiquidHeart(
              filled: favorite,
              fill: colors.primary,
              outline: color!,
            ),
          ),
        ),
      ),
    );
  }
}
