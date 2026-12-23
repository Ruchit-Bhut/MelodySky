import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_gradients.dart';
import '../../../core/theme/time_phase.dart';
import '../../../core/theme/motion.dart';
import '../../../core/widgets/fade_through_stack.dart';
import '../../../core/widgets/floating_nav_bar.dart';
import '../../../core/widgets/gradient_background.dart';
import '../../../core/widgets/now_playing_button.dart';
import '../../folders/view/folders_page.dart';
import '../../home/view/home_screen.dart';
import '../../insights/view/insights_page.dart';
import '../../home_widget/cubit/home_widget_cubit.dart';
import '../../player/bloc/player_bloc.dart';
import '../../player/bloc/player_state.dart';
import '../../player/widgets/player_launch.dart';
import '../../playlists/view/library_page.dart';
import '../../christmas/widgets/bar_trim.dart';
import '../../christmas/widgets/snow_fall.dart';
import '../../festival/cubit/festival_cubit.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../settings/cubit/settings_state.dart';
import '../../settings/view/settings_page.dart';
import '../../time_of_day/cubit/time_of_day_cubit.dart';
import '../cubit/nav_cubit.dart';
import '../cubit/nav_state.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<PlayerBloc, PlayerState>(
      listenWhen: (previous, current) =>
          previous.errorMessage != current.errorMessage &&
          current.errorMessage != null,
      listener: (context, state) =>
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.errorMessage!))),
      child: const _ShellView(),
    );
  }
}

class _ShellView extends StatelessWidget {
  const _ShellView();

  /// Grows the player out of the round button itself.
  void _openPlayer(BuildContext context) {
    final button = nowPlayingKey.currentContext;
    if (button == null) return;
    final songId = context.read<PlayerBloc>().state.currentSong?.id;
    openPlayerFrom(
      button,
      songId: songId,
      radius: BorderRadius.circular(32),
      color: Theme.of(context).cardColor,
    );
  }

  @override
  Widget build(BuildContext context) {
    final widgets = context.read<HomeWidgetCubit?>();
    final shell = _shell(context);
    if (widgets == null) return shell;
    // A tap on a home screen widget asks for the full player.
    return BlocListener<HomeWidgetCubit, int>(
      bloc: widgets,
      listener: (context, _) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        if (context.read<PlayerBloc>().state.currentSong != null) {
          _openPlayer(context);
        }
      },
      child: shell,
    );
  }

  Widget _shell(BuildContext context) {
    // One back handler for all tabs, so a folder and its tab never disagree.
    return BlocSelector<NavCubit, NavState, bool>(
      selector: (state) => state.currentIndex == 0 && state.openFolder == null,
      builder: (context, atRoot) => PopScope(
        canPop: atRoot,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) context.read<NavCubit>().back();
        },
        child: _scaffold(context),
      ),
    );
  }

  Widget _scaffold(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const _Backdrop(),
          // A flick to either side changes tab. A list that scrolls sideways
          // keeps its own drags.
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: (details) {
              final speed = details.primaryVelocity ?? 0;
              if (speed.abs() > 300) {
                context.read<NavCubit>().step(speed < 0 ? 1 : -1);
              }
            },
            child: NotificationListener<UserScrollNotification>(
              onNotification: (notification) {
                if (notification.metrics.axis == Axis.vertical) {
                  context.read<NavCubit>().onScrollDirection(
                    notification.direction,
                  );
                }
                return false;
              },
              child: BlocSelector<NavCubit, NavState, int>(
                selector: (state) => state.currentIndex,
                builder: (_, index) => FadeThroughStack(
                  index: index,
                  children: const [
                    HomeScreen(index: 0),
                    FoldersPage(index: 1),
                    LibraryPage(index: 2),
                    InsightsPage(index: 3),
                    SettingsPage(index: 4),
                  ],
                ),
              ),
            ),
          ),
          const SnowFall(),
        ],
      ),
      bottomNavigationBar: BlocBuilder<NavCubit, NavState>(
        buildWhen: (previous, current) =>
            previous.currentIndex != current.currentIndex ||
            previous.isBarVisible != current.isBarVisible,
        builder: (context, state) {
          final duration = Motion.of(context).normal;
          final visible = state.isBarVisible;
          return IgnorePointer(
            ignoring: !visible,
            child: ExcludeSemantics(
              excluding: !visible,
              child: AnimatedSlide(
                duration: duration,
                curve: Motion.standard,
                offset: visible ? Offset.zero : const Offset(0, 1),
                child: AnimatedOpacity(
                  duration: duration,
                  curve: Motion.standard,
                  opacity: visible ? 1 : 0,
                  child:
                      BlocSelector<SettingsCubit, SettingsState, (bool, bool)>(
                        selector: (settings) =>
                            (settings.reduceEffects, settings.amoledBlack),
                        builder: (_, settings) => FloatingNavBar(
                          currentIndex: state.currentIndex,
                          onTap: context.read<NavCubit>().selectTab,
                          blur: !settings.$1,
                          amoled: settings.$2,
                          dress: (pill) => ChristmasTrim(child: pill),
                          nowPlaying: NowPlayingButton(
                            key: nowPlayingKey,
                            onOpen: () => _openPlayer(context),
                          ),
                        ),
                      ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The light behind the tabs, changing with the tab.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (glow, amoled) = context.select(
      (SettingsCubit c) => (c.state.backgroundGlow, c.state.amoledBlack),
    );
    final index = context.select((NavCubit c) => c.state.currentIndex);
    final follow = context.select((SettingsCubit c) => c.state.followTimeOfDay);
    final time = context.watch<TimeOfDayCubit>().state;
    final festival = context.select((FestivalCubit c) => c.state.festival?.id);
    final lights = glow
        ? AppGradients.of(
            GlowScreen.values[index],
            brightness: theme.brightness,
            amoled: amoled,
            phase: follow ? time.phase : TimePhase.dusk,
          )
        : Glow.none;
    return GradientBackground(
      base: theme.scaffoldBackgroundColor,
      // A new phase fades over a minute; a change of tab keeps its short fade.
      duration: time.crossfade && follow
          ? TimeOfDayCubit.fade
          : const Duration(milliseconds: 400),
      glow: switch (festival) {
        'diwali' => AppGradients.golden(lights),
        'christmas' => AppGradients.christmas(lights),
        _ => lights,
      },
    );
  }
}
