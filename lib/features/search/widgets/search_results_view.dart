import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/container_transform.dart';
import '../../../core/widgets/equalizer_bars.dart';
import '../../../core/widgets/song_artwork.dart';
import '../../library/view/song_list_page.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_event.dart';
import '../../player/bloc/player_state.dart';
import '../../player/widgets/player_launch.dart';
import '../../playlists/view/playlist_page.dart';
import '../bloc/search_bloc.dart';
import '../bloc/search_event.dart';
import '../data/search_engine.dart';
import '../data/search_scope.dart';
import 'search_widgets.dart';
import '../../player/widgets/player_options_sheet.dart';

/// Matches in sections: the best one, then songs, folders, artists, albums and
/// playlists. Empty sections are left out.
class SearchResultsView extends StatelessWidget {
  const SearchResultsView({
    super.key,
    required this.results,
    required this.query,
    required this.scope,
  });

  final SearchResults results;
  final String query;
  final SearchScope scope;

  static const _songsShown = 5;

  @override
  Widget build(BuildContext context) {
    final songs = results.songs;
    final capped = scope == SearchScope.all && songs.length > _songsShown;
    final top = results.top;
    final rows = <Widget Function(BuildContext)>[
      if (top != null) ...[
        (_) => const _Header('Top result'),
        (_) => _TopResult(item: top, songs: songs, query: query),
      ],
      if (songs.isNotEmpty) ...[
        (context) => _Header(
          'Songs',
          count: songs.length,
          onSeeAll: capped
              ? () => context.read<SearchBloc>().add(
                  const ScopeChanged(SearchScope.songs),
                )
              : null,
        ),
        for (var i = 0; i < (capped ? _songsShown : songs.length); i++)
          (_) => _SongRow(songs: songs, index: i, query: query),
      ],
      for (final (title, groups) in [
        ('Folders', results.folders),
        ('Artists', results.artists),
        ('Albums', results.albums),
        ('Playlists', results.playlists),
      ])
        if (groups.isNotEmpty) ...[
          (_) => _Header(title, count: groups.length),
          for (final group in groups)
            (_) => _GroupRow(group: group, query: query),
        ],
    ];
    return SliverList.builder(
      itemCount: rows.length,
      itemBuilder: (context, i) => rows[i](context),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title, {this.count, this.onSeeAll});

  final String title;
  final int? count;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
    child: SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: Text(
              count == null ? title : '$title · $count',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (onSeeAll != null)
            TextButton(onPressed: onSeeAll, child: const Text('See all')),
        ],
      ),
    ),
  );
}

/// Saves the query and puts the keyboard away before something opens.
void _chosen(BuildContext context, String query) {
  FocusScope.of(context).unfocus();
  context.read<SearchBloc>().add(ResultTapped(query));
}

/// Plays [songs] from [index]; the player grows out of the row.
class _SongTile extends StatelessWidget {
  const _SongTile({
    required this.songs,
    required this.index,
    required this.query,
    required this.builder,
    this.radius = BorderRadius.zero,
    this.color,
  });

  final List<Song> songs;
  final int index;
  final String query;
  final BorderRadius radius;
  final Color? color;
  final Widget Function(BuildContext context, VoidCallback open) builder;

  @override
  Widget build(BuildContext context) => PlayerLaunchTile(
    key: ValueKey(songs[index].id),
    song: songs[index],
    radius: radius,
    color: color,
    onTap: () {
      _chosen(context, query);
      context.read<PlayerBloc>().add(SongsPlayRequested(songs, index));
    },
    builder: builder,
  );
}

class _Playing extends StatelessWidget {
  const _Playing({required this.song});

  final Song song;

  @override
  Widget build(BuildContext context) =>
      BlocSelector<PlayerBloc, PlayerState, bool?>(
        selector: (state) =>
            state.currentSong?.id == song.id ? state.isPlaying : null,
        builder: (context, playing) => playing == null
            ? const SizedBox.shrink()
            : EqualizerBars(playing: playing, size: 18),
      );
}

class _SongRow extends StatelessWidget {
  const _SongRow({
    required this.songs,
    required this.index,
    required this.query,
  });

  final List<Song> songs;
  final int index;
  final String query;

  @override
  Widget build(BuildContext context) {
    final song = songs[index];
    return _SongTile(
      songs: songs,
      index: index,
      query: query,
      builder: (context, open) => ListTile(
        leading: SizedBox.square(
          dimension: 48,
          child: LaunchArtwork(child: SongArtwork(song: song)),
        ),
        title: Highlighted(song.title, query),
        subtitle: Highlighted(song.artist, query),
        trailing: Row(
          mainAxisSize: .min,
          children: [
            _Playing(song: song),
            const SizedBox(width: 8),
            Text(formatTime(song.duration)),
          ],
        ),
        onTap: open,
        onLongPress: () => showSongMenu(context, song),
      ),
    );
  }
}

IconData _iconFor(SearchScope kind) => switch (kind) {
  SearchScope.folders => PhosphorIconsRegular.folder,
  SearchScope.artists => PhosphorIconsRegular.user,
  SearchScope.albums => PhosphorIconsRegular.vinylRecord,
  SearchScope.playlists => PhosphorIconsRegular.queue,
  SearchScope.all || SearchScope.songs => PhosphorIconsRegular.musicNote,
};

Widget _pageFor(SearchGroup group) => switch (group.kind) {
  SearchScope.playlists => PlaylistPage(id: group.id),
  final kind => SongListPage(
    title: group.name,
    select: (songs) => [
      for (final song in songs)
        if (group.id ==
            switch (kind) {
              SearchScope.folders => song.folder,
              SearchScope.artists => song.artist,
              _ => song.album,
            })
          song,
    ],
  ),
};

class _GroupRow extends StatelessWidget {
  const _GroupRow({required this.group, required this.query});

  final SearchGroup group;
  final String query;

  @override
  Widget build(BuildContext context) => ContainerTransform(
    key: ValueKey((group.kind, group.id)),
    page: (_) => _pageFor(group),
    closed: (context, open) => ListTile(
      leading: Icon(_iconFor(group.kind)),
      title: Highlighted(group.name, query),
      subtitle: Text(counted(group.count, 'song')),
      onTap: () {
        _chosen(context, query);
        open();
      },
    ),
  );
}

class _TopResult extends StatelessWidget {
  const _TopResult({
    required this.item,
    required this.songs,
    required this.query,
  });

  /// A [Song] or a [SearchGroup].
  final Object item;
  final List<Song> songs;
  final String query;

  static const _radius = BorderRadius.all(Radius.circular(12));

  Widget _card(
    BuildContext context, {
    required Widget picture,
    required String name,
    required String detail,
    required VoidCallback onTap,
  }) => Material(
    color: Theme.of(context).cardColor,
    borderRadius: _radius,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox.square(dimension: 88, child: picture),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                children: [
                  Highlighted(
                    name,
                    query,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Highlighted(detail, query),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: switch (item) {
        final Song song => _SongTile(
          songs: songs,
          index: songs.indexOf(song),
          query: query,
          radius: _radius,
          color: Theme.of(context).cardColor,
          builder: (context, open) => _card(
            context,
            picture: LaunchArtwork(child: SongArtwork(song: song)),
            name: song.title,
            detail: 'Song · ${song.artist}',
            onTap: open,
          ),
        ),
        final SearchGroup group => ContainerTransform(
          color: Theme.of(context).cardColor,
          radius: 12,
          page: (_) => _pageFor(group),
          closed: (context, open) => _card(
            context,
            picture: Icon(_iconFor(group.kind), size: 48),
            name: group.name,
            detail: counted(group.count, 'song'),
            onTap: () {
              _chosen(context, query);
              open();
            },
          ),
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}
