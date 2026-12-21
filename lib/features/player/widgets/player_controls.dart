import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
// Flutter has a RepeatMode of its own.
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../../core/models/play_queue.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/motion.dart';
import '../../../core/widgets/round_press_button.dart';
import '../bloc/player_bloc.dart';
import '../bloc/player_event.dart';
import '../bloc/player_state.dart';

/// Shuffle, previous, play/pause, next, repeat.
class PlayerControls extends StatelessWidget {
  const PlayerControls({super.key});

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<PlayerBloc>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisAlignment: .spaceEvenly,
        children: [
          BlocSelector<PlayerBloc, PlayerState, bool>(
            selector: (state) => state.shuffleEnabled,
            builder: (context, enabled) => _ModeButton(
              icon: PhosphorIconsRegular.shuffle,
              active: enabled,
              label: enabled ? 'Shuffle on' : 'Shuffle off',
              onPressed: () => bloc.add(const ShuffleToggled()),
            ),
          ),
          IconButton(
            tooltip: 'Previous song',
            iconSize: 32,
            icon: const Icon(PhosphorIconsFill.skipBack),
            color: Theme.of(context).colorScheme.onSurface,
            onPressed: () => bloc.add(const PreviousRequested()),
          ),
          const _PlayPauseButton(),
          IconButton(
            tooltip: 'Next song',
            iconSize: 32,
            icon: const Icon(PhosphorIconsFill.skipForward),
            color: Theme.of(context).colorScheme.onSurface,
            onPressed: () => bloc.add(const NextRequested()),
          ),
          BlocSelector<PlayerBloc, PlayerState, RepeatMode>(
            selector: (state) => state.repeatMode,
            builder: (context, mode) => _ModeButton(
              icon: mode == RepeatMode.one
                  ? PhosphorIconsRegular.repeatOnce
                  : PhosphorIconsRegular.repeat,
              active: mode != RepeatMode.off,
              label: switch (mode) {
                RepeatMode.off => 'Repeat off',
                RepeatMode.all => 'Repeat all',
                RepeatMode.one => 'Repeat one',
              },
              onPressed: () => bloc.add(const RepeatModeCycled()),
            ),
          ),
        ],
      ),
    );
  }
}

/// Orange with a dot underneath while active.
class _ModeButton extends StatefulWidget {
  const _ModeButton({
    required this.icon,
    required this.active,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final bool active;
  final String label;
  final VoidCallback onPressed;

  @override
  State<_ModeButton> createState() => _ModeButtonState();
}

class _ModeButtonState extends State<_ModeButton>
    with SingleTickerProviderStateMixin {
  // At rest at 1, so the icon always lands upright.
  late final _turn = AnimationController(vsync: this, value: 1);

  @override
  void didUpdateWidget(_ModeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.label == widget.label) return;
    _turn.duration = Motion.of(context).normal;
    _turn.forward(from: 0);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = widget.active ? colors.primary : colors.onSurfaceVariant;
    return IconButton(
      tooltip: widget.label,
      onPressed: () {
        HapticFeedback.selectionClick();
        widget.onPressed();
      },
      icon: Column(
        mainAxisSize: .min,
        children: [
          RotationTransition(
            // Half a turn, ending upright.
            turns: _turn.drive(
              Tween(
                begin: -0.5,
                end: 0.0,
              ).chain(CurveTween(curve: Motion.standard)),
            ),
            child: Icon(widget.icon, size: 24, color: color),
          ),
          const SizedBox(height: 2),
          AnimatedScale(
            scale: widget.active ? 1 : 0,
            duration: Motion.of(context).fast,
            curve: Motion.standard,
            child: Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayPauseButton extends StatefulWidget {
  const _PlayPauseButton();

  @override
  State<_PlayPauseButton> createState() => _PlayPauseButtonState();
}

class _PlayPauseButtonState extends State<_PlayPauseButton>
    with SingleTickerProviderStateMixin {
  /// 0 shows play, 1 shows pause.
  late final _icon = AnimationController(
    vsync: this,
    duration: MotionTimes.full.fast,
    value: context.read<PlayerBloc>().state.isPlaying ? 1 : 0,
  );

  @override
  void dispose() {
    _icon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iconColor = theme.brightness == Brightness.dark
        ? AppColors.darkBackground
        : AppColors.lightBackground;
    return BlocConsumer<PlayerBloc, PlayerState>(
      listenWhen: (previous, current) =>
          previous.isPlaying != current.isPlaying,
      listener: (context, state) {
        _icon.duration = Motion.of(context).fast;
        state.isPlaying ? _icon.forward() : _icon.reverse();
      },
      buildWhen: (previous, current) => previous.isPlaying != current.isPlaying,
      builder: (context, state) {
        return RoundPressButton(
          size: 72,
          label: state.isPlaying ? 'Pause' : 'Play',
          onPressed: () =>
              context.read<PlayerBloc>().add(const PlayPauseToggled()),
          child: AnimatedIcon(
            icon: AnimatedIcons.play_pause,
            progress: _icon,
            size: 38,
            color: iconColor,
          ),
        );
      },
    );
  }
}
