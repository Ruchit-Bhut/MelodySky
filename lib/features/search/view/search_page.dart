import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/theme/motion.dart';
import '../../../core/widgets/expand_from_rect_route.dart';
import '../../library/cubit/library_cubit.dart';
import '../../library/cubit/library_state.dart';
import '../../playlists/cubit/playlists_cubit.dart';
import '../bloc/search_bloc.dart';
import '../bloc/search_event.dart';
import '../bloc/search_state.dart';
import '../cubit/recent_searches_cubit.dart';
import '../data/search_scope.dart';
import '../widgets/search_idle_view.dart';
import '../widgets/search_results_view.dart';
import '../widgets/search_widgets.dart';

/// Each tab has its own bar, and they are all alive at once.
String searchHeroTag(SearchScope scope) => 'search-${scope.name}';

/// The pill in flight between a bar and the page's field.
Widget searchFlight(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext from,
  BuildContext to,
) {
  final colors = Theme.of(flightContext).colorScheme;
  return Material(
    color: colors.secondaryContainer,
    shape: const StadiumBorder(),
    clipBehavior: Clip.antiAlias,
    child: Align(
      alignment: Alignment.centerLeft,
      child: LayoutBuilder(
        builder: (context, box) => Padding(
          padding: EdgeInsets.only(
            left: ((box.maxWidth - 24) / 2).clamp(0.0, 12.0),
          ),
          child: Icon(
            PhosphorIconsRegular.magnifyingGlass,
            color: colors.onSurfaceVariant,
          ),
        ),
      ),
    ),
  );
}

/// Grows the search page out of [context]'s widget.
void openSearch(BuildContext context, SearchScope scope) {
  final from = globalRectOf(context);
  if (from == null) return;
  final library = context.read<LibraryCubit>();
  if (library.state.status == LibraryStatus.idle) library.load();
  final color = Theme.of(context).colorScheme.secondaryContainer;
  Navigator.of(context).push(
    ExpandFromRectRoute<void>(
      builder: (_) => SearchPage(scope: scope),
      from: from,
      fromRadius: BorderRadius.circular(from.shortestSide / 2),
      fromColor: color,
      // Back into the bar or button it came from.
      closeRect: () => from,
      closeColor: color,
      duration: Motion.of(context).search,
    ),
  );
}

class SearchPage extends StatelessWidget {
  const SearchPage({super.key, required this.scope});

  /// Where it was opened from.
  final SearchScope scope;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) {
      final library = context.read<LibraryCubit>();
      final playlists = context.read<PlaylistsCubit>();
      return SearchBloc(
        recents: context.read<RecentSearchesCubit>(),
        songs: () => library.state.songs,
        playlists: () => playlists.state.playlists,
        scope: scope,
      );
    },
    child: _SearchView(scope: scope),
  );
}

class _SearchView extends StatefulWidget {
  const _SearchView({required this.scope});

  final SearchScope scope;

  @override
  State<_SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<_SearchView> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  ModalRoute<Object?>? _route;

  /// How far the current swipe has moved to the right.
  double _swiped = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_route != null) return;
    final route = _route = ModalRoute.of(context);
    route?.animation?.addStatusListener(_onStatus);
    // With motion off there is no status change to wait for.
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusWhenOpen());
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _focusWhenOpen();
  }

  /// The keyboard waits for the page to arrive, to keep the motion smooth.
  void _focusWhenOpen() {
    final route = _route;
    // While offstage, being measured, a route claims to have arrived.
    if (!mounted || route == null || route.offstage) return;
    if (!(route.animation?.isCompleted ?? false)) return;
    route.animation!.removeStatusListener(_onStatus);
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _route?.animation?.removeStatusListener(_onStatus);
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _search(String query) =>
      context.read<SearchBloc>().add(QueryChanged(query));

  void _useRecent(String query) {
    _text.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    _search(query);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<LibraryCubit, LibraryState>(
      // Songs that arrive while typing are searched too.
      listenWhen: (previous, current) => previous.songs != current.songs,
      listener: (_, _) => _search(_text.text),
      child: GestureDetector(
        // A swipe to the right goes back: a quick flick or a long drag.
        onHorizontalDragStart: (_) => _swiped = 0,
        onHorizontalDragUpdate: (details) => _swiped += details.delta.dx,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity > 300 || (velocity >= 0 && _swiped > 100)) {
            Navigator.of(context).maybePop();
          }
        },
        child: Scaffold(
          // The route paints it, so it can grow out of the bar.
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _field(context),
                const _ScopeChips(),
                Expanded(child: _body()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Hero(
        tag: searchHeroTag(widget.scope),
        flightShuttleBuilder: searchFlight,
        child: Material(
          color: colors.secondaryContainer,
          shape: const StadiumBorder(),
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  icon: const Icon(PhosphorIconsRegular.arrowLeft),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child: TextField(
                    controller: _text,
                    focusNode: _focus,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration.collapsed(
                      hintText: 'Search',
                      hintStyle: TextStyle(color: colors.onSurfaceVariant),
                    ),
                    onChanged: _search,
                    onSubmitted: (query) =>
                        context.read<SearchBloc>().add(ResultTapped(query)),
                  ),
                ),
                ValueListenableBuilder(
                  valueListenable: _text,
                  builder: (context, value, _) => value.text.isEmpty
                      ? const SizedBox(width: 16)
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(PhosphorIconsRegular.x),
                          onPressed: () {
                            _text.clear();
                            _search('');
                            _focus.requestFocus();
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() => BlocBuilder<SearchBloc, SearchState>(
    builder: (context, state) => CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        switch (state) {
          SearchIdle(:final recents) => SearchIdleView(
            recents: recents,
            onRecent: _useRecent,
          ),
          SearchLoading() => const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()),
          ),
          SearchFound(:final results, :final query, :final scope)
              when !results.isEmpty =>
            SearchResultsView(results: results, query: query, scope: scope),
          // Also matches of other kinds only, outside the chosen scope.
          SearchFound(:final query) ||
          SearchNoResults(:final query) => SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: .center,
                children: [
                  Text(
                    'No matches for "$query"',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Check the spelling or try a folder name',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        },
        SliverPadding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom + 16,
          ),
        ),
      ],
    ),
  );
}

class _ScopeChips extends StatelessWidget {
  const _ScopeChips();

  @override
  Widget build(BuildContext context) =>
      BlocSelector<SearchBloc, SearchState, SearchScope>(
        selector: (state) => state.scope,
        builder: (context, selected) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            spacing: 8,
            children: [
              for (final scope in SearchScope.values)
                SearchChip(
                  label: scope.label,
                  selected: scope == selected,
                  onTap: () =>
                      context.read<SearchBloc>().add(ScopeChanged(scope)),
                ),
            ],
          ),
        ),
      );
}
