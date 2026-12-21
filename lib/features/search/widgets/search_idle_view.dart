import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../favorites/cubit/favorites_cubit.dart';
import '../../history/cubit/history_cubit.dart';
import '../../home/models/home_summary.dart';
import '../../library/view/song_list_page.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../shell/cubit/nav_cubit.dart';
import '../bloc/search_bloc.dart';
import '../bloc/search_event.dart';
import 'search_widgets.dart';

/// What shows before anything is typed: recent searches and ways to browse.
class SearchIdleView extends StatelessWidget {
  const SearchIdleView({
    super.key,
    required this.recents,
    required this.onRecent,
  });

  final List<String> recents;
  final ValueChanged<String> onRecent;

  void _open(
    BuildContext context,
    String title,
    List<Song> Function(List<Song> library) select,
  ) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SongListPage(title: title, select: select),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<SearchBloc>();
    final history = context.read<HistoryCubit>();
    final favorites = context.read<FavoritesCubit>();
    final hidesShort =
        context.read<SettingsCubit>().state.minSongDuration > Duration.zero;
    HomeSummary summary(List<Song> songs) =>
        HomeSummary.from(songs, history.state, DateTime.now());
    final titles = Theme.of(context).textTheme.titleMedium;

    return SliverList.list(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              Expanded(child: Text('Recent searches', style: titles)),
              if (recents.isNotEmpty)
                TextButton(
                  onPressed: () => bloc.add(const RecentsCleared()),
                  child: const Text('Clear all'),
                ),
            ],
          ),
        ),
        if (recents.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text('Songs you search for show up here.'),
          ),
        for (final query in recents)
          ListTile(
            leading: const Icon(PhosphorIconsRegular.clockCounterClockwise),
            title: Text(query, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(
              tooltip: 'Remove "$query"',
              icon: const Icon(PhosphorIconsRegular.x),
              onPressed: () => bloc.add(RecentRemoved(query)),
            ),
            onTap: () => onRecent(query),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text('Browse', style: titles),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SearchChip(
                label: 'Recently added',
                onTap: () => _open(
                  context,
                  'Recently added',
                  (songs) => summary(songs).recentlyAdded,
                ),
              ),
              SearchChip(
                label: 'Most played',
                onTap: () => _open(
                  context,
                  'Most played',
                  (songs) => summary(songs).mostPlayed,
                ),
              ),
              SearchChip(
                label: 'Favorites',
                onTap: () => _open(
                  context,
                  'Favorites',
                  (songs) => [
                    for (final song in songs)
                      if (favorites.isFavorite(song.id)) song,
                  ],
                ),
              ),
              // The hidden songs are never loaded, so this goes to the switch.
              if (hidesShort)
                SearchChip(
                  label: 'Short songs hidden',
                  onTap: () {
                    context.read<NavCubit>().selectTab(NavCubit.settingsTab);
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}
