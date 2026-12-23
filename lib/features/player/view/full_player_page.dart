import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/theme/motion.dart';
import '../../../core/widgets/expand_from_rect_route.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../christmas/widgets/snow_fall.dart';
import '../../equalizer/widgets/sound_chip.dart';
import '../../lyrics/view/lyrics_view.dart';
import '../../shell/cubit/nav_cubit.dart';
import '../../sleep_timer/widgets/sleep_timer_button.dart';
import '../../spatial_sound/widgets/spatial_chip.dart';
import '../bloc/player_bloc.dart';
import '../bloc/player_state.dart';
import '../cubit/artwork_color_cubit.dart';
import '../cubit/lyrics_mode_cubit.dart';
import '../cubit/seek_drag_cubit.dart';
import '../cubit/turntable_cubit.dart';
import '../widgets/player_controls.dart';
import '../widgets/player_options_sheet.dart';
import '../widgets/player_backdrop.dart';
import '../widgets/player_stage.dart';
import '../widgets/player_title_row.dart';
import '../widgets/seek_bar.dart';
import '../widgets/turntable/turntable.dart';
import '../../practice/widgets/practice_panel.dart';
import '../widgets/player_top_bar.dart';
import '../widgets/up_next_list.dart';
import '../../vinyl_crackle/widgets/vinyl_crackle_controls.dart';
import 'queue_page.dart';

class FullPlayerPage extends StatefulWidget {
  const FullPlayerPage({super.key});

  @override
  State<FullPlayerPage> createState() => _FullPlayerPageState();
}

class _FullPlayerPageState extends State<FullPlayerPage>
    with SingleTickerProviderStateMixin {
  /// How much of the "Next songs" section shows under the player.
  static const _peek = 90.0;

  /// Below this the player scrolls instead of squeezing.
  static const _minPlayerHeight = 540.0;
  static const _closeVelocity = 700.0;

  final _scroll = ScrollController();
  late final _spring = AnimationController(vsync: this)
    ..addListener(_springBack);
  ValueNotifier<double> _pull = ValueNotifier(0);
  double _releasedAt = 0;
  bool _closing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is ExpandFromRectRoute) _pull = route.pull;
  }

  @override
  void dispose() {
    _spring.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _springBack() => _pull.value =
      _releasedAt * (1 - Motion.standard.transform(_spring.value));

  /// Back up to the disc, to show the song picked from the list below.
  void _showDisc() {
    final duration = Motion.of(context).emphasized;
    if (duration == Duration.zero) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(0, duration: duration, curve: Motion.emphasizedCurve);
    }
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  // Pulling past the top of the page drags the whole player with the finger.
  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is OverscrollNotification &&
        notification.dragDetails != null) {
      _spring.stop();
      _pull.value = max(0, _pull.value - notification.overscroll);
    }
    if (notification is ScrollEndNotification && _pull.value > 0) {
      final velocity = notification.dragDetails?.primaryVelocity ?? 0;
      final far = _pull.value > MediaQuery.sizeOf(context).height * 0.25;
      if (far || velocity > _closeVelocity) {
        _close();
      } else {
        _releasedAt = _pull.value;
        final duration = Motion.of(context).normal;
        if (duration == Duration.zero) {
          _pull.value = 0;
        } else {
          _spring
            ..duration = duration
            ..forward(from: 0);
        }
      }
    }
    return false;
  }

  void _openFolder(String folder) {
    final navCubit = context.read<NavCubit>();
    Navigator.of(context).popUntil((route) => route.isFirst);
    navCubit.openFolder(folder);
  }

  Future<void> _openQueue() async {
    final picked = await Navigator.of(context)
        .push(MaterialPageRoute<bool>(builder: (_) => const QueuePage()));
    if (mounted && picked == true) _showDisc();
  }

  /// The record above the controls, or beside them on a wide screen.
  Widget _player(BuildContext context, {required bool sideways}) {
    final top = RouteReveal(
      order: 0,
      child: PlayerTopBar(
        onClose: _close,
        onMore: () => showPlayerOptions(context, onOpenFolder: _openFolder),
      ),
    );
    const controls = RouteReveal(order: 2, child: PlayerControls());
    const chips = RouteReveal(order: 3, child: _Chips());
    if (!sideways) {
      // Not stretched across a tablet.
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            children: [
              top,
              Expanded(child: PlayerStage(onOpenFolder: _openFolder)),
              const PracticePanel(),
              controls,
              chips,
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        top,
        Expanded(
          child: Row(
            children: [
              const Expanded(child: Turntable(mini: kAlwaysDismissedAnimation)),
              Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: BlocBuilder<LyricsModeCubit, bool>(
                        builder: (context, lyrics) => lyrics
                            ? const LyricsView()
                            : Center(
                                // Scrolls if large text outgrows the room.
                                child: SingleChildScrollView(
                                  child: PlayerTitleRow(
                                    onOpenFolder: _openFolder,
                                  ),
                                ),
                              ),
                      ),
                    ),
                    const RouteReveal(order: 2, child: SeekBar()),
                    const PracticePanel(),
                    controls,
                    chips,
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => SeekDragCubit()),
        BlocProvider(create: (_) => LyricsModeCubit()),
        BlocProvider(
          create: (context) => ArtworkColorCubit(context.read<PlayerBloc>()),
        ),
        BlocProvider(
          create: (context) {
            final player = context.read<PlayerBloc>();
            return TurntableCubit(player.state, player.stream);
          },
        ),
      ],
      // Back leaves the lyrics before it leaves the player.
      child: BlocBuilder<LyricsModeCubit, bool>(
        builder: (context, lyrics) => PopScope(
          canPop: !lyrics,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) context.read<LyricsModeCubit>().hide();
          },
          child: _page(this.context),
        ),
      ),
    );
  }

  Widget _page(BuildContext context) {
    return Scaffold(
      // The route paints the background, so it can grow out of a tile.
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(
            child: RouteReveal(order: 0, child: PlayerBackdrop()),
          ),
          const Positioned.fill(child: SnowFall()),
          SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) => NotificationListener(
                onNotification: _onScroll,
                child: ScrollConfiguration(
                  // The whole page moves instead of stretching.
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(overscroll: false),
                  child: CustomScrollView(
                    controller: _scroll,
                    physics: AlwaysScrollableScrollPhysics(
                      parent: _PullPhysics(_pull),
                    ),
                    slivers: [
                      SliverToBoxAdapter(
                        child: SizedBox(
                          // Sideways it is exactly one screen; upright it
                          // leaves the next heading in view.
                          height: constraints.maxWidth > constraints.maxHeight
                              ? constraints.maxHeight
                              : max(
                                  // Short screens give the record more room.
                                  constraints.maxHeight -
                                      (constraints.maxHeight < 700
                                          ? 64
                                          : _peek),
                                  _minPlayerHeight,
                                ),
                          child: _player(
                            context,
                            sideways:
                                constraints.maxWidth > constraints.maxHeight,
                          ),
                        ),
                      ),
                      UpNextList(
                        limit: 20,
                        onPlayed: _showDisc,
                        onShowAll: _openQueue,
                      ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 24 + MediaQuery.paddingOf(context).bottom,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sleep timer, lyrics and sound effects.
class _Chips extends StatelessWidget {
  const _Chips();

  @override
  Widget build(BuildContext context) => const FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        SleepTimerButton(),
        _LyricsButton(),
        SpatialChip(),
        EqChip(),
        VinylChip(),
      ],
    ),
  );
}

class _LyricsButton extends StatelessWidget {
  const _LyricsButton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final open = context.watch<LyricsModeCubit>().state;
    return BlocSelector<PlayerBloc, PlayerState, bool>(
      selector: (state) => state.currentSong != null,
      builder: (context, hasSong) => Semantics(
        selected: open,
        child: TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: open ? colors.primary : colors.onSurface,
          ),
          icon: const Icon(PhosphorIconsRegular.microphoneStage),
          label: const Text('Lyrics'),
          onPressed: hasSong ? context.read<LyricsModeCubit>().toggle : null,
        ),
      ),
    );
  }
}

/// While the player is pulled down, every drag moves the player, not the list.
class _PullPhysics extends ClampingScrollPhysics {
  const _PullPhysics(this.pull, {super.parent});

  final ValueNotifier<double> pull;

  @override
  _PullPhysics applyTo(ScrollPhysics? ancestor) =>
      _PullPhysics(pull, parent: buildParent(ancestor));

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) =>
      pull.value > 0
      ? value - position.pixels
      : super.applyBoundaryConditions(position, value);
}
