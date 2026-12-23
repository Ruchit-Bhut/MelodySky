import '../../../core/widgets/gradient_background.dart';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/widgets/container_transform.dart';
import '../../favorites/cubit/favorites_cubit.dart';
import '../../library/view/song_list_page.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_event.dart';
import '../models/home_summary.dart';

/// Shortcuts in a row: shuffle, and the lists asked for most.
class QuickChips extends StatelessWidget {
  const QuickChips({super.key, required this.summary});

  final HomeSummary summary;

  /// A chip that grows into the list it names.
  Widget _list(
    BuildContext context,
    IconData icon,
    String label,
    List<Song> Function(List<Song> library) select,
  ) => ContainerTransform(
    color: glassFillOf(context),
    radius: 20,
    page: (_) => SongListPage(title: label, select: select),
    closed: (context, open) => _Chip(icon: icon, label: label, onTap: open),
  );

  @override
  Widget build(BuildContext context) {
    final favorites = context.read<FavoritesCubit>();
    final chips = [
      _Chip(
        icon: PhosphorIconsRegular.shuffle,
        label: 'Shuffle all',
        onTap: () =>
            context.read<PlayerBloc>().add(const ShuffleAllRequested()),
      ),
      _list(
        context,
        PhosphorIconsFill.heart,
        'Favorites',
        (songs) => [
          for (final song in songs)
            if (favorites.isFavorite(song.id)) song,
        ],
      ),
      _list(
        context,
        PhosphorIconsRegular.trendUp,
        'Most played',
        (_) => summary.mostPlayed,
      ),
      _list(
        context,
        PhosphorIconsRegular.sparkle,
        'Recently added',
        (_) => summary.recentlyAdded,
      ),
    ];
    // Two by two: all four are in view, none hidden off the edge.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        spacing: 8,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(child: chips[0]),
              Expanded(child: chips[1]),
            ],
          ),
          Row(
            spacing: 8,
            children: [
              Expanded(child: chips[2]),
              Expanded(child: chips[3]),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: glassFillOf(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: glassEdge(context),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SizedBox.square(
                    dimension: 38,
                    child: Icon(icon, size: 20, color: colors.primary),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
