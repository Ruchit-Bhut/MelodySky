import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/models/song.dart';
import '../../../core/theme/motion.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/collage_cover.dart';
import '../../../core/widgets/collapsing_search_app_bar.dart';
import '../../../core/widgets/floating_nav_bar.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../../core/widgets/song_artwork.dart';
import '../../history/cubit/history_cubit.dart';
import '../../history/data/play_history.dart';
import '../../library/cubit/library_cubit.dart';
import '../../library/cubit/library_state.dart';
import '../../library/view/song_list_page.dart';
import '../../library/widgets/song_list.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_event.dart';
import '../../player/widgets/player_launch.dart';
import '../../player/widgets/player_options_sheet.dart';
import '../../search/data/search_scope.dart';
import '../../shell/cubit/nav_cubit.dart';
import '../../shell/widgets/tab_scroll_controller.dart';
import '../../festival/cubit/festival_cubit.dart';
import '../../memories/cubit/memories_cubit.dart';
import '../../on_this_day/cubit/on_this_day_cubit.dart';
import '../../on_this_day/widgets/on_this_day_section.dart';
import '../../festival/widgets/festival_banner.dart';
import '../../wrapped/widgets/wrapped_banner.dart';
import '../cubit/home_cubit.dart';
import '../cubit/home_state.dart';
import '../widgets/card_carousel.dart';
import '../widgets/continue_card.dart';
import '../widgets/home_skeleton.dart';
import '../widgets/mix_grid.dart';
import '../widgets/quick_chips.dart';
import '../widgets/section_header.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.index});

  final int index;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    final library = context.read<LibraryCubit>();
    if (library.state.status == LibraryStatus.idle) library.load();
  }

  static String _greeting(DateTime now) => switch (now.hour) {
    < 12 => 'Good morning',
    < 17 => 'Good afternoon',
    _ => 'Good evening',
  };

  @override
  Widget build(BuildContext context) {
    final mark = context.select((FestivalCubit c) => c.state.festival?.mark);
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => HomeCubit(
            context.read<LibraryCubit>(),
            context.read<HistoryCubit>(),
            context.read<PlayHistory>(),
          ),
        ),
        BlocProvider(
          create: (context) => OnThisDayCubit(
            context.read<PlayHistory>(),
            context.read<LibraryCubit>(),
            context.read<MemoriesCubit>(),
          ),
        ),
      ],
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: TabScrollController(
          index: widget.index,
          snap: CollapsingSearchAppBar.collapseRange(context, greeting: true),
          builder: (context, controller) => CustomScrollView(
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              BlocSelector<LibraryCubit, LibraryState, int>(
                selector: (state) => state.songs.length,
                builder: (context, count) => CountUp(
                  value: count,
                  builder: (context, shown) => CollapsingSearchAppBar(
                    greeting:
                        '${_greeting(DateTime.now())}${mark == null ? '' : ' $mark'}',
                    title: 'MelodySky',
                    hint: 'Search songs, artists, folders',
                    scope: SearchScope.all,
                    subtitle: count == 0
                        ? 'Your music'
                        : '${counted(shown, 'song')} ready to play',
                  ),
                ),
              ),
              const SliverPadding(
                padding: EdgeInsets.only(bottom: kFloatingNavBarSpace),
                sliver: SliverToBoxAdapter(child: _Body()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body();

  @override
  Widget build(BuildContext context) => BlocBuilder<LibraryCubit, LibraryState>(
    builder: (context, library) => BlocBuilder<HomeCubit, HomeState>(
      builder: (context, home) {
        final Widget content = switch (home) {
          HomeLoaded() when library.songs.isNotEmpty => _Sections(
            key: const ValueKey('songs'),
            home: home,
          ),
          _ => switch (library.status) {
            LibraryStatus.failed => _Message(library.errorMessage!),
            LibraryStatus.loaded when library.songs.isEmpty => const _Message(
              'No songs found on this phone.',
            ),
            _ => const HomeSkeleton(key: ValueKey('loading')),
          },
        };
        // The skeleton fades into what it stood for.
        return AnimatedSwitcher(
          duration: Motion.of(context).normal,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, ?current],
          ),
          child: content,
        );
      },
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 120, 32, 32),
    child: Column(
      // The scroll view gives no width to centre in.
      crossAxisAlignment: .stretch,
      children: [
        Text(text, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        Center(
          child: FilledButton.tonal(
            onPressed: context.read<LibraryCubit>().load,
            child: const Text('Scan for music'),
          ),
        ),
      ],
    ),
  );
}

/// Every section that has something in it.
class _Sections extends StatelessWidget {
  const _Sections({super.key, required this.home});

  final HomeLoaded home;

  static const _played = 15;
  static const _added = 5;

  void _openList(BuildContext context, String title, List<Song> songs) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SongListPage(title: title, select: (_) => songs),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final summary = home.summary;
    final nav = context.read<NavCubit>();
    final songs = context.read<LibraryCubit>().state.songs;
    final festivalMix = context
        .select((FestivalCubit c) => c.state.festival)
        ?.mix(songs);
    final recent = summary.recentlyPlayed;
    final added = summary.recentlyAdded;
    final sections = <Widget>[
      if (summary.lastSong != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ContinueCard(summary: summary),
        ),
      QuickChips(summary: summary),
      if (recent.isNotEmpty)
        _Titled(
          SectionHeader(
            'Recently played',
            onSeeAll: () => _openList(context, 'Recently played', recent),
          ),
          CardCarousel(
            count: recent.length.clamp(0, _played),
            itemBuilder: (context, i) => _SongCard(songs: recent, index: i),
          ),
        ),
      if (festivalMix != null)
        _Titled(
          SectionHeader(festivalMix.name),
          MixGrid(
            mixes: [
              (
                mix: festivalMix,
                songs: [
                  for (final song in songs)
                    if (festivalMix.songIds.contains(song.id)) song,
                ],
              ),
            ],
          ),
        ),
      if (home.mixes.isNotEmpty)
        _Titled(
          const SectionHeader('Made for you'),
          MixGrid(mixes: home.mixes),
        ),
      if (added.isNotEmpty)
        _Titled(
          SectionHeader(
            'Recently added',
            onSeeAll: () => _openList(context, 'Recently added', added),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            // A card of its own, so the list reads apart from the page.
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainer,
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.circular(24),
              child: Column(
                children: [
                  for (var i = 0; i < added.length && i < _added; i++)
                    SongRow(
                      key: ValueKey(added[i].id),
                      songs: added,
                      index: i,
                      trailing: Row(
                        mainAxisSize: .min,
                        children: [
                          Text(formatTime(added[i].duration)),
                          IconButton(
                            tooltip: 'More for ${added[i].title}',
                            icon: const Icon(
                              PhosphorIconsRegular.dotsThreeVertical,
                            ),
                            onPressed: () => showPlayerOptions(
                              context,
                              of: added[i],
                              onOpenFolder: nav.openFolder,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      if (summary.folders.isNotEmpty)
        _Titled(
          SectionHeader(
            'Your folders',
            onSeeAll: () => nav.selectTab(NavCubit.foldersTab),
          ),
          CardCarousel(
            count: summary.folders.length,
            itemBuilder: (context, i) {
              final folder = summary.folders[i];
              final name = folderName(folder.path);
              return CoverCard(
                picture: CollageCover(songs: folder.songs, name: name),
                title: name,
                detail: counted(folder.songs.length, 'song'),
                onTap: () => nav.openFolder(folder.path),
              );
            },
          ),
        ),
    ];
    return StaggerScope(
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          const FestivalBanner(),
          const WrappedBanner(),
          const OnThisDaySection(),
          for (final (i, section) in sections.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 8 : 20),
              child: StaggerIn(index: i, child: section),
            ),
        ],
      ),
    );
  }
}

class _Titled extends StatelessWidget {
  const _Titled(this.header, this.child);

  final Widget header;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: .stretch, children: [header, child]);
}

/// A recently played song; the player grows out of its cover.
class _SongCard extends StatelessWidget {
  const _SongCard({required this.songs, required this.index});

  final List<Song> songs;
  final int index;

  @override
  Widget build(BuildContext context) {
    final song = songs[index];
    return PlayerLaunchTile(
      song: song,
      onTap: () =>
          context.read<PlayerBloc>().add(SongsPlayRequested(songs, index)),
      radius: BorderRadius.circular(12),
      press: false,
      builder: (context, open) => CoverCard(
        picture: LaunchArtwork(
          radius: 12,
          child: SongArtwork(song: song, radius: 12),
        ),
        title: song.title,
        detail: song.artist,
        onTap: open,
      ),
    );
  }
}
