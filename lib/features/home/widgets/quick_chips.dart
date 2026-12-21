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
    radius: 18,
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(spacing: 8, children: chips),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: glassFillOf(context),
    shape: const StadiumBorder(),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: .min,
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 6),
              Text(label),
            ],
          ),
        ),
      ),
    ),
  );
}
