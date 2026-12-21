import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/repositories/music_repository.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/collage_cover.dart';
import '../../../core/widgets/floating_nav_bar.dart';
import '../../../core/widgets/generated_cover.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../../core/widgets/song_artwork.dart';
import '../../../core/widgets/tab_app_bar.dart';
import '../../history/data/play_history.dart';
import '../../home/models/home_summary.dart' show listeningTime;
import '../../library/cubit/library_cubit.dart';
import '../../library/view/song_list_page.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_event.dart';
import '../../player/bloc/player_state.dart';
import '../../search/widgets/search_widgets.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../shell/cubit/nav_cubit.dart';
import '../../shell/cubit/nav_state.dart';
import '../../shell/widgets/tab_scroll_controller.dart';
import '../../stats/cubit/listening_stats.dart';
import '../../tags/view/fix_names_page.dart';
import '../../wrapped/view/wrapped_page.dart';
import '../cubit/insights_cubit.dart';
import '../cubit/insights_state.dart';

/// The Insights tab: everything about what was listened to.
class InsightsPage extends StatelessWidget {
  const InsightsPage({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => InsightsCubit(
      context.read<PlayHistory>(),
      context.read<LibraryCubit>(),
      context.read<MusicRepository>().artwork,
    ),
    // Each visit reads what was played since the last one.
    child: BlocListener<NavCubit, NavState>(
      listenWhen: (previous, current) =>
          previous.currentIndex != index && current.currentIndex == index,
      listener: (context, _) => context.read<InsightsCubit>()
        ..refresh()
        ..checkArtwork(),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: TabScrollController(
          index: index,
          builder: (context, controller) =>
              BlocBuilder<InsightsCubit, InsightsState>(
                builder: (context, state) => CustomScrollView(
                  controller: controller,
                  slivers: [
                    TabAppBar(
                      title: 'Insights',
                      subtitle: 'Your listening',
                      icon: PhosphorIconsRegular.chartLineUp,
                      bottom: _Periods(state.period),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        16,
                        12,
                        16,
                        kFloatingNavBarSpace,
                      ),
                      sliver: SliverToBoxAdapter(child: _Body(state)),
                    ),
                  ],
                ),
              ),
        ),
      ),
    ),
  );
}

class _Periods extends StatelessWidget implements PreferredSizeWidget {
  const _Periods(this.selected);

  final InsightsPeriod selected;

  @override
  Size get preferredSize => const Size.fromHeight(52);

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
    size: preferredSize,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        spacing: 8,
        children: [
          for (final period in InsightsPeriod.values)
            SearchChip(
              onGlow: true,
              label: period.label,
              selected: period == selected,
              onTap: () => context.read<InsightsCubit>().select(period),
            ),
        ],
      ),
    ),
  );
}

class _Body extends StatelessWidget {
  const _Body(this.state);

  final InsightsState state;

  @override
  Widget build(BuildContext context) {
    final stats = state.stats;
    final songs = context.read<LibraryCubit>().state.songs;
    final byId = {for (final song in songs) song.id: song};
    final peak = stats.peakHour;
    final cards = <Widget>[
      for (final period in state.wrapped)
        _Card(
          onTap: () => Navigator.of(context).push(WrappedPage.route(period)),
          child: Row(
            children: [
              const Icon(PhosphorIconsFill.playCircle),
              const SizedBox(width: 12),
              Expanded(child: Text('Your ${period.title} Wrapped')),
              IconButton(
                tooltip: 'Dismiss',
                icon: const Icon(PhosphorIconsRegular.x),
                onPressed: () =>
                    context.read<InsightsCubit>().dismissWrapped(period),
              ),
            ],
          ),
        ),
      if (!state.hasHistory)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Text(
            'Play some music and your insights will show up here.',
            textAlign: TextAlign.center,
          ),
        )
      else ...[
        _Pair(
          _Figure(listeningTime(stats.time), 'listened'),
          _Figure(
            '${stats.plays}',
            stats.plays == 1 ? 'song played' : 'songs played',
            detail: '${stats.uniqueSongs} different',
          ),
        ),
        _Pair(
          _Figure(counted(stats.currentStreak, 'day'), 'current streak'),
          _Figure(counted(stats.longestStreak, 'day'), 'longest streak'),
        ),
        if (stats.songs.isNotEmpty)
          _Ranking(
            'Top songs',
            stats.songs.take(5).toList(),
            picture: (tally) => SongArtwork(song: byId[tally.key], radius: 8),
            onTap: (tally) {
              final top = [
                for (final row in stats.songs.take(5)) ?byId[row.key],
              ];
              final index = top.indexWhere((s) => s.id == tally.key);
              if (index >= 0) {
                context.read<PlayerBloc>().add(SongsPlayRequested(top, index));
              }
            },
          ),
        if (stats.artists.isNotEmpty)
          _Ranking(
            'Top artists',
            stats.artists,
            picture: (tally) => ClipOval(child: GeneratedCover(tally.name)),
            onTap: (tally) => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SongListPage(
                  title: tally.name,
                  select: (songs) => [
                    for (final song in songs)
                      if (song.artist == tally.key) song,
                  ],
                ),
              ),
            ),
          ),
        if (stats.folders.isNotEmpty)
          _Ranking(
            'Top folders',
            stats.folders,
            picture: (tally) => CollageCover(
              songs: [
                for (final song in songs)
                  if (song.folder == tally.key) song,
              ],
              name: tally.name,
              radius: 8,
            ),
            onTap: (tally) => context.read<NavCubit>().openFolder(tally.key),
          ),
        if (peak != null)
          _Card(
            title: 'Listening by hour',
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: 12,
              children: [
                Text('You listen most at ${_hour(peak)}'),
                _HourChart(byHour: stats.byHour, peak: peak),
              ],
            ),
          ),
        // A hidden or deleted song needs no suggestion.
        if (stats.skipped.any((tally) => byId.containsKey(tally.key)))
          _Ranking(
            'Most skipped',
            [
              for (final tally in stats.skipped)
                if (byId.containsKey(tally.key)) tally,
            ],
            unit: 'skip',
            action: (tally) => _SkipAction(byId[tally.key]!),
          ),
      ],
      if (songs.isNotEmpty) _Health(state.health),
    ];
    return StaggerScope(
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 12,
        children: [
          for (final (i, card) in cards.indexed)
            StaggerIn(index: i, child: card),
        ],
      ),
    );
  }
}

/// A flat bento card.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.title, this.onTap});

  final Widget child;
  final String? title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardColor,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              if (title case final title?) ...[
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Two cards side by side, equally tall.
class _Pair extends StatelessWidget {
  const _Pair(this.left, this.right);

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: .stretch,
      spacing: 12,
      children: [
        Expanded(child: _Card(child: left)),
        Expanded(child: _Card(child: right)),
      ],
    ),
  );
}

class _Figure extends StatelessWidget {
  const _Figure(this.value, this.label, {this.detail});

  final String value;
  final String label;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final quiet = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: .start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 26,
            fontVariations: [FontVariation('wght', 700)],
          ),
        ),
        Text(label, style: quiet),
        if (detail != null) Text(detail!, style: quiet.copyWith(fontSize: 12)),
      ],
    );
  }
}

class _Ranking extends StatelessWidget {
  const _Ranking(
    this.title,
    this.rows, {
    this.picture,
    this.unit = 'play',
    this.onTap,
    this.action,
  });

  final ValueChanged<Tally>? onTap;
  final Widget Function(Tally tally)? action;

  final String title;
  final List<Tally> rows;
  final Widget Function(Tally tally)? picture;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final quiet = TextStyle(
      fontSize: 12,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return _Card(
      title: title,
      // Its own Material, so row ripples draw on the card.
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          spacing: 2,
          children: [
            for (final (i, row) in rows.indexed)
              InkWell(
                onTap: onTap == null ? null : () => onTap!(row),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(width: 22, child: Text('${i + 1}')),
                      if (picture != null) ...[
                        SizedBox.square(dimension: 40, child: picture!(row)),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: .start,
                          children: [
                            Text(
                              row.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (row.detail.isNotEmpty)
                              Text(
                                row.detail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: quiet,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(counted(row.count, unit), style: quiet),
                      if (action != null) action!(row),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _hour(int hour) =>
    '${hour % 12 == 0 ? 12 : hour % 12} ${hour < 12 ? 'am' : 'pm'}';

/// Takes a skipped song out of what is coming up, or out of the library.
class _SkipAction extends StatelessWidget {
  const _SkipAction(this.song);

  final Song song;

  @override
  Widget build(BuildContext context) =>
      BlocSelector<PlayerBloc, PlayerState, int>(
        selector: (state) => state.upNext.indexWhere((s) => s.id == song.id),
        builder: (context, queued) => TextButton(
          onPressed: () {
            if (queued >= 0) {
              context.read<PlayerBloc>().add(QueueItemRemoved(queued));
              return;
            }
            final settings = context.read<SettingsCubit>()..hideSong(song.id);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Hidden "${song.title}"'),
                persist: false,
                action: SnackBarAction(
                  label: 'Undo',
                  onPressed: () => settings.showSong(song.id),
                ),
              ),
            );
          },
          child: Text(queued >= 0 ? 'Remove from queue' : 'Hide'),
        ),
      );
}

class _HourChart extends StatelessWidget {
  const _HourChart({required this.byHour, required this.peak});

  final List<int> byHour;
  final int peak;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final most = byHour[peak];
    final small = TextStyle(fontSize: 11, color: colors.onSurfaceVariant);
    return Semantics(
      label: 'Most plays start around $peak:00, $most of them',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: 96,
            child: Row(
              crossAxisAlignment: .end,
              spacing: 2,
              children: [
                for (final (hour, count) in byHour.indexed)
                  Expanded(
                    child: Container(
                      // An empty hour keeps a hairline, so the axis reads.
                      height: count == 0 ? 2 : 2 + 94 * count / most,
                      color: hour == peak
                          ? colors.primary
                          : colors.surfaceContainerHigh,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          // A quarter each, so every label starts under its own hour.
          Row(
            children: [
              for (final label in ['12 am', '6 am', '12 pm', '6 pm'])
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: small,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Health extends StatelessWidget {
  const _Health(this.health);

  final LibraryHealth health;

  /// [fix] opens the Fix names review instead of a plain list.
  Widget _row(
    BuildContext context,
    String label,
    List<String> ids, {
    bool fix = false,
  }) {
    List<Song> select(List<Song> songs) {
      final byId = {for (final song in songs) song.id: song};
      return [for (final id in ids) ?byId[id]];
    }

    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label),
      trailing: Text('${ids.length}'),
      onTap: ids.isEmpty
          ? null
          : () => Navigator.of(context).push(
              fix
                  ? FixNamesPage.route(context, title: label, select: select)
                  : MaterialPageRoute<void>(
                      builder: (_) =>
                          SongListPage(title: label, select: select),
                    ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) => _Card(
    title: 'Library health',
    // Its own Material, so row ripples draw on the card.
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          _row(
            context,
            health.unchecked == 0
                ? 'Without album art'
                : 'Without album art (checking ${health.unchecked} more)',
            health.noArt,
          ),
          _row(context, 'Unknown artist', health.unknownArtist, fix: true),
          _row(context, 'Messy file names', health.messyNames, fix: true),
          _row(context, 'Possible duplicates', health.duplicates),
        ],
      ),
    ),
  );
}
